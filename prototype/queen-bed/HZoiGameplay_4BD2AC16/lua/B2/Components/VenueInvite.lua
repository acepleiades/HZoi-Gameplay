local Client = require("SceneZOIAddon.Client")
local Json = require("SceneZOIAddon.Json")
local History = require("GameplayDiagnostics")
local makeArguments = require("EncounterArguments")
local FurnitureKind = require("VenueFurnitureKind")
local WholeObject = require("BedArrival")
local Sofa = require("SofaArrival")
local Ground = require("GroundArrival")
local Approach = require("VenueApproach")
local PartnerWait = require("PartnerWait")
local Witness = require("EncounterWitness")
local Reaction = require("WitnessReaction")
local WitnessNative = require("WitnessNative")
local Walls = require("WitnessWalls")
local ArrivalPrivacy = require("ArrivalPrivacy")
local Ledger = require("EncounterLedger")
local Consequences = require("EncounterConsequences")
local Relationship = require("EncounterRelationship")
local NpcVenue = require("NpcVenue")
local Initiative = require("NpcInitiative")
local Eligibility = require("InvitationEligibility")
local Events = require("SocialEvents")

local M = {}
-- inZOI validates even unreachable imports. Staging sets this binding
-- so a build without the writing tables never imports their modules.
local Writing = require("WritingPreviewEnabled").writing

-- Presentation failures must never fail a pending invitation or scene.
local function preview(step, ...)
    local ok, result = pcall(Writing[step], ...)
    if ok then return result end
    History.record("writing_error", {step=step, code=History.errorCode(result)})
end
local ADDON_ID = "hzoi.gameplay"
local INVITE = "HZoiGameplay_Invite"
local CONVERSATION_WALK = "ClickMove_Self"
local WALK = "HZoiGameplay_Walk"
local WALK_RETRY = "HZoiGameplay_WalkRetry"
local SELECT_VENUE = "HZoiGameplay_SelectVenue"
local QUEUED_FURNITURE = "HZoiGameplay_QueuedFurniture"
local FIND_VENUE = "HZoiGameplay_FindVenue"
local DIALOGUE = {
    accept = "HZoiGameplay_InviteDialogue",
    refuse = "HZoiGameplay_InviteDialogue_Fail",
}
local FEATURES = {
    "autonomous_scenes", "autonomous_stages", "autonomous_stage_progress",
    "autonomous_stage_priorities", "autonomous_auto_restrictions", "autonomous_joint_goal_routes",
    "autonomous_post_completion_stay", "autonomous_manual_completion_exit", "session_results",
    "preflight_start_distance", "autonomous_auto_speed_minimum",
    "shared_interaction_menu", "preserve_groups_by_default",
}
local client, pollNpc, rememberDate
-- Shared by direct and autonomous searches for this loaded world. Pending
-- invitations retain their original table so late replies cannot seed a reload.
local lastVenueByInviter = {}
local function resetVenueHistory()
    lastVenueByInviter = {}
    if Writing then preview("reset") end
end
local attempts, participants, invitationEntries = {}, {}, {}
local OBSERVATION_INTERVAL = 8
local INVITATION_AVAILABILITY_SECONDS = 10
local VENUE_CHECK_INTERVAL = 1
local PICKER_TIMEOUT_SECONDS = 300
local CONVERSATION_RETRY_DELAY_SECONDS = 2
local CONVERSATION_RETRY_WINDOW_SECONDS = 12
local CONVERSATION_START_GRACE_SECONDS = 10
local CONVERSATION_CLEAR_GRACE_SECONDS = 2
local START_CANCEL_GRACE_SECONDS = 20
local ARRIVAL_PRIVACY_RETRIES = 3
local ARRIVAL_PRIVACY_REPLY_SECONDS = 2
local MAX_WALK_HEIGHT_CM = 125
local function horizontalLimit(attempt)
    return attempt.ground and 65 or 80
end
local subscriptions = {}
local venueSerial, npcSerial = 0, 0
local beginAttempt, beginVenueSearch, guarded

local function log(attempt, phase, details, report)
    details = details or {}
    History.record(phase, report or details, attempt)
    if attempt then
        details.request, details.initiator, details.partner, details.furniture =
            attempt.nonce, attempt.initiator, attempt.partner, attempt.furniture
        details.furniture_pair = attempt.seats and attempt.seats.id
        if attempt.ground then
            details.ground = {x = attempt.ground.X, y = attempt.ground.Y, z = attempt.ground.Z}
        end
    end
    print("[HZoiGameplay] " .. phase .. " " .. Json.encode(details))
end

local function id(value)
    local kind = type(value)
    if kind == "number" or kind == "string" then return tostring(value) end
    return value and tostring(value.Value)
end

local function entity(value)
    local result = inzoi.FB1EntityId()
    if value then result.Value = tonumber(value) end
    return result
end

local function manager()
    return inzoi.getB2Manager("FB2EntityManager")
end

local function actor(who)
    return manager():FindCharacter(entity(who))
end

local function interaction(person)
    return person:GetComponent(inzoi.EB2ComponentType.Interaction)
end

local function controlledId()
    return id(inzoi.FB2ControllerSystem.GetPossessEntityId())
end

local function carrier()
    return assert(actor(controlledId()), "The SceneZOI message carrier is unavailable")
end

local function forRequest(requestId)
    local nonce = type(requestId) == "string" and requestId:match("^encounter%.([a-z0-9_%-]+)%.")
    return nonce and attempts[nonce]
end

local function currentEntry(actions, entry)
    return tostring(actions:GetCurrentInteractionBagId()) == entry.bag
        and (entry.queueId == nil or actions:GetCurrentInteractionQueueId() == entry.queueId)
end

local function finishNativeEntry(entry)
    local person = actor(entry.who)
    if not person then return end
    local actions = interaction(person)
    if not currentEntry(actions, entry) then return end
    local queueId = actions:GetCurrentInteractionQueueId()
    local ok, finished = pcall(function()
        local action = actions:GetCurrentAction(inzoi.EB1ActionType.Delay)
        if not action then return false end
        return action:TryFinish(inzoi.EB2InteractionFailReason.None) ~= false
    end)
    if (not ok or not finished) and currentEntry(actions, entry) then
        actions:TryCancelInteraction(queueId, inzoi.EB1InteractionCancelReason.User,
            "HZoi Gameplay finished preparing the invitation")
    end
end

local function finishEntry(entry)
    if not entry or invitationEntries[entry.who] ~= entry then return end
    invitationEntries[entry.who] = nil
    finishNativeEntry(entry)
end

local function release(attempt)
    attempts[attempt.nonce] = nil
    if attempt.searchVenue then NpcVenue.release(attempt.nonce) end
    participants[attempt.initiator] = nil
    if attempt.partner then participants[attempt.partner] = nil end
    PartnerWait.release(attempt, actor, "attempt_ended")
    finishEntry(attempt.entry)
    attempt.entry = nil
end

local function notify(who, code, attempt)
    if code == "gameplay_group_changed" then code = "social_event_group" end
    History.record("notice_requested", {recipient = who, code = code}, attempt)
    if inzoi.message.send_to_client(entity(who), "HZoiGameplay.Notice", code) == false then
        History.record("notice_send_failed", {recipient = who, code = code}, attempt)
    end
end

local function queue(attempt, person, target, point, bag, insertFront)
    local playReason = inzoi.EB1InteractionPlayReason
    local reason = attempt.npc and playReason.Autonomy or playReason.User
    local result = interaction(person):AddInteractionQueueByParam(
        target, point, bag, reason, insertFront == true, false, "HZoiGameplay", true, false)
    return result == inzoi.EB1AddInteractionQueueResult.Success, result
end

local function cancel(person, bag)
    if person then
        pcall(function()
            interaction(person):TryCancelInteractionByBagId(bag, inzoi.EB1InteractionCancelReason.User,
                "HZoi Gameplay encounter stopped")
        end)
    end
end

local function cancelDialogue(who, target, bags)
    local person = actor(who)
    if not person then return end
    local ok, problem = pcall(function()
        local actions = interaction(person)
        local matching = {}
        for _, row in ipairs(actions.InteractionQueue or {}) do
            if bags[tostring(row.InteractionBagId)] and id(row.PickedEntityId) == target then
                matching[row.InteractionQueueId] = true
            end
        end
        local current = actions:GetCurrentInteractionQueueId()
        if current and current >= 0 and bags[tostring(actions:GetCurrentInteractionBagId())]
            and id(actions:GetCurrentInteractionTargetEntityId()) == target then
            matching[current] = true
        end
        for queueId in pairs(matching) do
            actions:TryCancelInteraction(queueId, inzoi.EB1InteractionCancelReason.User,
                "HZoi Gameplay invitation stopped")
        end
    end)
    if not ok then log(nil, "dialogue_cleanup_failed", {participant = who, reason = tostring(problem)}) end
end

-- Capture the native state before release or cancellation alters either queue.
local function failureState(attempt, who)
    local walk = attempt.walks[who]
    local person = actor(who)
    local state = {present = person ~= nil, dialogue = attempt.dialogue[who]}
    if walk then
        state.walk, state.finished = walk.bag, walk.finished == true
        state.retry, state.other_action = walk.retryPending, walk.userAction
        if person and walk.point then
            local pos, point = person:GetLocation(), walk.point
            state.horizontal_cm = math.sqrt((pos.X - point.X)^2 + (pos.Y - point.Y)^2)
            state.height_cm = math.abs(pos.Z - point.Z)
            state.max_horizontal_cm, state.max_height_cm = horizontalLimit(attempt), MAX_WALK_HEIGHT_CM
        end
    end
    if person then
        local actions = interaction(person)
        state.current = tostring(actions:GetCurrentInteractionBagId())
        state.queue_id = actions:GetCurrentInteractionQueueId()
    end
    return state
end

local function fail(attempt, reason, notice, diagnosticReason)
    if not attempt or attempts[attempt.nonce] ~= attempt then return end
    local record = attempt.encounter
    local incidents = record and record.witnessPolicy and record.witnessPolicy.incidents
    log(attempt, "failed", {phase = attempt.phase, reason = tostring(reason),
        session = record and record.session_id, completions = record and record.completions,
        witness_incidents = incidents and #incidents > 0 and incidents or nil}, {
        reason = diagnosticReason or History.failureReason(reason), code = notice or "failed",
        last_step = attempt.lastStep, branch = attempt.branch, session = record and record.session_id,
        playback = record and record.started == true or false, completions = record and record.completions,
        witness_incidents = incidents and #incidents})
    History.inspect("failure_context", function()
        return {controlled = controlledId(), deadline_s = attempt.deadline and attempt.deadline - os.time(),
            privacy_revision = attempt.arrivalPrivacy and attempt.arrivalPrivacy.revision}
    end, attempt)
    for _, who in ipairs({attempt.initiator, attempt.partner}) do
        History.inspect("participant_state", function()
            local state = failureState(attempt, who)
            state.participant = who
            return state
        end, attempt)
    end
    -- Drop routing first. Native cancellation can publish another event immediately.
    release(attempt)
    local retry = attempt.conversationRetry
    if retry and retry.walking then cancel(actor(retry.walker), WALK_RETRY) end
    if attempt.phase == "conversation" and attempt.invitationQueued then
        cancel(actor(attempt.initiator), INVITE)
        if attempt.conversationStarted then
            local requestBags, feedbackBags = {}, {}
            for branch, bag in pairs(DIALOGUE) do
                if not attempt.branch or attempt.branch == branch then
                    requestBags[bag], feedbackBags[bag .. "_Feedback"] = true, true
                end
            end
            cancelDialogue(attempt.initiator, attempt.partner, requestBags)
            cancelDialogue(attempt.partner, attempt.initiator, feedbackBags)
        end
    elseif attempt.phase == "walking" then
        for who, walk in pairs(attempt.walks) do
            if walk.bag and not walk.finished then cancel(actor(who), walk.bag) end
        end
    end
    if attempt.kind == "sofa.pair" then
        if notice == "furniture_unavailable" then notice = "sofa_unavailable" end
        if notice == "walk_failed" then notice = "sofa_walk_failed" end
    elseif attempt.kind == "shower.booth" then
        if notice == "furniture_unavailable" then notice = "shower_unavailable" end
        if notice == "walk_failed" then notice = "shower_walk_failed" end
    elseif attempt.ground and notice == "walk_failed" then
        notice = "ground_walk_failed"
    end
    if notice == "arrival_privacy_denied" or notice == "session_already_running" then
        local controlled = controlledId()
        if controlled == attempt.initiator then
            notify(attempt.initiator, notice, attempt)
        else
            History.record("notice_suppressed", {code = notice, reason = "not_controlled", controlled = controlled}, attempt)
        end
    elseif not attempt.npc then
        notify(attempt.initiator, notice or "failed", attempt)
    else
        History.record("notice_suppressed", {code = notice or "failed", reason = "npc"}, attempt)
    end
end

local function requestId(attempt, step)
    return "encounter." .. attempt.nonce .. "." .. step
end

local function request(attempt, step, operation, data)
    local owner, key = carrier(), requestId(attempt, step)
    attempt.lastStep = step
    if operation ~= "get_session" or attempt.phase ~= "playing" then
        History.inspect("api_request", function()
            return {step = step, operation = operation, request = key, carrier = id(owner:GetEntityId()),
                check_start_distance = data and data.check_start_distance, scene = data and data.scene_id,
                bindings = data and data.bindings, background = data and data.background,
                anchor = attempt.groundAnchor, candidate = attempt.candidateIndex}
        end, attempt)
    end
    client:request(owner, key, operation, data)
end

local function cancelPendingStart(attempt, reason, notice)
    attempt.startCancellation = {reason = reason, notice = notice}
    attempt.deadline = os.time() + START_CANCEL_GRACE_SECONDS
    attempt.nextObservation = os.time()
    log(attempt, "start_cancel_requested", {reason = reason})
    request(attempt, "cancel-start", "cancel_start", {start_request_id = attempt.encounter.request_id})
end

local function validation(attempt, step)
    local args = {start_mode = "start_autonomous_scene"}
    for key, value in pairs(attempt.args) do args[key] = value end
    -- The two walks have not started yet. Keep the live furniture and joint
    -- goal checks, and defer the proximity check until both walks finish.
    if step == "invitation" or step:match("^venue%-") then
        args.check_start_distance = false
    end
    request(attempt, step, "validate_start", args)
end

local function confirmPair(attempt)
    local initiator, partner = actor(attempt.initiator), actor(attempt.partner)
    assert(initiator and partner, "Selected pair is unavailable")
    if attempt.npc then
        assert(Initiative.isPresent(initiator) and Initiative.isPresent(partner), "Selected pair is unavailable")
        assert(Initiative.canAct(initiator), "The initiator no longer has autonomy enabled")
    end
    if attempt.searchVenue then
        assert(Eligibility.canSelect(initiator, partner),
            "The selected pair no longer meets the invitation rules")
    end
    return initiator, partner
end

local function distanceSquared(a, b)
    return (a.X - b.X)^2 + (a.Y - b.Y)^2 + (a.Z - b.Z)^2
end

local function arrivalPoints(venue, initiator, partner, floor)
    if venue.ground then
        local first = venue.groundAnchor == id(initiator:GetEntityId())
        local other = first and partner or initiator
        local spot = Ground.partnerPoint(floor, venue.ground, other:GetLocation())
        if not spot then return end
        return first and {venue.ground, spot} or {spot, venue.ground}
    end
    local furniture = manager():FindGameObject(entity(venue.furniture))
    if not furniture then return nil, nil, "furniture_unavailable" end
    if not venue.seats then return WholeObject.points(furniture, floor, initiator, partner, venue.kind), furniture end
    local points = Sofa.points(venue.seats, furniture, floor)
    if points and distanceSquared(initiator:GetLocation(), points[1]) + distanceSquared(partner:GetLocation(), points[2]) >
        distanceSquared(initiator:GetLocation(), points[2]) + distanceSquared(partner:GetLocation(), points[1]) then
        points[1], points[2] = points[2], points[1]
    end
    return points, furniture
end

local function roomReady(attempt, initiator, partner, points)
    local available, reason = NpcVenue.recheck(attempt.nonce, initiator, partner, points)
    if not available then
        fail(attempt, "Private venue became unavailable: " .. tostring(reason), reason)
    end
    return available
end

local function furnitureStillThere(attempt)
    if not attempt.furniture then return true end
    local furniture = manager():FindGameObject(entity(attempt.furniture))
    if furniture and distanceSquared(furniture:GetLocation(), attempt.furnitureLocation) <= 1
        and math.abs((furniture:GetRotation().Yaw - attempt.furnitureYaw + 180) % 360 - 180) <= .1 then
        return furniture
    end
end

local function queueWalk(attempt, person, who, walk, bag)
    walk.bag, walk.queueId = bag, nil
    local spot = walk.point
    local queued, reason = queue(attempt, person, entity(), spot, bag,
        not attempt.npc and who == attempt.initiator)
    if not queued then
        walk.bag = nil
        fail(attempt, "Native walk could not be queued for " .. who .. ": " .. tostring(reason), "walk_failed")
        return false
    end
    if attempts[attempt.nonce] ~= attempt then return false end
    log(attempt, bag == WALK_RETRY and "walk_retry_queued" or "walk_queued",
        {participant = who, x = spot.X, y = spot.Y, z = spot.Z})
    return true
end

local function cancelReason(value, name)
    local expected = inzoi.EB1InteractionCancelReason[name]
    return tostring(value) == name or (expected ~= nil and value == expected)
end

-- Cancel reasons, failure reasons and play reasons are different enums.
-- For example, numeric cancellation 69 means SocialEventAction, but failure
-- 69 means InvalidComponents. Never infer an interruption from membership.
local function socialCancel(kind, reason)
    return kind == "canceled" and cancelReason(reason, "SocialEventAction")
        or kind == "failed" and tostring(reason) == "SocialEventAction"
end

local function socialInterruption(attempt, who, bag, status, queueId)
    History.socialInterruption(attempt, who, bag, status, queueId)
    fail(attempt, "SocialEventAction interrupted " .. bag .. " for " .. who, "social_event_interrupted")
end

local function canPreserveGroup(attempt, group)
    if not group or attempt.preserveGroup == nil then return true end
    if group == "none" then return attempt.requireUngrouped end
    return attempt.preserveGroup
end

-- Keep the initiating action's origin even if control changes during a walk.
-- A native cancellation of our own queue entry is still handled separately.
local function eventBlocked(attempt, initiator, partner)
    if attempt.invitationOrigin == "player" then return end
    local first = Events.inspect(initiator)
    local second = partner and Events.inspect(partner)
    local code, affected, group = Events.check(first, second, attempt.eventGroup)
    if code == "social_event_group" then
        affected.block = affected.group_unavailable and "group_unavailable"
            or (attempt.eventGroup and "group_changed" or "group_mismatch")
        affected.expected_group = attempt.eventGroup
        affected.initiator_group = first.group or "none"
        affected.partner_group = second and (second.group or "none")
    end
    if not code and not canPreserveGroup(attempt, group) then
        code, affected = "update_scenezoi", first
        affected.block = "group_preservation_unavailable"
    end
    if code then
        History.record("social_event_denied", affected, attempt)
        if affected.status == "current" and attempt.phase ~= "preflight" then
            socialInterruption(attempt, affected.participant, affected.bag, affected.status, affected.queue_id)
        else
            fail(attempt, "Event unavailable", code, affected.block or code)
        end
        return true
    end
    if first.site_event_dt or (second and second.site_event_dt) then
        History.record("social_event_allowed", {first=first, second=second}, attempt)
    end
    attempt.eventGroup = group
    attempt.dateKey = Events.sharedDateKey(first, second)
    if attempt.args then attempt.args.expected_group_id = group end
end

local function overlapRecovery(bag, reason)
    local reasons = inzoi.EB1InteractionPlayReason
    return bag == WALK or tostring(reason) == "CharacterOverlap" or tostring(reason) == "MoveOver"
        or (reason ~= nil and (reason == reasons.CharacterOverlap or reason == reasons.MoveOver))
end

-- A native collision can leave the walk or its recovery action in the queue
-- until a later simulation tick. Let those settle and respect unrelated actions.
local function queueReadyForRetry(person)
    local actions = interaction(person)
    if actions:GetCurrentInteractionQueueId() > 0 then
        if overlapRecovery(tostring(actions:GetCurrentInteractionBagId()), actions:GetCurrentInteractionPlayReason()) then
            return false
        end
        return nil
    end
    local waiting = false
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if not overlapRecovery(tostring(row.InteractionBagId), row.PlayReason) then return nil end
        waiting = true
    end
    return not waiting
end

local function retryWalk(attempt)
    local first, second = attempt.walks[attempt.initiator], attempt.walks[attempt.partner]
    if not first or not second or not (first.retryPending or second.retryPending) then return end
    local who, walk, other, otherId
    if first.retryPending and (second.finished or second.retryPending) then
        who, walk, other, otherId = attempt.initiator, first, second, attempt.partner
    elseif second.retryPending and first.finished then
        who, walk, other, otherId = attempt.partner, second, first, attempt.initiator
    else
        return
    end
    local initiator, partner = confirmPair(attempt)
    if eventBlocked(attempt, initiator, partner) then return end
    local person, otherPerson = actor(who), actor(otherId)
    if walk.userAction then
        fail(attempt, "A player action superseded the walk for " .. who, "walk_cancelled")
        return
    end
    local ready = queueReadyForRetry(person)
    if ready == nil then
        fail(attempt, "A different action superseded the walk for " .. who, "walk_failed")
        return
    end
    if not ready then return end

    local floor = assert(inzoi.getB2Subsystem("FB2PathFindSystem"), "Path finder unavailable")
    local furniture = furnitureStillThere(attempt)
    if not furniture then
        fail(attempt, "The selected furniture changed before the walk could retry", "furniture_unavailable")
        return
    end
    if attempt.searchVenue then
        if not roomReady(attempt, initiator, partner, {first.point, second.point}) then return end
    else
        walk.point = Approach.retryPoint(walk.point, other.point, otherPerson:GetLocation(),
            furniture, floor, person, attempt.kind, attempt.ground)
    end
    if not floor:IsOnWalkableGrid(walk.point) then
        fail(attempt, "The arrival point became unavailable for " .. who, "walk_failed")
        return
    end
    walk.retryPending = nil
    queueWalk(attempt, person, who, walk, WALK_RETRY)
end

local function hasPlayerAction(person)
    local actions = interaction(person)
    local user = inzoi.EB1InteractionPlayReason.User
    if actions:IsPlayingInteraction() and actions:GetCurrentInteractionPlayReason() == user then return true end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if row.PlayReason == user then return true end
    end
    return false
end

local function beginWalking(attempt)
    local initiator, partner = confirmPair(attempt)
    if eventBlocked(attempt, initiator, partner) then return end
    if attempt.npc and (hasPlayerAction(initiator) or hasPlayerAction(partner)) then
        fail(attempt, "A player action superseded the autonomous approach", "busy")
        return
    end
    local floor = assert(inzoi.getB2Subsystem("FB2PathFindSystem"), "Path finder unavailable")
    local points, furniture, reason
    if attempt.searchVenue then
        points = attempt.candidate.arrival_points
        if not roomReady(attempt, initiator, partner, points) then return end
        if attempt.furniture then
            furniture = manager():FindGameObject(entity(attempt.furniture))
            if not furniture or distanceSquared(furniture:GetLocation(), attempt.candidate.point) > 1
                or math.abs((furniture:GetRotation().Yaw - attempt.candidate.furniture_yaw + 180) % 360 - 180) > .1 then
                fail(attempt, "The selected furniture moved during the invitation", "furniture_unavailable")
                return
            end
        end
    else
        points, furniture, reason = arrivalPoints(attempt, initiator, partner, floor)
    end
    if not points then fail(attempt, "No two separate arrival points at the selected venue", reason or "walk_failed"); return end
    if furniture then
        attempt.furnitureLocation = furniture:GetLocation()
        attempt.furnitureYaw = furniture:GetRotation().Yaw
    end
    attempt.phase, attempt.deadline = "walking", os.time() + 60
    for index, person in ipairs({initiator, partner}) do
        local who, spot = id(person:GetEntityId()), points[index]
        local walk = {point = spot}
        attempt.walks[who] = walk
        if not queueWalk(attempt, person, who, walk, WALK) then return end
    end
end

local function positiveId(value)
    local candidate = id(value)
    return candidate and candidate:match("^[1-9]%d*$")
end

local function queuedEntry(actions, bag, queueId)
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if tostring(row.InteractionBagId) == bag and (queueId == nil or row.InteractionQueueId == queueId) then
            return row
        end
    end
end

local function playerInitiated(entry)
    if not entry then return false end
    if entry.playerInitiated ~= nil then return entry.playerInitiated end
    local reason = entry.reason
    return reason ~= nil and (reason == "User" or reason == inzoi.EB1InteractionPlayReason.User)
end

local function queueFurniture(person, furniture, replaced, click)
    local who = id(person:GetEntityId())
    local entry = {who = who, bag = QUEUED_FURNITURE, target = furniture, reason = inzoi.EB1InteractionPlayReason.User,
        playerInitiated = not replaced or playerInitiated(replaced), click = click}
    invitationEntries[who] = entry
    -- A slotless interaction can still make its native target report IsInUse.
    -- Keep the chosen venue on the invitation and leave the native target empty.
    local queued, result = queue({npc = false}, person, entity(), person:GetLocation(), entry.bag, replaced ~= nil)
    History.record("furniture_queue", {initiator = who, furniture = furniture, click = click,
        queued = queued, result = tostring(result)})
    if not queued then
        if invitationEntries[who] == entry then invitationEntries[who] = replaced end
        return false
    end
    if entry.queueId == nil and invitationEntries[who] == entry then
        local actions = interaction(person)
        local row = queuedEntry(actions, entry.bag)
        entry.queueId = row and row.InteractionQueueId
        if not entry.queueId and currentEntry(actions, entry) then
            entry.queueId = actions:GetCurrentInteractionQueueId()
        end
    end
    if replaced then finishNativeEntry(replaced) end
    return true
end

local function nativeEntry(who, bag, target, queueId)
    local person = actor(who)
    if not person then return end
    local actions = interaction(person)
    -- During the native start callback, the request can still be in the queue.
    local row = queuedEntry(actions, bag, queueId)
    if row then
        local point = row.ImpactPoint
        return {who = who, bag = bag, queueId = row.InteractionQueueId,
            target = positiveId(row.PickedEntityId) or positiveId(target),
            point = point and UE.FVector(point.X, point.Y, point.Z), reason = row.PlayReason}
    end
    return {who = who, bag = bag, queueId = queueId, target = positiveId(target)}
end

local function runEntry(entry)
    if entry.dispatched then return end
    local person = actor(entry.who)
    if not person then return end
    local actions = interaction(person)
    if not currentEntry(actions, entry) then
        if entry.bag == QUEUED_FURNITURE and queuedEntry(actions, entry.bag, entry.queueId) then return end
        entry.promotionChecks = (entry.promotionChecks or 0) + 1
        -- Native queue clearing can remove a waiting action without a cancel event.
        if (entry.reason == nil or entry.bag == QUEUED_FURNITURE) and entry.promotionChecks >= 2 then
            History.record("entry_dropped", {initiator = entry.who, bag = entry.bag, queue_id = entry.queueId,
                reason = "queue_cleared"})
            invitationEntries[entry.who] = nil
        end
        return
    end
    entry.queueId = actions:GetCurrentInteractionQueueId()
    -- Native start callbacks can precede promotion to the current interaction.
    -- Read its reason only after both the bag and captured queue ID match.
    if entry.reason == nil then entry.reason = actions:GetCurrentInteractionPlayReason() end
    if entry.who ~= controlledId() and entry.reason ~= inzoi.EB1InteractionPlayReason.User then
        if entry.reason ~= nil then
            History.record("entry_dropped", {initiator = entry.who, bag = entry.bag, queue_id = entry.queueId,
                reason = "not_player_initiated", play_reason = tostring(entry.reason)})
            invitationEntries[entry.who] = nil
        end
        return
    end
    -- The participant picker requires its owner to be controlled. Keep this
    -- exact User action and venue while the player controls another Zoi.
    if entry.bag ~= FIND_VENUE and entry.who ~= controlledId() then
        if not entry.loggedWait then
            History.record("entry_waiting_for_control", {initiator = entry.who, bag = entry.bag, queue_id = entry.queueId})
            entry.loggedWait = true
        end
        return
    end
    entry.dispatched = true
    local who = entry.who
    local target = entry.target or positiveId(actions:GetCurrentInteractionPickedEntityId())
    if entry.bag == FIND_VENUE then
        local started, notice = beginVenueSearch(who, target, false, nil, entry)
        if started then return end
        log(nil, "invitation_entry_denied", {initiator = who, target = target,
            reason = notice or "failed", queue_id = entry.queueId})
        if notice then notify(who, notice) end
    elseif entry.bag == SELECT_VENUE and target then
        -- A native object-targeted entry must release the object before preflight.
        if queueFurniture(person, target, entry) then return end
        notify(who, "queue_failed")
    elseif entry.bag == QUEUED_FURNITURE then
        if entry.target then
            venueSerial = venueSerial + 1
            local nonce = ("venue-%d-%d"):format(os.time(), venueSerial)
            if beginAttempt(who, nonce, entry.target, nil, entry) then return end
        else
            notify(who, "furniture_unavailable")
        end
    else
        local point = entry.point
        if not target and not point then
            local action = actions:GetCurrentAction(inzoi.EB1ActionType.Delay)
            point = action and action.NonTargetLocation
        end
        if point then
            venueSerial = venueSerial + 1
            local nonce = ("venue-%d-%d"):format(os.time(), venueSerial)
            if beginAttempt(who, nonce, nil, UE.FVector(point.X, point.Y, point.Z), entry) then return end
        else
            notify(who, "ground_click_missing")
        end
    end
    finishEntry(entry)
end

local function deliverRelationship(attempt, name, ...)
    local ok, effect = pcall(Relationship[name], attempt, ...)
    if not ok then
        log(attempt, "relationship_effect_failed", {handler = name, reason = tostring(effect)})
    elseif effect then
        log(attempt, "relationship_effect", effect)
    end
end

local function finishRefusal(attempt)
    local first, second = attempt.initiator, attempt.partner
    if attempt.branch ~= "refuse" or not attempt.conversationDispatched
        or attempt.dialogue[first] ~= "finished" or attempt.dialogue[second] ~= "finished" then return end
    -- Settle the completed native response before subsequent eligibility changes can cancel it.
    deliverRelationship(attempt, "onRefusal", actor(first), actor(second))
    log(attempt, "refused")
    release(attempt)
end

local function startingQueueEntry(actions, bag)
    local row = (actions.InteractionQueue or {})[1]
    return row and tostring(row.InteractionBagId) == bag and row or nil
end

local function invitationCoop(attempt, scheduler)
    for _, coop in pairs(manager():GetAllEntities(inzoi.EB2EntityType.CoopScheduler) or {}) do
        if (not scheduler or id(coop:GetEntityId()) == scheduler)
            and tostring(coop.OriginInteractionBagId) == INVITE
            and id(coop.HostId) == attempt.initiator and id(coop.MainTargetId) == attempt.partner then
            return coop
        end
    end
end

local function conversationDispatched(attempt, coop)
    attempt.coopHandoffUntil = nil
    attempt.conversationDispatched = os.time()
    if coop then
        log(attempt, "conversation_handoff", {scheduler = id(coop:GetEntityId()),
            coop = tostring(coop.CoopId), result = tostring(coop.CurrentResult)})
    end
    finishRefusal(attempt)
end

local function nativeQueueId(value)
    local number = tonumber(value)
    return number and number >= 0 and number or nil
end

local function recordConversationWalk(attempt, who, queueId)
    local actions = interaction(actor(who))
    -- "started" arrives before the game moves the action from the queue to current.
    queueId = nativeQueueId(queueId)
    local row = startingQueueEntry(actions, CONVERSATION_WALK)
    local rowId = row and nativeQueueId(row.InteractionQueueId)
    local scheduler
    if row and (not queueId or not rowId or queueId == rowId) then
        scheduler = row.CoopSchedulerId
        queueId = queueId or rowId
    elseif tostring(actions:GetCurrentInteractionBagId()) == CONVERSATION_WALK then
        local currentId = nativeQueueId(actions:GetCurrentInteractionQueueId())
        if queueId and currentId and queueId ~= currentId then return end
        scheduler = actions:GetCurrentCoopSchedulerId()
        queueId = queueId or currentId
    end
    local schedulerId = positiveId(id(scheduler))
    local coop = schedulerId and invitationCoop(attempt, schedulerId)
    if not coop then return end
    -- Move Here shares this bag. A later start must not steal the pending
    -- approach or erase its queue ID when one callback omits it.
    local pending = attempt.conversationWalks and attempt.conversationWalks[who]
    if pending then
        if pending.scheduler ~= schedulerId or pending.queueId and queueId and pending.queueId ~= queueId then return end
        pending.queueId = pending.queueId or queueId
        return true
    end
    -- HZoi reports terminal invitation failures itself. A blocked
    -- approach can recover, so the native cancel toast is premature.
    if not attempt.npc then coop.bSuppressNextCancelToast = true end
    attempt.conversationWalks = attempt.conversationWalks or {}
    attempt.conversationWalks[who] = {scheduler = schedulerId, queueId = queueId}
    if attempt.coopHandoffUntil then conversationDispatched(attempt, coop) end
    return true
end

local function finishConversationWalk(attempt, kind, who, reason, queueId)
    local walks = attempt.conversationWalks
    local pending = walks and walks[who]
    if not pending then return end
    queueId = nativeQueueId(queueId)
    if pending.queueId and queueId and pending.queueId ~= queueId then
        History.record("conversation_walk_ignored", {participant = who, status = kind,
            queue_id = queueId, expected_queue_id = pending.queueId}, attempt)
        return
    end
    queueId = queueId or pending.queueId
    walks[who] = nil
    if kind == "finished" then return end
    local person = actor(who)
    local location = person and person:GetLocation()
    log(attempt, "conversation_walk_failed", {participant = who, reason = tostring(reason), queue_id = queueId,
        x = location and location.X, y = location and location.Y, z = location and location.Z})
    if socialCancel(kind, reason) then
        socialInterruption(attempt, who, CONVERSATION_WALK, kind, queueId)
    elseif kind == "canceled" and not attempt.branch
        and (cancelReason(reason, "FailedMoveOver") or cancelReason(reason, "CharacterOverlap")) then
        local repositioned = attempt.firstRepositionedWalker
        local canMoveOther = repositioned and repositioned ~= who
        if attempt.npc or (attempt.conversationRetried and not canMoveOther) then
            fail(attempt, "Could not reach the native conversation spot: " .. tostring(reason))
            return
        end
        local now = os.time()
        attempt.conversationRetry = attempt.conversationRetry or {walker = who,
            requiresReposition = attempt.conversationRetried,
            earliest = now + CONVERSATION_RETRY_DELAY_SECONDS,
            expires = now + CONVERSATION_RETRY_WINDOW_SECONDS}
    elseif kind == "canceled" and cancelReason(reason, "User") then
        fail(attempt, "The player canceled the conversation approach")
    end
end

-- Retail callbacks can omit the queue ID, including the cancellation that
-- removes the row. Read it while the owned walk is being promoted instead.
local function startingWalkId(who, bag)
    local person = actor(who)
    if not person then return end
    local actions = interaction(person)
    local row = startingQueueEntry(actions, bag)
    local queued = row and nativeQueueId(row.InteractionQueueId)
    if queued then return queued end
    if tostring(actions:GetCurrentInteractionBagId()) == bag then
        return nativeQueueId(actions:GetCurrentInteractionQueueId())
    end
end

local function onAttemptAction(attempt, kind, event, who, target, bag)
    local initiator, partner = attempt.initiator, attempt.partner
    local reason = event.Reason or event.reason
    local queueId = nativeQueueId(event.interaction_queue_id)
    local movement = attempt.phase == "walking" and attempt.walks[who]
    if movement and not movement.finished and (bag == movement.bag or movement.retryPending and bag == WALK) then
        if kind == "started" then
            if not queueId then
                local ok, started = pcall(startingWalkId, who, bag)
                if ok then queueId = started end
            end
            movement.queueId = movement.queueId or queueId
        end
        if movement.queueId and queueId and movement.queueId ~= queueId then
            History.record("venue_walk_ignored", {participant = who, bag = bag, status = kind,
                queue_id = queueId, expected_queue_id = movement.queueId}, attempt)
            return
        end
        queueId = queueId or movement.queueId
    end
    if bag:match("^HZoiGameplay_") or attempt.phase == "conversation" and bag == CONVERSATION_WALK then
        History.record("native_action", {participant = who, action = bag, status = kind, target = target,
            queue_id = queueId, reason = reason and tostring(reason)}, attempt)
    end
    if bag == PartnerWait.bag then
        local wait = attempt.partnerWait
        if not wait or wait.who ~= who or (queueId and wait.id and wait.id ~= queueId) then return end
        wait.id = wait.id or queueId
        if kind ~= "started" then
            attempt.partnerWait = nil
            if socialCancel(kind, reason) then
                socialInterruption(attempt, who, bag, kind, queueId)
            -- inZOI can report Clear when the current wait is stopped directly.
            elseif kind == "canceled" and (cancelReason(reason, "User") or cancelReason(reason, "Clear")) then
                fail(attempt, "Partner wait canceled for " .. who, "walk_cancelled")
            end
        end
        return
    end
    if kind == "started" and attempt.invitationOrigin ~= "player" and not attempt.encounter and attempt.partner then
        -- Native starts may arrive before the row becomes current. Use only
        -- the event's own play reason or the matching incoming queue row.
        local playReason = event.play_reason or event.PlayReason or reason
        if playReason == nil and not bag:match("^HZoiGameplay_") then
            local person = actor(who)
            local row = person and startingQueueEntry(interaction(person), bag)
            if row and (not event.interaction_queue_id or row.InteractionQueueId == event.interaction_queue_id) then
                playReason = row.PlayReason
            end
        end
        if Events.isAction(playReason) then
            socialInterruption(attempt, who, bag, kind, event.interaction_queue_id)
            return
        end
    end
    if attempt.phase == "conversation" and who == initiator and target == partner and bag == INVITE then
        if kind == "started" then
            attempt.conversationStarted = true
            log(attempt, "conversation_started")
        elseif kind == "finished" then
            -- RequestCoop finishes before either Zoi starts talking.
            if attempt.conversationStarted then conversationDispatched(attempt) end
        elseif socialCancel(kind, reason) then
            socialInterruption(attempt, who, bag, kind, event.interaction_queue_id)
        elseif kind == "canceled" and attempt.conversationStarted and cancelReason(reason, "Coop") then
            -- The scheduler can replace RequestCoop with its own role actions.
            -- Only a scheduler for this invitation and pair proves that handoff.
            local coop = invitationCoop(attempt)
            if coop then
                conversationDispatched(attempt, coop)
            else
                attempt.coopHandoffUntil = os.time() + CONVERSATION_CLEAR_GRACE_SECONDS
            end
        else
            fail(attempt, "Invitation " .. kind .. ": " .. tostring(reason))
        end
    elseif attempt.phase == "conversation" and attempt.conversationStarted then
        if bag == CONVERSATION_WALK then
            if kind ~= "started" then
                finishConversationWalk(attempt, kind, who, reason, event.interaction_queue_id)
                return
            end
            -- Move Here shares this bag. Only the owned scheduler's native
            -- move may bypass the check for a new player action below.
            if not attempt.branch and recordConversationWalk(attempt, who, event.interaction_queue_id) then return end
        end
        local retry = attempt.conversationRetry
        if retry and retry.walking and who == retry.walker and bag == WALK_RETRY then
            if kind == "started" then return end
            retry.walking = nil
            if socialCancel(kind, reason) then
                socialInterruption(attempt, who, bag, kind, event.interaction_queue_id)
                return
            end
            if kind == "canceled" and cancelReason(reason, "User") then
                fail(attempt, "The player canceled the conversation approach")
                return
            end
            retry.completed = kind == "finished"
            log(attempt, "conversation_reposition_" .. kind, {participant = who, reason = reason and tostring(reason)})
            return
        end
        if retry and kind == "started" then
            local actions = interaction(actor(who))
            local row = startingQueueEntry(actions, bag)
            local playReason = event.play_reason or (row and row.PlayReason) or actions:GetCurrentInteractionPlayReason()
            if tostring(playReason) == "User" or playReason == inzoi.EB1InteractionPlayReason.User then
                fail(attempt, "A new player action superseded the invitation retry")
                return
            end
        end
        local branch
        for answer, dialogue in pairs(DIALOGUE) do
            if (who == initiator and target == partner and bag == dialogue)
                or (who == partner and target == initiator and bag == dialogue .. "_Feedback") then
                branch = answer
                break
            end
        end
        if not branch then return end
        if kind == "started" then
            if attempt.branch and attempt.branch ~= branch then
                fail(attempt, "The two Zoi conversation roles selected different responses")
                return
            end
            attempt.conversationRetry = nil
            attempt.branch, attempt.dialogue[who] = branch, "started"
        elseif socialCancel(kind, reason) and attempt.dialogue[who] ~= "finished" then
            socialInterruption(attempt, who, bag, kind, event.interaction_queue_id)
        elseif attempt.branch == branch and attempt.dialogue[who] == "started" then
            if kind == "finished" then
                attempt.dialogue[who] = "finished"
                log(attempt, "dialogue_finished", {participant = who, branch = branch})
                finishRefusal(attempt)
            else
                fail(attempt, "Conversation " .. kind .. " for " .. who .. ": " .. tostring(reason))
            end
        end
    elseif attempt.phase == "walking" then
        local walk = attempt.walks[who]
        if not walk then return end
        if kind == "started" and bag ~= WALK and bag ~= WALK_RETRY then
            local playReason = event.play_reason or reason
            if tostring(playReason) == "User" or (playReason ~= nil and playReason == inzoi.EB1InteractionPlayReason.User) then
                walk.userAction = bag
                if attempt.partnerWait and attempt.partnerWait.who == who then
                    fail(attempt, "A player command superseded the wait for " .. who, "walk_cancelled")
                    return
                end
            end
        end
        if walk.finished then return end
        local matchesWalk = bag == walk.bag or (walk.retryPending and bag == WALK)
        if matchesWalk and socialCancel(kind, reason) then
            socialInterruption(attempt, who, bag, kind, queueId)
        elseif matchesWalk and kind == "canceled" and cancelReason(reason, "User") then
            fail(attempt, "Walk canceled by the player for " .. who, "walk_cancelled")
        elseif bag == walk.bag then
            if kind == "finished" then
                walk.finished = true
            elseif bag == WALK and kind == "canceled"
                and (cancelReason(reason, "CharacterOverlap") or cancelReason(reason, "FailedMoveOver")) then
                walk.bag, walk.retryPending = nil, true
                walk.hadOverlap = true
                log(attempt, "walk_retry_waiting", {participant = who, reason = tostring(reason)})
            elseif kind ~= "started" then
                fail(attempt, "Walk " .. kind .. " for " .. who .. ": " .. tostring(reason), "walk_failed")
            end
        end
    end
end

local function witnessBusy(who)
    return participants[who] ~= nil or invitationEntries[who] ~= nil
end

local function sendPreviewText(who, bag, target, queueId)
    if not who or who ~= controlledId() then return end
    local entry = nativeEntry(who, bag, target, queueId)
    if not entry or (entry.reason ~= nil and not playerInitiated(entry)) then return end
    local status = preview("manual", who, entry.target, actor) or "error"
    History.record("text_preview", {sender=who, recipient=entry.target, status=status, queue_id=queueId})
    inzoi.message.send_to_client(entity(who), "HZoiGameplay.TextStatus", "preview.text." .. status)
end

local function onNativeEvent(kind, event)
    local who, target = id(event.entity_id), id(event.target_entity_id)
    local bag = tostring(event.interaction_bag_id)
    if Writing and bag == Writing.bag then
        if kind == "started" then
            local ok, problem = pcall(sendPreviewText, who, bag, target, event.interaction_queue_id)
            if not ok then History.record("writing_error", {step="manual_event", code=History.errorCode(problem)}) end
        end
        return
    end
    if bag == Reaction.bag or bag == Reaction.walk then return Reaction.event(kind, who, target, event) end
    if bag == SELECT_VENUE or bag == FIND_VENUE or bag == QUEUED_FURNITURE then
        if not who then return end
        local entry = invitationEntries[who]
        local reason = event.Reason or event.reason
        History.record("invitation_entry", {initiator = who, target = target, bag = bag, status = kind,
            queue_id = event.interaction_queue_id, reason = reason and tostring(reason)}, entry and entry.attempt)
        if kind == "started" then
            if entry then
                if entry.bag == QUEUED_FURNITURE and entry.bag == bag and entry.queueId == nil then
                    entry.queueId = event.interaction_queue_id
                end
                return
            end
            entry = nativeEntry(who, bag, target, event.interaction_queue_id)
            if entry then
                invitationEntries[who] = entry
            else
                History.record("entry_dropped", {initiator = who, bag = bag, reason = "actor_unavailable"})
            end
        elseif entry and entry.bag == bag
            and (event.interaction_queue_id == nil or entry.queueId == nil
                or event.interaction_queue_id == entry.queueId) then
            invitationEntries[who] = nil
            if socialCancel(kind, reason) then
                if entry.attempt then
                    guarded(entry.attempt, socialInterruption, who, bag, kind, entry.queueId)
                else
                    History.socialInterruption(nil, who, bag, kind, entry.queueId)
                    if playerInitiated(entry) or (entry.reason == nil and who == controlledId()) then
                        notify(who, "social_event_interrupted")
                    end
                end
            elseif entry.attempt then
                local userCanceled = kind == "canceled" and cancelReason(reason, "User")
                if userCanceled then
                    release(entry.attempt)
                    log(entry.attempt, "invitation_preparation_cancelled")
                else
                    guarded(entry.attempt, fail, "The queued invitation " .. kind, "queue_failed")
                end
            end
        end
        return
    end
    local active = participants[who]
    if active then guarded(active, onAttemptAction, kind, event, who, target, bag) end
end

local function validated(attempt, step, result)
    if not result.valid or result.route_uncertain then
        fail(attempt, step .. ": " .. tostring(result.code or "uncertain goal route"), result.code or "no_matching_scenes")
        return false
    end
    if attempt.seats and result.furniture_pair_id ~= attempt.seats.id then
        fail(attempt, step .. ": SceneZOI did not confirm the selected sofa pair", "furniture_unavailable")
        return false
    end
    return true
end

local function discoverVenue(attempt, step, participants)
    local selected = not attempt.searchVenue and attempt.exactFurnitureSearch and attempt.furniture or nil
    request(attempt, step, "find_furniture", {origin_id = attempt.initiator, radius_m = 100, furniture_id = selected,
        include_unavailable = true, participants = participants})
end

local function selectSofaSeats(attempt, rows)
    local furniture = manager():FindGameObject(entity(attempt.furniture))
    if not furniture then fail(attempt, "Selected sofa is no longer loaded", "furniture_unavailable"); return end
    local floor = assert(inzoi.getB2Subsystem("FB2PathFindSystem"), "Path finder unavailable")
    local hasSeats = false
    for _, row in ipairs(rows) do
        if row.furniture_id == attempt.furniture and row.profile.kind == "sofa.pair" and row.available then
            hasSeats = true
            local seats = Sofa.seats(row)
            if seats and Sofa.points(seats, furniture, floor) then
                attempt.seats = seats
                log(attempt, "sofa_pair_selected", {spots = row.sitting_spots})
                request(attempt, "definitions", "get_definitions")
                return
            end
        end
    end
    if hasSeats then
        fail(attempt, "No walkable approach to an available sofa pair", "walk_failed")
    else
        fail(attempt, "No adjacent sofa seats available for this roster", "furniture_unavailable")
    end
end

local pickerFailureNotices = {
    initiator_not_controlled = true,
    partner_ineligible = true,
    picker_busy = true,
    session_already_running = true,
    transport_timeout = true,
}

local function pickerFailureNotice(code)
    return pickerFailureNotices[code] and code or "picker_unavailable"
end

local function waitForResume(attempt, resume)
    attempt.phase, attempt.resume = "awaiting_resume", resume
    log(attempt, "waiting_for_game_to_resume")
end

local function waitForControl(attempt, resume)
    attempt.phase, attempt.resume = "awaiting_control", resume
    attempt.controlWaitStarted = attempt.controlWaitStarted or os.time()
    log(attempt, "waiting_for_initiator_control")
end

local function selectPartner(attempt, chosen)
    local owner, partner = actor(attempt.initiator), actor(chosen)
    if not Eligibility.canInvite(owner, partner) then
        fail(attempt, "The selected pair no longer meets the native invitation rules", "not_eligible")
        return
    end
    if participants[chosen] then
        fail(attempt, "The selected partner is already preparing another encounter", "busy")
        return
    end
    if eventBlocked(attempt, owner, partner) then return end
    attempt.partner = chosen
    attempt.controlWaitStarted, attempt.pickerControlChanged = nil, nil
    participants[chosen] = attempt
    attempt.phase, attempt.deadline = "preflight", os.time() + 45
    if attempt.kind == "sofa.pair" then
        discoverVenue(attempt, "sofa_seats", {attempt.initiator, chosen})
    else
        request(attempt, "definitions", "get_definitions")
    end
end

local function openPicker(attempt)
    if controlledId() ~= attempt.initiator then
        waitForControl(attempt, openPicker)
        return
    end
    if not Initiative.isSimulationRunning() then
        waitForResume(attempt, openPicker)
        return
    end
    local actors, owner = manager(), actor(attempt.initiator)
    local candidates = Json.array({attempt.initiator})
    local disabled, selectable = {}, 0
    -- SceneZOI locks the first slot. Evaluate invitation and event rules on confirmation.
    for _, current in pairs(actors:GetAllEntities(inzoi.EB2EntityType.Character)) do
        local nativeId = current:GetEntityId()
        local who = id(nativeId)
        if who ~= attempt.initiator and current:IsSpawned() then
            local candidate = actors:FindCharacter(nativeId)
            if Eligibility.meetsRelationshipThreshold(owner, candidate) then
                candidates[#candidates + 1] = who
                if WitnessNative.isGhost(candidate) then
                    disabled[who] = "Ghosts cannot be invited."
                else
                    selectable = selectable + 1
                end
            end
        end
    end
    if selectable == 0 then
        fail(attempt, "No eligible partners are loaded", "no_eligible_partners")
        return
    end
    attempt.phase, attempt.deadline = "picking", os.time() + PICKER_TIMEOUT_SECONDS
    attempt.pickerCount = (attempt.pickerCount or 0) + 1
    attempt.pickerControlChanged = nil
    attempt.pickerStep = attempt.pickerCount == 1 and "picker" or "picker-" .. attempt.pickerCount
    request(attempt, attempt.pickerStep, "open_participant_picker", {
        mode = "roster", self = "required", min = 2, max = 2, nearby = true,
        candidate_ids = candidates, disabled = next(disabled) and disabled or nil,
    })
end

local function recoverDisplacedZoi(attempt, who, walk, other, initiator, partner)
    if attempt.phase ~= "walking" or attempt.reapproachUsed
        or not walk.reported or walk.hadOverlap
        or (attempt.npc and not other.hadOverlap) then return false end
    if eventBlocked(attempt, initiator, partner) then return true end
    local person = actor(who)
    if walk.userAction then
        log(attempt, "walk_recovery_blocked", {participant = who, reason = "player_action", action = walk.userAction})
        return false
    end
    local ready = queueReadyForRetry(person)
    if ready == nil then
        local actions = interaction(person)
        local nextAction = (actions.InteractionQueue or {})[1]
        log(attempt, "walk_recovery_blocked", {participant = who, reason = "other_action",
            action = tostring(actions:GetCurrentInteractionBagId()),
            play_reason = tostring(actions:GetCurrentInteractionPlayReason()),
            next_action = nextAction and tostring(nextAction.InteractionBagId)})
        return false
    end
    if not ready then return true end
    if not furnitureStillThere(attempt) then
        fail(attempt, "The selected furniture changed before the Zoi could return", "furniture_unavailable")
        return true
    end
    if attempt.searchVenue and not roomReady(attempt, initiator, partner,
        {attempt.walks[attempt.initiator].point, attempt.walks[attempt.partner].point}) then return true end
    local floor = inzoi.getB2Subsystem("FB2PathFindSystem")
    if not Ground.walkable(floor, walk.point) then return false end

    attempt.reapproachUsed = true
    walk.finished, walk.reported = nil, nil
    log(attempt, other.hadOverlap and "walk_return_after_overlap" or "walk_return_after_drift",
        {participant = who})
    queueWalk(attempt, person, who, walk, WALK_RETRY)
    return true
end

local function arrived(attempt)
    local initiator, partner = confirmPair(attempt)
    local first, second = attempt.walks[attempt.initiator], attempt.walks[attempt.partner]
    local bothFinished = first and second and first.finished and second.finished
    local wait = attempt.partnerWait
    if wait then
        if PartnerWait.playerQueued(interaction(wait.who == attempt.initiator and initiator or partner)) then
            fail(attempt, "A player command superseded the wait for " .. wait.who, "walk_cancelled")
            return false
        end
        -- A displaced Zoi may need the existing return walk. Free our slot first.
        if bothFinished then PartnerWait.release(attempt, actor, "partner_arrived") end
    end
    local floor = attempt.ground and inzoi.getB2Subsystem("FB2PathFindSystem")
    local displaced
    for _, who in ipairs({attempt.initiator, attempt.partner}) do
        local walk = attempt.walks[who]
        if walk and walk.finished then
            if attempt.ground and not Ground.walkable(floor, walk.point) then
                fail(attempt, "A ground arrival point became unavailable for " .. who, "walk_failed")
                return false
            end
            local person = who == attempt.initiator and initiator or partner
            local position = person:GetLocation()
            local horizontal = math.sqrt((position.X - walk.point.X)^2 + (position.Y - walk.point.Y)^2)
            -- ClickMove takes a floor point; GetLocation includes the Zoi's capsule height.
            local height = math.abs(position.Z - walk.point.Z)
            local limit = horizontalLimit(attempt)
            if horizontal <= limit and height <= MAX_WALK_HEIGHT_CM then
                if not walk.reported then
                    walk.reported = true
                    log(attempt, "walk_arrived", {participant = who, horizontal_cm = horizontal, height_cm = height})
                    if not bothFinished and not walk.userAction and not attempt.partnerWait then
                        PartnerWait.begin(attempt, who, interaction(person), walk, function()
                            return queue(attempt, person, entity(), walk.point, PartnerWait.bag, false)
                        end)
                    end
                end
            elseif bothFinished then
                local problem = string.format("Walk ended away from the target for %s (%.1f cm across, %.1f cm in height)",
                    who, horizontal, height)
                if displaced or height > MAX_WALK_HEIGHT_CM then
                    fail(attempt, problem, "walk_failed")
                    return false
                end
                displaced = {who = who, walk = walk, other = walk == first and second or first, problem = problem}
            end
        end
    end
    -- A paired walk can push the first arrival away before the other walk or
    -- its native recovery finishes. Only try to return to an already verified spot.
    if displaced then
        if not recoverDisplacedZoi(attempt, displaced.who, displaced.walk, displaced.other, initiator, partner) then
            fail(attempt, displaced.problem, "walk_failed")
        end
        return false
    end
    return bothFinished == true
end

local function deliverConsequence(attempt, name, ...)
    local ok, problem = pcall(Consequences[name], ...)
    if not ok then log(attempt, "consequence_failed", {handler = name, reason = tostring(problem)}) end
end

local function observeWitnesses(attempt, callback, ...)
    local ok, problem = pcall(callback, ...)
    if not ok and not attempt.witnessError then
        attempt.witnessError = true
        log(attempt, "witness_update_failed", {reason = tostring(problem)})
    end
end

local function onOrdinarySighting(attempt, who, seenParticipant, shouldWalkAway)
    local witness, nearbyParticipant = actor(who), actor(seenParticipant)
    local ok, requested = pcall(WitnessNative.addMoodlet, witness, "HZoiGameplay_SawEncounter", nearbyParticipant)
    if not ok then
        log(attempt, "witness_moodlet_failed", {witness = who, reason = tostring(requested)})
    elseif requested then
        log(attempt, "witness_surprised", {witness = who})
    end
    -- The existing Close pool stays nearby without flinching.
    if shouldWalkAway then
        Reaction.begin(who, seenParticipant, attempt.encounter.session_id, actor, witnessBusy)
    end
end

local function stopForWitness(attempt, reason, explanation)
    local args = {session_id = attempt.encounter.session_id, reason = reason}
    if attempt.stopDisplayReason then args.display_reason = explanation end
    request(attempt, "witness-stop", "request_stop", args)
end

local function completed(attempt, record, who, task, index)
    log(attempt, "task_completed", {session = record.session_id, participant = who, task = task, index = index})
    deliverConsequence(attempt, "onCompletion", record, who, task, index)
end

local function observeSession(attempt, snapshot)
    local record = attempt.encounter
    local wasStarted = record.started
    local observed, countsComplete = Ledger.observe(record, snapshot, function(...) completed(attempt, ...) end)
    if not observed then
        History.record("session_observation_ignored", {session = snapshot.session_id or snapshot.id,
            expected_session = record.session_id, revision = snapshot.revision, status = snapshot.phase}, attempt)
        return false
    end
    if Writing then preview("observe", attempt, snapshot, actor) end
    if snapshot.focused ~= nil and snapshot.focused ~= attempt.lastFocus then
        attempt.lastFocus = snapshot.focused
        History.inspect("session_focus", function()
            return {session = record.session_id, focused = snapshot.focused, controlled = controlledId(),
                status = snapshot.phase, scene = snapshot.node_id}
        end, attempt)
    end
    if record.started and not wasStarted then
        if attempt.searchVenue then
            attempt.venueHistory[attempt.initiator] = attempt.candidate.group
        end
        if snapshot.phase == "playing" then record.arrivalPlaybackRevision = snapshot.revision end
        log(attempt, "session_started", {scene = snapshot.node_id, session = record.session_id,
            evidence = snapshot.name or snapshot.phase, revision = snapshot.revision, focused = snapshot.focused})
        local onPlaybackStarted = attempt.onPlaybackStarted
        attempt.onPlaybackStarted = nil
        if attempt.invitationOrigin == "player" and rememberDate then
            -- Account for a shared date only once playback is confirmed. A
            -- missing or expired event cannot veto a player invitation.
            local ok, key = pcall(Events.playingDateKey, entity(attempt.initiator), entity(attempt.partner))
            if ok then attempt.dateKey = key end
        end
        if attempt.dateKey and rememberDate then
            rememberDate(attempt.initiator, attempt.partner, attempt.dateKey)
            log(attempt, "date_playback", {date_key = attempt.dateKey})
        end
        if onPlaybackStarted then
            local cooldown = onPlaybackStarted()
            if cooldown then log(attempt, "initiative_cooldown", cooldown) end
        end
    end
    if snapshot.phase == "ended" or snapshot.name == "session_ended" then
        local result = Ledger.finish(record, snapshot, countsComplete)
        local origin = result.stop_origin or {}
        log(attempt, "session_ended", {session = record.session_id, outcome = result.plan and result.plan.outcome,
            reason = result.stop_reason, cleanup = result.cleanup_code, restored = result.cleanup_complete,
            playback = record.started == true, playing_seconds = result.playing_seconds, focused = snapshot.focused,
            stop_source = origin.source, stop_addon = origin.addon_id, stop_code = origin.reason,
            completions = record.completions, task_counts_complete = countsComplete,
            outcome_eligible = result.apply_outcome})
        observeWitnesses(attempt, Witness.finish, record, result, function(who)
            if not participants[who] or participants[who] == attempt then return actor(who) end
        end, function(...) log(attempt, ...) end)
        if result.apply_outcome then
            deliverRelationship(attempt, "onResult", record, result, actor(attempt.initiator), actor(attempt.partner))
            deliverConsequence(attempt, "onResult", record, result)
            if Writing then preview("finish", attempt, snapshot, result, actor) end
        end
        release(attempt)
    elseif snapshot.phase == "exiting" then
        attempt.phase = "exiting"
    elseif record.started and attempt.phase == "starting" then
        attempt.phase = "playing"
    end
    return true
end

local function observeByRequest(attempt, operation, args)
    attempt.observationSerial = attempt.observationSerial + 1
    local step = "observe-" .. attempt.observationSerial
    attempt.observation = {step = step, operation = operation}
    attempt.nextObservation = os.time() + OBSERVATION_INTERVAL
    request(attempt, step, operation, args)
end

local function readEndedResult(attempt)
    observeByRequest(attempt, "get_session_result", {session_id = attempt.encounter.session_id})
end

local function onObservation(attempt, reply)
    local operation = attempt.observation.operation
    attempt.observation = nil
    local result = reply.result
    if not reply.ok then
        if operation == "get_session" and reply.code == "session_not_found" then
            readEndedResult(attempt)
            return
        end
        attempt.observationFailures = (attempt.observationFailures or 0) + 1
        if attempt.observationFailures >= 2 then fail(attempt, "Session outcome unavailable: " .. tostring(reply.code)) end
        return
    end
    attempt.observationFailures = nil
    if operation == "get_request_status" then
        if result.phase == "failed" then
            local cancellation = attempt.startCancellation
            fail(attempt, cancellation and cancellation.reason or result.code or "start_failed",
                cancellation and cancellation.notice or result.code)
        elseif type(result.session_id) == "string" then
            if result.phase == "ended" then
                attempt.encounter.session_id = result.session_id
                readEndedResult(attempt)
            else
                observeByRequest(attempt, "get_session", {session_id = result.session_id})
            end
        end
    elseif operation == "get_session" then
        if not result.session or not observeSession(attempt, result.session) then fail(attempt, "Could not match the current session") end
    elseif not result.result or not observeSession(attempt, result.result) then
        fail(attempt, "No verified ended result for the selected encounter")
    end
end

local function prepareArguments(attempt)
    confirmPair(attempt)
    -- SceneZOI preflights the roster against authored roles and joint goals.
    local roster = {attempt.initiator, attempt.partner}
    local args, reason, stageIntent = makeArguments(attempt.actionDefinitions, attempt.initiator, roster, attempt.furniture,
        attempt.seats and attempt.seats.id)
    if not args then fail(attempt, reason, reason); return false end
    if attempt.npc then args.background = true end
    args.expected_group_id = attempt.eventGroup
    attempt.args, attempt.stageIntent = args, stageIntent
    return true
end

local function nextVenue(attempt)
    attempt.candidateIndex = (attempt.candidateIndex or 0) + 1
    local candidate = attempt.candidates[attempt.candidateIndex]
    if not candidate then
        fail(attempt, "No compatible reachable venue", "no_matching_scenes")
        return
    end
    attempt.candidate = candidate
    attempt.kind, attempt.furniture, attempt.seats = candidate.kind, candidate.furniture_id, candidate.seats
    attempt.ground, attempt.groundAnchor = candidate.ground, candidate.groundAnchor
    if prepareArguments(attempt) then
        validation(attempt, "venue-" .. attempt.candidateIndex)
    end
end

local function collectVenues(attempt, rows)
    local initiator, partner = confirmPair(attempt)
    local fallbackAnchor = initiator:GetGenderType() == inzoi.EB1GenderType.Male
        and attempt.initiator or attempt.partner
    local candidates, reason, rejected = NpcVenue.candidates(initiator, partner, rows, nil, function(option, floor)
        option.furniture = option.furniture_id
        if option.kind == "sofa.pair" then
            option.seats = Sofa.seats(option.row)
            if not option.seats then return end
        elseif option.kind == "ground" then
            option.ground, option.groundAnchor = option.point, fallbackAnchor
        end
        local points, furniture = arrivalPoints(option, initiator, partner, floor)
        if furniture then option.furniture_yaw = furniture:GetRotation().Yaw end
        return points
    end, attempt.venueHistory[attempt.initiator])
    attempt.candidates = candidates
    log(attempt, "venues_ranked", {count = #candidates, reason = reason, rejected = rejected, furniture_rows = #rows,
        previous_group = attempt.venueHistory[attempt.initiator], first_group = candidates[1] and candidates[1].group})
    if #candidates == 0 then
        fail(attempt, reason or "No reachable venue", "no_reachable_venue")
        return
    end
    request(attempt, "definitions", "get_definitions")
end

local function queueInvitation(attempt, initiator, partner)
    if eventBlocked(attempt, initiator, partner) then return end
    if not Eligibility.canInvite(initiator, partner) then
        fail(attempt, "The pair no longer meets the native invitation rules", "not_eligible")
        return
    end
    local entry = attempt.entry
    if entry and not currentEntry(interaction(initiator), entry) then
        fail(attempt, "The queued invitation is no longer current", "queue_failed")
        return
    end
    local queued, reason = queue(attempt, initiator, partner:GetEntityId(), partner:GetLocation(), INVITE,
        entry ~= nil)
    if attempts[attempt.nonce] ~= attempt then return end
    if not queued then
        local denied = reason == inzoi.EB1AddInteractionQueueResult.EnqueueConditionCheckFail
        fail(attempt, "Invitation enqueue failed: " .. tostring(reason), denied and "not_eligible" or "queue_failed")
        return
    end
    attempt.invitationQueued = true
    log(attempt, attempt.conversationRetried and "invitation_requeued" or "invitation_queued")
    attempt.entry = nil
    finishEntry(entry)
end

local function ask(attempt, initiator, partner, result)
    if attempt.entry and not Initiative.isSimulationRunning() then
        waitForResume(attempt, function(active) ask(active, initiator, partner, result) end)
        return
    end
    if attempt.ground then
        -- Keep the preflight's scene and roles so the same Zoi anchors playback
        -- at the clicked or explicitly selected location.
        attempt.args.scene_id, attempt.args.bindings = result.scene_id, result.bindings
        attempt.groundAnchor = assert(result.anchor_participant_id, "SceneZOI did not identify the ground anchor")
    end
    attempt.phase, attempt.deadline = "conversation", os.time() + 90
    queueInvitation(attempt, initiator, partner)
end

local function askWhenAvailable(attempt, initiator, partner, result)
    local first, second = Initiative.readiness(initiator), Initiative.readiness(partner)
    if not first or not second then
        fail(attempt, "A Zoi became unavailable for the autonomous invitation", "busy")
    elseif first == "ready" and second == "ready" and Initiative.isSimulationRunning() then
        if attempt.phase == "awaiting_availability"
            and not roomReady(attempt, initiator, partner, attempt.candidate.arrival_points) then return end
        attempt.pendingInvitationResult = nil
        ask(attempt, initiator, partner, result)
    elseif attempt.phase ~= "awaiting_availability" then
        attempt.phase, attempt.deadline = "awaiting_availability", os.time() + INVITATION_AVAILABILITY_SECONDS
        attempt.pendingInvitationResult = result
        log(attempt, "invitation_waiting_for_availability", {initiator_state = first, partner_state = second})
    end
end

local function considerVenue(attempt, result)
    if not result.valid or result.route_uncertain
        or (attempt.seats and result.furniture_pair_id ~= attempt.seats.id) then
        log(attempt, "venue_rejected", {reason = result.code or "route_uncertain"})
        nextVenue(attempt)
        return
    end
    local initiator, partner = confirmPair(attempt)
    if attempt.npc and not (Initiative.readiness(initiator) and Initiative.readiness(partner)) then
        fail(attempt, "The NPC pair is busy", "busy")
        return
    end
    local candidate = attempt.candidate
    local actualAnchor = attempt.ground and assert(result.anchor_participant_id, "SceneZOI did not identify the ground anchor")
    if actualAnchor and actualAnchor ~= candidate.groundAnchor then
        local points = candidate.arrival_points
        points[1], points[2] = points[2], points[1]
        candidate.groundAnchor = actualAnchor
    end
    local claimed, reason = NpcVenue.claim(attempt.nonce, candidate, initiator, partner)
    if not claimed then
        log(attempt, "venue_rejected", {reason = reason})
        nextVenue(attempt)
        return
    end
    log(attempt, "venue_claimed", {site = candidate.site_id, room = candidate.room_purpose,
        kind = candidate.kind, furniture_id = candidate.furniture_id, assigned_bed = candidate.assigned,
        venue_group = candidate.group, repeat_fallback = candidate.group == attempt.venueHistory[attempt.initiator],
        occupied_room_fallback = candidate.occupied})
    if attempt.npc then
        askWhenAvailable(attempt, initiator, partner, result)
    else
        ask(attempt, initiator, partner, result)
    end
end

local function arrivalReady(attempt)
    local initiator, partner = confirmPair(attempt)
    if eventBlocked(attempt, initiator, partner) then return end
    if not arrived(attempt) then
        if attempts[attempt.nonce] == attempt then
            fail(attempt, "Could not confirm both arrivals", "walk_failed")
        end
        return
    end
    local points = {attempt.walks[attempt.initiator].point, attempt.walks[attempt.partner].point}
    if attempt.searchVenue and not roomReady(attempt, initiator, partner, points) then return end
    local floor = inzoi.getB2Subsystem("FB2PathFindSystem")
    if not floor or not floor:IsOnWalkableGrid(points[1]) or not floor:IsOnWalkableGrid(points[2]) then
        fail(attempt, "The arrival points became unavailable", "walk_failed")
        return
    end
    if not furnitureStillThere(attempt) then
        fail(attempt, "The selected furniture changed during arrival", "furniture_unavailable")
        return
    end
    return initiator, partner
end

local function startAfterPrivacy(attempt, witnesses)
    attempt.phase, attempt.deadline = "starting", os.time() + 60
    attempt.encounter = Ledger.new(requestId(attempt, "start"), client.client_id, attempt, attempt.args.participants)
    attempt.encounter.arrivalWitnesses = witnesses
    local locations = {}
    for witnessId in pairs(witnesses) do
        local witness = actor(witnessId)
        if witness then locations[witnessId] = witness:GetLocation() end
    end
    attempt.encounter.arrivalWitnessLocations = locations
    attempt.observationSerial, attempt.nextObservation = 0, os.time() + OBSERVATION_INTERVAL
    if attempt.invitationOrigin then
        local context = attempt.args.context or {}
        context[ADDON_ID] = {
            version = 1,
            invitation_origin = attempt.invitationOrigin,
            initiator_id = attempt.initiator,
            stage_intent = attempt.stageIntent,
        }
        attempt.args.context = context
    end
    request(attempt, "start", "start_autonomous_scene", attempt.args)
end

local function retryPrivacy(attempt, reason, witness)
    local privacy = attempt.arrivalPrivacy
    privacy.pending = nil
    log(attempt, "arrival_privacy_unresolved", {revision = privacy.revision, reason = reason, witness = witness})
    if privacy.revision >= ARRIVAL_PRIVACY_RETRIES then
        fail(attempt, "Could not confirm privacy at the venue: " .. reason)
        return
    end
    privacy.next = os.time() + 1
end

local function requestPrivacy(attempt)
    if not arrivalReady(attempt) then return end
    local privacy = attempt.arrivalPrivacy
    privacy.revision = privacy.revision + 1
    local token = requestId(attempt, "arrival-privacy-" .. privacy.revision)
    local owner = carrier()
    privacy.pending = {token = token, carrier = id(owner:GetEntityId()), expires = os.time() + ARRIVAL_PRIVACY_REPLY_SECONDS}
    History.record("arrival_privacy_requested", {revision = privacy.revision, carrier = privacy.pending.carrier,
        request = token, timeout_s = ARRIVAL_PRIVACY_REPLY_SECONDS}, attempt)
    local points = {}
    for _, who in ipairs(attempt.args.participants) do
        local point = attempt.walks[who].point
        points[who] = {x = point.X, y = point.Y, z = point.Z}
    end
    local ok, problem = pcall(inzoi.message.send_to_client, owner:GetEntityId(), "HZoiGameplay.WitnessTrace",
        Json.encode({kind = "arrival", token = token, revision = privacy.revision,
            participants = attempt.args.participants, points = points}))
    if not ok then retryPrivacy(attempt, tostring(problem)) end
end

local function onArrivalPrivacy(attempt, reply, who)
    local privacy = attempt.arrivalPrivacy
    local pending = privacy and privacy.pending
    if not pending or pending.token ~= reply.token or pending.carrier ~= who
        or reply.revision ~= privacy.revision or os.time() >= pending.expires then
        History.record("arrival_privacy_ignored", {carrier = who, expected_carrier = pending and pending.carrier,
            revision = reply.revision, expected_revision = privacy and privacy.revision,
            pending = pending ~= nil, expired = pending and os.time() >= pending.expires}, attempt)
        return
    end
    if reply.diagnostic then
        retryPrivacy(attempt, tostring(reply.diagnostic))
        return
    end
    local meta = type(reply.observations) == "table" and getmetatable(reply.observations)
    if not meta or meta.__jsonkind ~= "array" then
        retryPrivacy(attempt, "observations_invalid")
        return
    end
    if not arrivalReady(attempt) then return end
    local walls = Walls.resolve(reply, attempt.args.participants)
    if walls and (walls.blocked_rays > 0 or walls.wall_error) then
        log(attempt, "arrival_wall_check", walls)
    end
    local ok, witnesses, reason, witness, evidence, ghosts = pcall(ArrivalPrivacy.evaluate, attempt.args.participants,
        reply.observations, actor, WitnessNative.relationshipScore)
    if not ok or witnesses == nil then
        retryPrivacy(attempt, ok and reason or tostring(witnesses), witness)
        return
    end
    if ghosts and #ghosts > 0 then
        log(attempt, "arrival_ghosts_ignored", {witnesses = Json.array(ghosts)})
    end
    if witnesses == false then
        log(attempt, "arrival_privacy_denied", {witness = witness, reason = reason, check = evidence})
        fail(attempt, reason, "arrival_privacy_denied")
        return
    end
    log(attempt, "arrival_privacy_confirmed", {visible = #reply.observations})
    attempt.arrivalPrivacy = nil
    startAfterPrivacy(attempt, witnesses)
end

local function continueEntry(attempt)
    if not attempt.npc and not Initiative.isSimulationRunning() then
        waitForResume(attempt, continueEntry)
        return
    end
    if attempt.searchVenue then
        discoverVenue(attempt, "venues", {attempt.initiator, attempt.partner})
    elseif attempt.ground then
        openPicker(attempt)
    else
        discoverVenue(attempt, "venue")
    end
end

local function checkSessionMembership(attempt, sessions)
    local partnerBusy = false
    for _, session in ipairs(sessions) do
        for _, participant in ipairs(session.participants or {}) do
            if participant.id == attempt.initiator then
                fail(attempt, "The initiating Zoi is already in a SceneZOI session", "session_already_running")
                return
            end
            if participant.id == attempt.partner then partnerBusy = true end
        end
    end
    if partnerBusy then
        fail(attempt, "The selected partner is already in a SceneZOI session", "participant_busy")
    else
        continueEntry(attempt)
    end
end

local function onResponse(attempt, reply)
    local prefix = "encounter." .. attempt.nonce .. "."
    if reply.request_id:sub(1, #prefix) ~= prefix then return end
    local step = reply.request_id:sub(#prefix + 1)
    if not (reply.ok and step:match("^observe%-") and attempt.phase == "playing") then
        History.inspect("api_reply", function()
            local result = reply.result or {}
            local snapshot = result.session or result.result or result
            return {request = reply.request_id, step = step, ok = reply.ok, code = reply.code,
                result_code = result.code, valid = result.valid, route_uncertain = result.route_uncertain,
                opened = result.opened, accepted = result.accepted, scene = result.scene_id or snapshot.node_id,
                bindings = result.bindings, anchor = result.anchor_participant_id, seat_pair = result.furniture_pair_id,
                session = snapshot.session_id or snapshot.id, status = snapshot.phase,
                host = step == "features" and reply.instance_id or nil, framework_build = result.runtime_build,
                sessions = result.sessions and #result.sessions, furniture_rows = result.furniture and #result.furniture,
                detail = (result.message or reply.message) and History.errorCode(result.message or reply.message)}
        end, attempt)
    end
    if step == "cancel-start" then
        log(attempt, "start_cancel_reply", {ok = reply.ok, code = reply.code})
        return
    end
    if Writing and step:match("^ambient%-") then
        History.record("ambient_reply", {step=step, ok=reply.ok, code=reply.code}, attempt)
        return
    end
    if step:match("^speech%-") then
        if not reply.ok then log(attempt, "witness_speech_rejected", {code=reply.code}) end
        return
    end
    if step == "witness-stop" then
        log(attempt, "witness_stop_reply", {ok = reply.ok, code = reply.code})
        return
    end
    if step:match("^observe%-") then
        if attempt.observation and step == attempt.observation.step then onObservation(attempt, reply) end
        return
    end
    if not reply.ok and step == "start" and reply.code == "transport_timeout" then
        -- A missing acknowledgment does not prove that playback failed to start.
        if attempt.phase == "starting" then attempt.nextObservation = os.time() end
        return
    end
    local isPicker = step:match("^picker") ~= nil
    if isPicker and (attempt.phase ~= "picking" or step ~= attempt.pickerStep) then return end
    if isPicker and not reply.ok and reply.code == "game_paused" then
        waitForResume(attempt, openPicker)
        return
    end
    if isPicker and not reply.ok and (reply.code == "initiator_not_controlled"
        or reply.code == "picker_unavailable"
            and (attempt.pickerControlChanged or controlledId() ~= attempt.initiator)) then
        waitForControl(attempt, openPicker)
        return
    end
    if not reply.ok then
        local notice = isPicker and pickerFailureNotice(reply.code) or reply.code
        fail(attempt, step .. ": " .. tostring(reply.code) .. " " .. tostring(reply.message or ""),
            notice, step .. ":" .. tostring(reply.code))
        return
    end
    local result = reply.result
    if step == "features" then
        for _, key in ipairs(FEATURES) do
            if result.features[key] ~= 1 then fail(attempt, "Missing SceneZOI feature " .. key, "update_scenezoi"); return end
        end
        if not attempt.searchVenue then
            for _, key in ipairs({"participant_picker", "participant_picker_proximity"}) do
                if result.features[key] ~= 1 then fail(attempt, "Missing SceneZOI feature " .. key, "update_scenezoi"); return end
            end
        end
        attempt.sessionSpeech = result.features.session_speech == 1
        attempt.preserveGroup = result.features.preserve_gameplay_group == 1
        attempt.requireUngrouped = result.features.require_ungrouped == 1
        if not canPreserveGroup(attempt, attempt.eventGroup) then
            fail(attempt, "Cannot preserve gameplay group", "update_scenezoi")
            return
        end
        attempt.stopDisplayReason = result.features.stop_session_display_reason == 1
        attempt.exactFurnitureSearch = result.features.exact_furniture_search == 1
        if attempt.npc and result.features.background_sessions ~= 1 then
            fail(attempt, "SceneZOI does not support background sessions", "update_scenezoi")
        elseif not attempt.npc and result.features.session_registry == 1 then
            request(attempt, "sessions", "list_sessions")
        else
            continueEntry(attempt)
        end
    elseif step == "sessions" then
        checkSessionMembership(attempt, result.sessions or {})
    elseif step == "venues" then
        collectVenues(attempt, result.furniture)
    elseif step == "venue-" .. tostring(attempt.candidateIndex) then
        considerVenue(attempt, result)
    elseif isPicker then
        if not result or not result.accepted then
            fail(attempt, "The participant picker did not acknowledge opening", "picker_unavailable")
        end
    elseif step == "venue" then
        local selected
        for _, furniture in ipairs(result.furniture) do
            if furniture.furniture_id == attempt.furniture
                and FurnitureKind.supported(furniture.profile.kind) then
                selected = furniture
                break
            end
        end
        if not selected then fail(attempt, "Selected object has no supported furniture profile", "unsupported_venue"); return end
        attempt.kind = selected.profile.kind
        -- A sofa pair can be usable if one of its occupants is chosen in the picker.
        if FurnitureKind.wholeObject(attempt.kind) and selected.status == "occupied" then
            fail(attempt, "Selected furniture is occupied", "furniture_unavailable")
            return
        end
        openPicker(attempt)
    elseif step == "sofa_seats" then
        confirmPair(attempt)
        selectSofaSeats(attempt, result.furniture)
    elseif step == "definitions" then
        attempt.actionDefinitions = result.actions
        if attempt.searchVenue then
            nextVenue(attempt)
        else
            if prepareArguments(attempt) then validation(attempt, "invitation") end
        end
    elseif step == "invitation" then
        if not validated(attempt, step, result) then return end
        local initiator, partner = confirmPair(attempt)
        ask(attempt, initiator, partner, result)
    elseif step == "arrival" then
        if attempt.phase ~= "arrival" or not validated(attempt, step, result) then return end
        if attempt.ground then
            if result.scene_id ~= attempt.args.scene_id or not result.bindings
                or result.anchor_participant_id ~= attempt.groundAnchor then
                fail(attempt, "SceneZOI could not confirm the selected ground scene", "no_matching_scenes")
                return
            end
            for role, who in pairs(attempt.args.bindings) do
                if result.bindings[role] ~= who then
                    fail(attempt, "SceneZOI changed the roles after the ground approach", "no_matching_scenes")
                    return
                end
            end
        end
        attempt.args.scene_id, attempt.args.bindings = result.scene_id, result.bindings
        attempt.phase, attempt.deadline = "arrival_privacy", os.time() + 12
        attempt.arrivalPrivacy = {revision = 0}
        requestPrivacy(attempt)
    elseif step == "start" then
        assert(result.accepted, "SceneZOI did not accept the start")
        log(attempt, "start_accepted", {scene = result.scene_id, stages = result.stages})
    end
end

local function onSessionEvent(attempt, event)
    if event.name == "participant_picker_finished" and attempt.phase == "picking"
        and event.request_id == requestId(attempt, attempt.pickerStep) then
        local roster = event.participants
        local chosen = roster and roster[2]
        History.record("picker_result", {code = event.outcome, selected = chosen, request = event.request_id}, attempt)
        if event.outcome == "cancelled" then
            log(attempt, "picker_cancelled")
            release(attempt)
        elseif event.outcome == "confirmed" and type(chosen) == "string" and chosen:match("^%d+$")
            and #roster == 2 and roster[1] == attempt.initiator and chosen ~= attempt.initiator then
            selectPartner(attempt, chosen)
        elseif event.outcome == "unavailable" and event.code == "no_candidates" then
            fail(attempt, "No eligible partners are nearby", "no_eligible_partners")
        elseif event.outcome == "unavailable"
            and (attempt.pickerControlChanged or controlledId() ~= attempt.initiator) then
            waitForControl(attempt, openPicker)
        else
            fail(attempt, "Participant picker finished: " .. tostring(event.outcome), "picker_unavailable")
        end
        return
    end
    if not attempt.encounter or event.request_id ~= attempt.encounter.request_id
        or event.addon_id ~= "hzoi.gameplay" then return end
    if event.name == "session_start_failed" and not attempt.encounter.started then
        History.record("session_start_failed", {code = event.code, request = event.request_id,
            detail = event.message and History.errorCode(event.message)}, attempt)
        local cancellation = attempt.startCancellation
        fail(attempt, cancellation and cancellation.reason or event.code, cancellation and cancellation.notice or event.code)
    elseif event.name == "session_preparing" or event.name == "session_started" or event.name == "task_completed"
        or event.name == "node_entered" or event.name == "node_preparing"
        or event.name == "game_clock_changed" or event.name == "session_ending" or event.name == "session_ended" then
        if event.name ~= "game_clock_changed" and event.name ~= "task_completed" then
            History.record("scene_event", {kind = event.name, session = event.session_id or event.id,
                scene = event.node_id, status = event.phase, code = event.code, revision = event.revision,
                index = event.event_index, request = event.request_id}, attempt)
        end
        observeSession(attempt, event)
    end
end

guarded = function(attempt, callback, ...)
    if not attempt or attempts[attempt.nonce] ~= attempt then return end
    local ok, problem = pcall(callback, attempt, ...)
    if not ok and attempts[attempt.nonce] == attempt then
        local notice = attempt.phase == "walking" and "walk_failed" or nil
        fail(attempt, problem, notice, History.errorCode(problem))
    end
end

function M.on_begin()
    if client then return end
    client = Client.new(ADDON_ID, {
        response = function(reply) guarded(forRequest(reply.request_id), onResponse, reply) end,
        event = function(event)
            if Writing and event.name == "speech_changed" then
                preview("speechEvent", attempts, event)
                return
            end
            guarded(forRequest(event.request_id), onSessionEvent, event)
        end,
        instance_changed = function(previous, current)
            Reaction.reset()
            if Writing then preview("reset") end
            History.record("host_changed", {previous = previous, current = current})
            for _, active in pairs(attempts) do guarded(active, fail, "SceneZOI restarted", "update_scenezoi") end
        end,
    })
    for _, kind in ipairs({"started", "finished", "failed", "canceled"}) do
        local name = "interaction." .. kind
        subscriptions[name] = inzoi.event.on(name, function(info) onNativeEvent(kind, info) end)
    end
    pollNpc, rememberDate = Initiative.new(M.beginNpc, Eligibility.canInvite, function(who)
        return participants[who] ~= nil or invitationEntries[who] ~= nil
    end, resetVenueHistory, Writing and Writing.interest, Writing and Writing.opportunity)
    History.begin(client.client_id)
    log(nil, "simulation_ready", {history_schema = 1, gameplay_build = History.build})
end

local function newAttempt(who, nonce, partner, origin)
    if not client or attempts[nonce] or participants[who] or (partner and participants[partner]) then return end
    local now = os.time()
    local attempt = {nonce = nonce, initiator = who, partner = partner, invitationOrigin = origin, phase = "preflight",
        createdAt = now, deadline = now + 45, walks = {}, dialogue = {}}
    attempts[nonce], participants[who] = attempt, attempt
    if partner then participants[partner] = attempt end
    return attempt
end

local function invitationBusy(active, who)
    if active and active.encounter and active.encounter.started then return "session_already_running" end
    if active and active.initiator == who and active.phase == "picking" then return "picker_busy" end
    return "busy"
end

local function recordStart(attempt, path)
    History.inspect("attempt_started", function()
        local entry, point = attempt.entry, attempt.ground
        attempt.lastControlled = controlledId()
        return {path = path, origin = attempt.invitationOrigin or "unknown", controlled = attempt.lastControlled,
            gameplay_build = History.build,
            queue_id = entry and entry.queueId, bag = entry and entry.bag, click = entry and entry.click,
            ground = point and {x=point.X, y=point.Y, z=point.Z}}
    end, attempt)
end

beginAttempt = function(who, nonce, furniture, ground, entry)
    if not client or who ~= controlledId() then return end
    local attempt = newAttempt(who, nonce, nil, playerInitiated(entry) and "player" or nil)
    if not attempt then
        notify(who, invitationBusy(participants[who], who))
        return
    end
    attempt.furniture, attempt.ground, attempt.entry = furniture, ground, entry
    entry.attempt = attempt
    recordStart(attempt, ground and "ground" or "furniture")
    guarded(attempt, function(active)
        local owner = actor(active.initiator)
        if eventBlocked(active, owner) then return end
        if not Eligibility.moodAllowsInvitation(owner) then
            fail(active, "The initiator's mood does not allow an invitation", "mood_blocked")
            return
        end
        if ground then
            log(attempt, "ground_selected")
            if not Ground.walkable(inzoi.getB2Subsystem("FB2PathFindSystem"), ground) then
                fail(attempt, "The selected ground is not walkable", "ground_unavailable")
                return
            end
        else
            log(attempt, "furniture_selected")
        end
        request(attempt, "features", "get_version")
    end)
    return attempts[nonce] == attempt
end

beginVenueSearch = function(initiatorId, partnerId, npc, onPlaybackStarted, entry)
    if not client then return false, "simulation_unavailable" end
    local first, second = positiveId(initiatorId), positiveId(partnerId)
    if not first or not second or first == second then return false, "partner_ineligible" end
    local initiator, partner = actor(first), actor(second)
    if not Eligibility.canInvite(initiator, partner) then return false, "not_eligible" end
    if npc and not (Initiative.canAct(initiator) and Initiative.readiness(initiator)
        and Initiative.readiness(partner)) then return false, "busy" end
    npcSerial = npcSerial + 1
    local nonce = ("%s-%d-%d"):format(npc and "npc" or "romance", os.time(), npcSerial)
    local origin = npc and "npc" or playerInitiated(entry) and "player" or nil
    local attempt = newAttempt(first, nonce, second, origin)
    if not attempt then return false, invitationBusy(participants[first], first) end
    attempt.searchVenue, attempt.npc = true, npc
    attempt.venueHistory = lastVenueByInviter
    attempt.onPlaybackStarted = onPlaybackStarted
    if entry then
        attempt.entry, entry.attempt = entry, attempt
    end
    recordStart(attempt, npc and "npc" or "romance")
    if eventBlocked(attempt, initiator, partner) then return false end
    if npc then log(attempt, "initiative_selected") end
    guarded(attempt, request, "features", "get_version")
    -- The attempt already reported any synchronous failure.
    if attempts[nonce] ~= attempt then return false end
    return true, nonce
end

function M.beginNpc(initiatorId, partnerId, onPlaybackStarted)
    return beginVenueSearch(initiatorId, partnerId, true, onPlaybackStarted)
end

function M.on_lua_message(self, component, kind, content)
    if Writing and kind == "HZoiGameplay.WritingLocale" and type(content) == "string" then
        if preview("setLanguage", content) then
            inzoi.message.send_to_client(component:GetOwnerEntityId(), "HZoiGameplay.WritingLocaleAck", content)
        end
        return
    end
    if not client then return end
    local who = id(component:GetOwnerEntityId())
    if kind == "HZoiGameplay.FurnitureInvite" then
        local nonce, initiator, furniture = content:match("^(invite%-%d+%-%d+)|([1-9]%d*)|([1-9]%d*)$")
        if not nonce or initiator ~= who or who ~= controlledId() then
            History.record("furniture_click_ignored", {click = nonce, initiator = initiator, recipient = who,
                reason = nonce and "control_changed" or "invalid_command"})
            return
        end
        History.record("furniture_click_received", {click = nonce, initiator = who, furniture = furniture})
        local active = participants[who]
        local owner = actor(who)
        local entry = invitationEntries[who]
        if owner and entry and entry.bag == QUEUED_FURNITURE and entry.queueId and not entry.attempt then
            local actions = interaction(owner)
            if not currentEntry(actions, entry) and not queuedEntry(actions, entry.bag, entry.queueId) then
                invitationEntries[who] = nil
            end
        end
        if active or invitationEntries[who] then
            notify(who, invitationBusy(active, who))
            return
        end
        if not owner or not manager():FindGameObject(entity(furniture)) then
            notify(who, "furniture_unavailable")
            return
        end
        if not queueFurniture(owner, furniture, nil, nonce) then notify(who, "queue_failed") end
        return
    end
    if kind == "HZoiGameplay.WitnessResult" then
        local decoded, reply = pcall(Json.decode, content, 32768)
        local active = decoded and type(reply) == "table" and forRequest(reply.token)
        if not decoded or type(reply) ~= "table" then
            History.record("trace_reply_invalid", {carrier = who})
        end
        if active and active.phase == "arrival_privacy" and reply.kind == "arrival" then
            guarded(active, onArrivalPrivacy, reply, who)
        elseif active and active.phase == "playing" and active.encounter and reply.kind == nil then
            if active.sessionSpeech and not active.encounter.queueSpeech then
                local serial=0
                active.encounter.queueSpeech=function(lines)
                    serial=serial+1
                    local key="witness."..serial
                    request(active,"speech-"..serial,"queue_speech",{session_id=active.encounter.session_id,
                        revision=active.encounter.snapshot.revision,key=key,priority=50,lines=lines})
                end
            end
            observeWitnesses(active, Witness.reply, active.encounter, active.actionDefinitions, content,
                actor, os.time(), function(...) onOrdinarySighting(active, ...) end,
                function(...) stopForWitness(active, ...) end, function(...) log(active, ...) end)
        end
        return
    end
    client:on_message(kind, content)
end

local function conversationBusy(actions)
    return actions:IsCurrentInteractionCoop() or actions:IsPendingCoop()
end

local function retryConversation(attempt, retry, now)
    if now >= retry.expires then
        fail(attempt, "The native conversation approach failed and the Zois did not become free to retry")
        return
    end
    if retry.walking or now < retry.earliest or now == retry.lastCheck then return end
    retry.lastCheck = now
    local initiator, partner = confirmPair(attempt)
    if eventBlocked(attempt, initiator, partner) then return end
    local first, second = interaction(initiator), interaction(partner)
    if conversationBusy(first) or conversationBusy(second) or first:IsPlayingInteraction()
        or second:IsPlayingInteraction() or not first:IsQueueEmpty() or not second:IsQueueEmpty() then return end
    if not retry.staged then
        retry.staged = true
        local walker, other = initiator, partner
        if retry.walker == attempt.partner then walker, other = partner, initiator end
        local floor = inzoi.getB2Subsystem("FB2PathFindSystem")
        local checked, point = pcall(Approach.conversationPoint, walker, other, floor)
        if checked and point then
            retry.walking = true
            local queued, reason = queue(attempt, walker, entity(), point, WALK_RETRY)
            if attempts[attempt.nonce] ~= attempt then return end
            if queued then
                log(attempt, "conversation_reposition_queued",
                    {participant = retry.walker, x = point.X, y = point.Y, z = point.Z})
                return
            end
            retry.walking = nil
            log(attempt, "conversation_reposition_unavailable", {participant = retry.walker, reason = tostring(reason)})
        elseif not checked then
            log(attempt, "conversation_reposition_unavailable", {participant = retry.walker, reason = tostring(point)})
        end
    end
    if retry.requiresReposition and not retry.completed then
        fail(attempt, "Could not reposition the other Zoi for the native invitation")
        return
    end
    attempt.conversationStarted, attempt.conversationDispatched, attempt.conversationWalks = nil, nil, nil
    attempt.coopClearedAt, attempt.lastCoopCheck, attempt.conversationRetry = nil, nil, nil
    -- Only a completed first step can earn a follow-up, and only for the other Zoi.
    attempt.firstRepositionedWalker = not retry.requiresReposition and retry.completed and retry.walker or nil
    attempt.invitationQueued, attempt.conversationRetried = nil, true
    -- The native queue still applies the same acceptance and refusal rules.
    queueInvitation(attempt, initiator, partner)
end

local function tickAttempt(attempt)
    local now = os.time()
    -- SceneZOI can disable the participants' native autonomy during
    -- preparation. Check the option until we hand it the start request.
    if attempt.npc and not attempt.encounter and now >= (attempt.nextAutonomyCheck or 0) then
        attempt.nextAutonomyCheck = now + VENUE_CHECK_INTERVAL
        local first, second = actor(attempt.initiator), actor(attempt.partner)
        if not (Initiative.isPresent(first) and Initiative.isPresent(second)) then
            fail(attempt, "Selected pair is unavailable")
            return
        end
        if not Initiative.canAct(first) then
            fail(attempt, "The initiator no longer has autonomy enabled")
            return
        end
    end
    if attempt.encounter then
        if attempt.phase == "playing" then
            observeWitnesses(attempt, Witness.tick, attempt.encounter, attempt.actionDefinitions, carrier(), os.time())
        end
        if attempt.phase == "starting" then
            local cancellation = attempt.startCancellation
            if cancellation and now >= attempt.deadline then
                fail(attempt, cancellation.reason, cancellation.notice)
                return
            elseif not cancellation and now >= attempt.deadline then
                cancelPendingStart(attempt, "Session start timed out", "timeout")
            end
        end
        if attempt.observation or os.time() < attempt.nextObservation then return end
        local record = attempt.encounter
        if record.session_id then
            observeByRequest(attempt, "get_session", {session_id = record.session_id})
        else
            observeByRequest(attempt, "get_request_status", {request_id = record.request_id})
        end
        return
    end
    -- Unknown-partner invitations wait for their original picker owner. SDK
    -- callbacks may still finish preflight while control is elsewhere.
    if not attempt.npc and not attempt.partner and controlledId() ~= attempt.initiator then
        attempt.controlWaitStarted = attempt.controlWaitStarted or now
        if attempt.phase == "picking" then attempt.pickerControlChanged = true end
        return
    end
    if attempt.controlWaitStarted then
        attempt.deadline = attempt.deadline + now - attempt.controlWaitStarted
        attempt.controlWaitStarted = nil
    end
    if attempt.phase == "awaiting_control" then
        local resume = attempt.resume
        attempt.phase, attempt.deadline, attempt.resume = "preflight", now + 45, nil
        resume(attempt)
        return
    end
    if attempt.phase == "awaiting_resume" then
        if not Initiative.isSimulationRunning() then return end
        local resume = attempt.resume
        attempt.phase, attempt.deadline, attempt.resume = "preflight", now + 45, nil
        resume(attempt)
        return
    end
    if attempt.phase == "awaiting_availability" then
        if not Initiative.isSimulationRunning() then return end
        if now >= attempt.deadline then
            fail(attempt, "The Zois did not become available for the autonomous invitation", "busy")
            return
        end
        local initiator, partner = confirmPair(attempt)
        askWhenAvailable(attempt, initiator, partner, attempt.pendingInvitationResult)
        return
    end
    if now >= attempt.deadline then
        if attempt.phase == "picking" then
            request(attempt, "cancel-picker", "cancel_participant_picker", {
                picker_request_id = requestId(attempt, attempt.pickerStep),
            })
        end
        fail(attempt, "Timed out", "timeout")
        return
    end
    if attempt.phase == "arrival_privacy" then
        local privacy = attempt.arrivalPrivacy
        if privacy.pending then
            if os.time() >= privacy.pending.expires then retryPrivacy(attempt, "trace_reply_timeout") end
        elseif os.time() >= privacy.next then
            requestPrivacy(attempt)
        end
        return
    end
    if attempt.searchVenue and attempt.phase == "walking" and os.time() >= (attempt.nextVenueCheck or 0) then
        attempt.nextVenueCheck = os.time() + VENUE_CHECK_INTERVAL
        local initiator, partner = confirmPair(attempt)
        if not roomReady(attempt, initiator, partner) then return end
    end
    if attempt.phase == "conversation" then
        local retry = attempt.conversationRetry
        if retry then
            retryConversation(attempt, retry, now)
            return
        end
        if attempt.coopHandoffUntil then
            local coop = invitationCoop(attempt)
            if coop then
                conversationDispatched(attempt, coop)
            elseif now >= attempt.coopHandoffUntil then
                fail(attempt, "Invitation canceled: Coop (no matching scheduler)")
            end
            return
        end
        local first, second = attempt.initiator, attempt.partner
        local dispatched = attempt.conversationDispatched
        if not dispatched then return end
        local answered = attempt.branch == "accept" and attempt.dialogue[first] == "finished"
            and attempt.dialogue[second] == "finished"
        if not answered then
            if now < dispatched + CONVERSATION_START_GRACE_SECONDS or now == attempt.lastCoopCheck then return end
            attempt.lastCoopCheck = now
        end
        local initiator, partner = confirmPair(attempt)
        local initiatorActions, partnerActions = interaction(initiator), interaction(partner)
        if conversationBusy(initiatorActions) or conversationBusy(partnerActions) then
            attempt.coopClearedAt = nil
        elseif answered then
            log(attempt, "accepted")
            beginWalking(attempt)
        elseif not attempt.coopClearedAt then
            -- Coop state can clear before its final events are delivered.
            attempt.coopClearedAt = now
        elseif now >= attempt.coopClearedAt + CONVERSATION_CLEAR_GRACE_SECONDS then
            fail(attempt, "Native invitation ended before both Zois answered")
        end
        return
    end
    if attempt.phase ~= "walking" then return end
    retryWalk(attempt)
    if attempts[attempt.nonce] ~= attempt or not arrived(attempt) then return end
    log(attempt, "both_arrived")
    attempt.phase, attempt.deadline = "arrival", os.time() + 30
    validation(attempt, "arrival")
end

function M.tick(dt)
    if not client then return end
    -- Age in-flight requests before issuing new ones. The first tick after a
    -- pause can include the time since the last simulation update.
    local hadAttempts = next(attempts) ~= nil
    local who = hadAttempts and controlledId()
    local owner = who and actor(who)
    if owner then client:tick(math.min(dt, 1), owner) end
    if next(invitationEntries) and Initiative.isSimulationRunning() then
        for who, entry in pairs(invitationEntries) do
            local ok, problem = pcall(runEntry, entry)
            if not ok then
                log(nil, "invitation_entry_failed", {initiator = who, reason = tostring(problem)})
                if entry.attempt then
                    guarded(entry.attempt, fail, problem, "queue_failed", History.errorCode(problem))
                else
                    finishEntry(entry)
                    if who == controlledId() then notify(who, "queue_failed") end
                end
            end
        end
    end
    Reaction.tick(dt, actor, witnessBusy, Initiative.isSimulationRunning)
    if Writing then preview("tick", dt, actor, witnessBusy, controlledId) end
    if pollNpc then pollNpc() end
    for _, active in pairs(attempts) do
        if hadAttempts then
            if who ~= active.lastControlled then
                History.record("control_changed", {previous = active.lastControlled, controlled = who}, active)
                active.lastControlled = who
            end
            if (active.carrierMissing == true) ~= (not owner) then
                History.record(owner and "carrier_restored" or "carrier_missing", {controlled = who}, active)
                active.carrierMissing = not owner
            end
        end
        if owner then guarded(active, tickAttempt) end
        if Writing and owner and active.phase == "playing" and attempts[active.nonce] == active then
            preview("speak", active, dt, request)
        end
    end
    -- The final attempt can disappear in an event callback before this tick.
    History.flush()
end

function M.on_end(self, component)
    local who = id(component:GetOwnerEntityId())
    local active = participants[who]
    Reaction.unload(who)
    if active or invitationEntries[who] then History.record("participant_unloaded", {participant = who}, active) end
    if active and not active.encounter then guarded(active, fail, "Participant unloaded") end
    invitationEntries[who] = nil
end

function M.shutdown()
    Reaction.reset()
    for _, active in pairs(attempts) do
        guarded(active, fail, "Gameplay mod unloaded")
    end
    for _, entry in pairs(invitationEntries) do
        finishEntry(entry)
    end
    for name, handle in pairs(subscriptions) do
        if handle and handle ~= 0 then inzoi.event.off(name, handle) end
    end
    resetVenueHistory()
    History.record("simulation_stopped")
    History.flush(true)
    subscriptions, client, pollNpc, rememberDate = {}, nil, nil, nil
    invitationEntries = {}
    attempts, participants = {}, {}
end

return M
