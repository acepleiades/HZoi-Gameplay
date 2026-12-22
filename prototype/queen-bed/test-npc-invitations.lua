local now = 100
local controlled = 1
local timeScale = 1
local callbacks, wire, queued, canceled, completed, terminal = {}, {}, {}, {}, {}, {}
local observers, tickCount
local standing
local privacyQueries, speech = {}, {}
local schedulers, notices = {}, {}
local history = {}
local function historyRow(nonce, event, field)
    for _, row in ipairs(history[nonce] or {}) do
        if row:match(" event=(%S+)") == event and (not field or (row .. " "):find(" " .. field .. " ", 1, true)) then
            return row
        end
    end
end
local menu = "HZoiGameplay_FindVenue"
local markerSequence, markerEffects = 100, {}
local Json = require("SceneZOIAddon.Json")
local function entity(value) return {Value = value or -1} end
local function point(x, y, z) return {X = x, Y = y or 0, Z = z or 0} end
local function roomAt(p) return math.floor(p.X / 1000) end

local actors = {}
for _, number in ipairs({1, 11, 12, 21, 22, 31}) do
    local location = point(300)
    local busy, currentBag, currentReason, currentTarget, autonomy = false, nil, nil, nil, true
    local finishing, activeMarker = false, nil
    local interaction
    local function endMarker(row, kind, reason)
        if activeMarker == row then activeMarker = nil end
        for index, queuedRow in ipairs(interaction.InteractionQueue or {}) do
            if queuedRow == row then table.remove(interaction.InteractionQueue, index); break end
        end
        markerEffects[#markerEffects + 1] = {kind = kind, id = row.InteractionQueueId}
        callbacks["interaction." .. kind]({entity_id = entity(number), target_entity_id = row.PickedEntityId,
            interaction_bag_id = menu, interaction_queue_id = row.InteractionQueueId, reason = reason})
    end
    interaction = {
        GetCurrentInteractionQueueId = function()
            return activeMarker and activeMarker.InteractionQueueId or (currentBag and 42 or -1)
        end,
        GetCurrentInteractionBagId = function() return activeMarker and menu or currentBag or "None" end,
        GetCurrentInteractionTargetEntityId = function() return activeMarker and activeMarker.PickedEntityId or entity(currentTarget) end,
        GetCurrentInteractionPickedEntityId = function() return activeMarker and activeMarker.PickedEntityId or entity(currentTarget) end,
        GetCurrentInteractionPlayReason = function() return activeMarker and activeMarker.PlayReason or currentReason end,
        GetCurrentAction = function(_, actionType)
            assert(actionType == inzoi.EB1ActionType.Delay)
            local row = activeMarker
            if row then
                return {TryFinish = function(_, reason)
                    assert(reason == inzoi.EB2InteractionFailReason.None)
                    endMarker(row, "finished", reason)
                    return true
                end}
            end
        end,
        IsQueueEmpty = function() return not busy end,
        IsPlayingInteraction = function() return activeMarker ~= nil or busy or finishing end,
        IsInteractionEnabled = function() return true end,
        IsCurrentInteractionInfinite = function() return false end,
        IsCurrentInteractionAlmostFinished = function() return finishing end,
        IsCurrentInteractionCoop = function() return false end,
        IsPendingCoop = function() return false end,
        AddInteractionQueueByParam = function(_, target, destination, bag, reason, front)
            if bag == "HZoiGameplay_WaitForPartner" then
                assert(not front and reason == inzoi.EB1InteractionPlayReason.Autonomy)
                markerSequence = markerSequence + 1
                interaction.InteractionQueue = interaction.InteractionQueue or {}
                table.insert(interaction.InteractionQueue, {InteractionBagId = bag, InteractionQueueId = markerSequence,
                    PlayReason = reason, PickedEntityId = entity()})
                return 1
            end
            queued[#queued + 1] = {who = number, target = target.Value, point = destination, bag = bag, reason = reason}
            if activeMarker and bag == "HZoiGameplay_Invite" then
                markerEffects[#markerEffects + 1] = {kind = "invitation", id = activeMarker.InteractionQueueId, front = front}
            end
            return 1
        end,
        TryCancelInteractionByBagId = function(_, bag)
            canceled[#canceled + 1] = {who = number, bag = bag}
        end,
        TryCancelInteraction = function(_, queueId, reason)
            for _, row in ipairs(interaction.InteractionQueue or {}) do
                if row.InteractionQueueId == queueId and row.InteractionBagId == "HZoiGameplay_WaitForPartner" then
                    endMarker(row, "canceled", reason)
                    return
                end
            end
            canceled[#canceled + 1] = {who = number, queue = queueId}
        end,
    }
    actors[number] = {
        queueMarker = function(_, target)
            markerSequence = markerSequence + 1
            local row = {InteractionQueueId = markerSequence, InteractionBagId = menu,
                PickedEntityId = entity(target), PlayReason = inzoi.EB1InteractionPlayReason.User}
            interaction.InteractionQueue = interaction.InteractionQueue or {}
            table.insert(interaction.InteractionQueue, row)
            return row
        end,
        promoteMarker = function(_, row)
            activeMarker = row
            for index, queuedRow in ipairs(interaction.InteractionQueue) do
                if queuedRow == row then table.remove(interaction.InteractionQueue, index); break end
            end
        end,
        cancelMarker = function(_, row) endMarker(row, "canceled", inzoi.EB1InteractionCancelReason.User) end,
        GetEntityId = function() return entity(number) end,
        GetZoiGroupId = function(self) return entity(self.group) end,
        GetGrowthStep = function() return 32 end,
        GetGenderType = function() return number % 2 == 0 and 2 or 1 end,
        GetComponent = function(_, kind) if kind == 1 then return interaction end end,
        IsSpawned = function() return true end,
        IsDeath = function() return false end,
        IsInRabbitHole = function() return false end,
        IsAutonomyEnable = function() return not busy end,
        GetLocation = function() return location end,
        move = function(_, p) location = p end,
        busy = function(_, state) busy = state end,
        finishSoon = function(_, state) finishing = state end,
        setRunning = function(_, bag, reason, target) currentBag, currentReason, currentTarget = bag, reason, target end,
        autonomyAllowed = function(_, value)
            if value ~= nil then autonomy = value end
            return autonomy
        end,
    }
end

local privateBedrooms = {[1] = true, [2] = true}
local privateStudy = {[3] = true}
local site = {
    GetSiteType = function() return 1 end,
    GetSiteId = function() return "test-residence" end,
    IsPublicSite = function() return false end,
    IsFakeSite = function() return false end,
    IsIn = function(_, p) return p.X > 0 and p.X < 4000 end,
    GetRoomPurposeIdByLocation = function(_, p)
        if privateBedrooms[roomAt(p)] then return "HZoiGameplay_PrivateBedroom" end
        if privateStudy[roomAt(p)] then return "HZoiGameplay_PrivateStudy" end
        return "None"
    end,
    GetOwnerHouseholdId = function() return entity(500) end,
    IsCharacterAllowedInRoom = function(_, person) return person.Value ~= 1 end,
    IsSameRoom = function(_, first, second) return roomAt(first) == roomAt(second) and first.Z == second.Z end,
    IsExistInternalPath = function(_, _, _, params)
        assert(params.bIgnorePermission == false and actors[params.EntityId.Value] and params.EntityId.Value ~= 1)
        return true
    end,
}
local function furniture(x)
    return {GetLocation = function() return point(x) end, GetRotation = function() return {Yaw = 0} end,
        GetComponent = function() end}
end
local objects = {[411] = furniture(1425), [421] = furniture(2425)}
local manager = {
    GetAllEntities = function(_, kind) return kind == 4 and schedulers or actors end,
    FindCharacter = function(_, who) return actors[who.Value] end,
    FindGameObject = function(_, object) return objects[object.Value] end,
}
local sites = {
    FindClosestSite = function() return site end,
    IsIndoor = function(_, p) return site:IsIn(p) and roomAt(p) > 0 end,
}
local nativeClock = {
    GetTimeScaleValue = function(_, excludePause)
        assert(excludePause == false)
        return timeScale
    end,
}

inzoi = {
    FB1ZoiGroupId = entity, FB1EntityId = entity, FB1NavigationQueryParams = function() return {} end,
    getB2Manager = function(name)
        if name == "FB2TimeManager" then return nativeClock end
        return name == "FB2EntityManager" and manager or sites
    end,
    getB2Subsystem = function()
        return {IsOnWalkableGrid = function(_, p) return site:IsIn(p) and p.Y >= -800 and p.Y <= 800 end}
    end,
    EB1GrowthStep = {Youth = 32, Adult = 64, Old = 128, Elderly = 256}, EB1GenderType = {Male = 1, Female = 2},
    EB1SiteType = {Residence = 1}, EB2EntityType = {Character = 3, CoopScheduler = 4},
    EB2ComponentType = {Interaction = 1},
    EB1ActionType = {Delay = 33}, EB2InteractionFailReason = {None = 0},
    EB1InteractionPlayReason = {User = 3, Autonomy = 8}, EB1InteractionCancelReason = {User = 1},
    EB1AddInteractionQueueResult = {Success = 1, EnqueueConditionCheckFail = 17},
    FB2ControllerSystem = {GetPossessEntityId = function() return entity(controlled) end,
        IsBuildMode = function() return false end},
    event = {
        on = function(name, callback) callbacks[name] = callback; return 1 end,
        off = function(name) callbacks[name] = nil end,
    },
    message = {send_to_client = function(owner, kind, payload)
        if kind == "HZoiGameplay.History" then
            assert(owner.Value == controlled)
            for row in payload:gmatch("[^\n]+") do
                local nonce = row:match(" attempt=(%S+)")
                if nonce then
                    history[nonce] = history[nonce] or {}
                    table.insert(history[nonce], row)
                end
            end
            return
        end
        if kind == "HZoiGameplay.Notice" then
            notices[#notices + 1] = {owner = owner.Value, code = payload}
            return
        end
        assert(owner.Value == controlled and kind == "HZoiGameplay.WitnessTrace",
            "NPC failures should stay in the diagnostics")
        local query = Json.decode(payload)
        if query.kind == "arrival" then privacyQueries[#privacyQueries + 1] = query end
    end},
}
UE = {FVector = point}
local emit = print
local entryDenials = {}
print = function(line)
    local data = tostring(line):match("^%[HZoiGameplay%] invitation_entry_denied (.+)$")
    if data then entryDenials[#entryDenials + 1] = Json.decode(data) end
end
os.time = function() return now end
tickCount = 0
package.loaded["SceneZOIAddon.Client"] = {
    new = function(_, handlers)
        observers = handlers
        return {
            client_id = "client.npc-test",
            tick = function(_, delta, owner)
                assert(owner:GetEntityId().Value == controlled)
                tickCount = tickCount + 1
                for _, request in pairs(wire) do request.age = request.age + delta end
            end,
            request = function(_, owner, key, op, args)
                assert(owner:GetEntityId().Value == controlled)
                assert(not wire[key])
                wire[key] = {op = op, args = args or {}, age = 0}
            end,
        }
    end,
}
package.loaded["EncounterConsequences"] = {
    onCompletion = function(encounter, who, task)
        assert(task == "excitement")
        completed[#completed + 1] = {session = encounter.session_id, who = who}
    end,
    onResult = function(encounter)
        terminal[#terminal + 1] = encounter.session_id
    end,
}

local Initiative = require("NpcInitiative")
local datePlaybacks = {}
local rewind
Initiative.new = function(_, _, _, onRewind)
    rewind = onRewind
    return nil, function(first, second, key)
        datePlaybacks[#datePlaybacks + 1] = {first, second, key}
    end
end
Initiative.canAct = function(person) return person:autonomyAllowed() end
package.loaded.InvitationEligibility = {
    canInvite = function() return true end,
    canSelect = function() return true end,
}
package.loaded.NpcStandingAnchors = {find = function() return standing or {} end}
package.loaded.WitnessNative = {
    isGhost = function() return false end,
    relationshipScore = function(observer)
        assert(observer == actors[31], "Read the observer's side")
        return 0
    end,
    say = function(...) speech[#speech + 1] = {...} end,
    tickSpeech = function() end,
}
local invite = require("Components.VenueInvite")
local main = require("Main")
main.on_begin()
local function expect(nonce, step, op)
    assert(nonce)
    local key = "encounter." .. nonce .. "." .. step
    local wanted = assert(wire[key], key)
    assert(wanted.op == op, wanted.op)
    return key, wanted.args
end
local function reply(nonce, step, op, data)
    local key, args = expect(nonce, step, op)
    wire[key] = nil
    observers.response({request_id = key, result = data, ok = true})
    return args
end
local function confirmPrivacy(nonce, visible)
    local wire = assert(table.remove(privacyQueries, 1))
    assert(wire.token:find(nonce, 1, true) and wire.points[wire.participants[1]])
    invite.on_lua_message({}, {GetOwnerEntityId = function() return entity(controlled) end},
        "HZoiGameplay.WitnessResult", Json.encode({
            kind = "arrival", token = wire.token, revision = wire.revision,
            observations = Json.array(visible or {}),
        }))
end
local function tick(delta)
    local before = tickCount
    main.on_tick(delta or 0.05)
    assert(tickCount <= before + 1, "Tick the shared SDK at most once per frame")
end
local function event(name, who, target, bag, reason)
    callbacks["interaction." .. name]({entity_id = entity(who), target_entity_id = entity(target),
        interaction_bag_id = bag, reason = reason})
end
local function startRomance(first, second, leaveQueued)
    local person = actors[first]
    local row = person:queueMarker(second)
    if not leaveQueued then
        event("started", first, -1, menu)
        person:promoteMarker(row)
        tick()
    end
    return row
end

local sofaprofile = {kind = "sofa.pair", sitting_spots = {
    {id = "left", offset_cm = {x = -40, y = 0, z = 0}, yaw_degrees = 0},
    {id = "right", offset_cm = {x = 40, y = 0, z = 0}, yaw_degrees = 0},
}}
local rows = {
    {furniture_id = "411", profile = {kind = "bed.queen"}, available = true},
    {furniture_id = "421", profile = sofaprofile, available = true, furniture_pair_id = "center",
        sitting_spots = {"left", "right"}},
}
local knownFeatures = setmetatable({}, {__index = function() return 1 end})
local definitions = {actions = {handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"}}}
local function preflight(nonce, first, second, furniture)
    reply(nonce, "features", "get_version", {features = knownFeatures})
    if wire["encounter." .. nonce .. ".sessions"] then
        reply(nonce, "sessions", "list_sessions", {sessions = {}})
    end
    local search = reply(nonce, "venues", "find_furniture", {furniture = furniture or rows})
    assert(search.include_unavailable and search.origin_id == tostring(first))
    assert(search.participants[1] == tostring(first) and search.participants[2] == tostring(second))
    reply(nonce, "definitions", "get_definitions", definitions)
end
local function nativeConversation(first, second, refused)
    event("started", first, second, "HZoiGameplay_Invite")
    event("finished", first, second, "HZoiGameplay_Invite")
    local branch = "HZoiGameplay_InviteDialogue" .. (refused and "_Fail" or "")
    event("started", first, second, branch)
    event("started", second, first, branch .. "_Feedback")
    event("finished", first, second, branch)
    event("finished", second, first, branch .. "_Feedback")
end
local function walkFor(who, bag)
    for i = #queued, 1, -1 do
        local walk = queued[i]
        if walk.who == who and walk.bag == (bag or "HZoiGameplay_Walk") then return walk end
    end
end
local function arrived(who, bag, playReason)
    local walk = assert(walkFor(who, bag))
    assert(walk.reason == (playReason or inzoi.EB1InteractionPlayReason.Autonomy))
    actors[who]:move(walk.point)
    event("finished", who, -1, walk.bag)
end
local function valid(first, second, pair)
    return {valid = true, scene_id = "hzoi.scene", anchor_participant_id = tostring(first),
        bindings = {male = tostring(first), female = tostring(second)},
        furniture_pair_id = pair}
end
local function snapshot(nonce, session, first, second, phase, name, facts)
    return {
        request_id = "encounter." .. nonce .. ".start", id = session, session_id = session,
        addon_id = "hzoi.gameplay", addon_client_id = "client.npc-test", phase = phase, name = name,
        participants = {{id = tostring(first)}, {id = tostring(second)}}, result_facts = facts,
    }
end

actors[1]:autonomyAllowed(false)
assert(not invite.beginNpc(1, 11), "A controlled initiator must have effective autonomy")
actors[1]:autonomyAllowed(true)
actors[11]:busy(true)
assert(not invite.beginNpc(11, 12))
actors[11]:busy(false)
local starts, deniedStarts = 0, 0
controlled = 11
actors[12]:autonomyAllowed(false)
local success, a = invite.beginNpc(11, 12, function() starts = starts + 1 end)
assert(success, "A controlled initiator can invite an available partner with autonomy off")
local success, b = invite.beginNpc(21, 22, function() deniedStarts = deniedStarts + 1 end)
assert(success and a ~= b)
assert(not invite.beginNpc(11, 22) and not invite.beginNpc(31, 12), "No overlapping roster")
preflight(b, 21, 22)
preflight(a, 11, 12)
assert(starts == 0, "Preparation does not start the invitation cooldown")
local denied = reply(b, "venue-1", "validate_start", {valid = false, code = "no_matching_scenes"})
assert(denied.background and denied.furniture_id == "411")
local selected = reply(b, "venue-2", "validate_start", valid(21, 22, "center"))
assert(selected.background and selected.furniture_id == "421" and selected.furniture_pair_id == "center")
actors[12]:setRunning("ordinary_task", inzoi.EB1InteractionPlayReason.Autonomy)
actors[12]:finishSoon(true)
reply(a, "venue-1", "validate_start", valid(11, 12))
assert(starts == 0 and #queued == 1, "Let the partner finish the ordinary task before asking")
actors[12]:finishSoon(false)
actors[12]:setRunning()
tick()
assert(starts == 0 and deniedStarts == 0, "Successful native invitation enqueue does not start the cooldown")
assert(queued[1].who == 21 and queued[2].who == 11 and queued[1].reason == inzoi.EB1InteractionPlayReason.Autonomy)
controlled = 11
nativeConversation(11, 12)
nativeConversation(21, 22)
tick()
actors[12]:autonomyAllowed(true)
arrived(11)
arrived(12)
arrived(21)
controlled = 1
tick()
reply(a, "arrival", "validate_start", valid(11, 12))
confirmPrivacy(a)
local args = reply(a, "start", "start_autonomous_scene", {accepted = true})
assert(args.background and args.furniture_id == "411" and args.initiator == "11")
local provenance = args.context["hzoi.gameplay"]
assert(provenance.version == 1 and provenance.invitation_origin == "npc" and provenance.initiator_id == "11")
local stageIntent = provenance.stage_intent
assert(stageIntent.participant_ids[1] == "11" and stageIntent.participant_ids[2] == "12"
    and stageIntent.contact_action == nil, "An opening-only NPC plan must not declare a preferred contact action")
assert(starts == 0, "Acceptance, arrival and the SDK's accepted start request do not start the cooldown")
observers.event(snapshot(a, "session-a", 11, 12, "preparing", "session_preparing"))
assert(starts == 0, "Preparing playback does not start the cooldown")
observers.event(snapshot(a, "session-a", 11, 12, "playing", "session_started"))
assert(starts == 1, "Observed playback starts the autonomous sender's cooldown")
observers.event(snapshot(a, "session-a", 11, 12, "playing", "session_started"))
assert(starts == 1, "A duplicate event cannot spend another cooldown")

actors[31]:move(point(2450))
now = now + 1
tick()
assert(#canceled == 0, "Room occupancy alone cannot cancel a still-pending walk")
arrived(22)
controlled = 22
tick()
reply(b, "arrival", "validate_start", valid(21, 22, "center"))
confirmPrivacy(b, {{id = "31"}})
assert(not wire["encounter." .. b .. ".start"] and #speech == 0 and #canceled == 0 and deniedStarts == 0,
    "A visible unqualified observer ends the invitation quietly while the invited partner is controlled")
controlled = 1

actors[31]:move(point(300))
actors[21]:move(point(300))
actors[22]:move(point(300))
local recoveredStarts = 0
local success, retry = invite.beginNpc(21, 22, function() recoveredStarts = recoveredStarts + 1 end)
assert(success, "A confirmed privacy denial releases the participants and room")
standing = {point(3320)}
do
    local random = math.random
    math.random = function(total) assert(total == 11); return 1 end
    preflight(retry, 21, 22, rows)
    math.random = random
end
standing = nil
-- The active encounter claims the first room. Try standing after the sofa fails preflight.
local sofa = reply(retry, "venue-1", "validate_start", {valid = false, code = "no_matching_scenes"})
assert(sofa.furniture_id == "421")
local ground = reply(retry, "venue-2", "validate_start", valid(21, 22))
assert(not ground.furniture_id and ground.background)
nativeConversation(21, 22)
tick()
assert(historyRow(a, "attempt_started", "initiator=11") and historyRow(a, "session_started", "session=session-a"))
assert(historyRow(b, "attempt_started", "partner=22") and historyRow(b, "arrival_privacy_denied", "witness=31"))
assert(historyRow(b, "notice_suppressed", "controlled=22") and not historyRow(b, "api_request", "step=start"),
    "The denied pair never requested playback, even though the other session was already playing")
assert(not historyRow(a, "failed") and not historyRow(b, "session_started") and not historyRow(retry, "failed"),
    "A denied attempt must not be attributed to a concurrent session or the same pair's next invitation")
assert(walkFor(21).point.X == 3320 and walkFor(22).point.X ~= 0, "Keep the ground role on the anchor")
arrived(21)
arrived(22)
tick()
reply(retry, "arrival", "validate_start", valid(21, 22))
confirmPrivacy(retry)
local resumed = reply(retry, "start", "start_autonomous_scene", {accepted = true})
assert(resumed.context["hzoi.gameplay"].invitation_origin == "npc"
    and resumed.context["hzoi.gameplay"].initiator_id == "21", "Changing venues preserves the original invitation")
local resumedPair = resumed.context["hzoi.gameplay"].stage_intent.participant_ids
assert(#resumedPair == 2 and resumedPair[1] == "21" and resumedPair[2] == "22",
    "A venue retry cannot borrow another session's invited pair")
observers.event(snapshot(retry, "session-b", 21, 22, "preparing", "session_preparing"))
assert(recoveredStarts == 0)
now = now + 8
tick()
reply(retry, "observe-1", "get_session", {session = snapshot(retry, "session-b", 21, 22, "playing")})
assert(recoveredStarts == 1, "A recovered playing snapshot can establish a missed playback start")
observers.event(snapshot(retry, "session-b", 21, 22, "playing", "session_started"))
assert(recoveredStarts == 1, "The delayed original event cannot spend another cooldown")

local task = snapshot(retry, "session-b", 21, 22, "playing", "task_completed")
task.task, task.participant_id = {id = "excitement", completion_index = 1}, "21"
observers.event(task)
local finishA = snapshot(a, "session-a", 11, 12, "ended", "session_ended",
    {cleanup_complete = true, stop_reason = "ok", stop_origin = {source = "framework"}, playing_seconds = 3})
finishA.task_state = {
    {participant_id = "11", task_id = "excitement", completions = 0},
    {participant_id = "12", task_id = "excitement", completions = 0},
}
observers.event(finishA)
assert(#terminal == 1 and terminal[1] == "session-a")
observers.event(task)
assert(#completed == 1 and completed[1].session == "session-b" and completed[1].who == "21")
assert(not invite.beginNpc(11, 21), "Ending the first session does not release the second roster")
invite.shutdown()

local WALK, RETRY = "HZoiGameplay_Walk", "HZoiGameplay_WalkRetry"
local function prepareApproach()
    for _, person in pairs(actors) do
        person:move(point(300))
        person:setRunning()
    end
    now = now + 1
    queued = {}
    local accepted, nonce = invite.beginNpc(11, 12)
    assert(accepted, nonce)
    preflight(nonce, 11, 12, rows)
    reply(nonce, "venue-1", "validate_start", valid(11, 12))
    nativeConversation(11, 12)
    tick()
    assert(#queued == 3)
    return nonce, assert(walkFor(11)).point
end

local function pushAside(spot, height)
    actors[11]:move(point(spot.X + 111, spot.Y, spot.Z + (height or 90)))
end

local function runPartnerRetry()
    actors[12]:setRunning()
    tick()
    assert(#queued == 4 and queued[4].who == 12 and queued[4].bag == RETRY)
    arrived(12, RETRY)
end

invite.on_begin()
do
    local before = #notices
    local interrupted = prepareApproach()
    event("canceled", 12, -1, WALK, "SocialEventAction")
    tick()
    assert(#notices == before and not wire["encounter." .. interrupted .. ".arrival"],
        "Autonomous interruptions stay silent")
    assert(historyRow(interrupted, "social_event_interrupted", "participant=12"))
    assert(historyRow(interrupted, "notice_suppressed", "reason=npc"))
end
local nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
actors[12]:setRunning("ClickMove_Self", "MoveOver")
arrived(11)
tick()
assert(actors[11]:GetComponent(1).InteractionQueue[1].InteractionBagId == "HZoiGameplay_WaitForPartner")
pushAside(destination)
tick()
assert(#queued == 3, "Do not fail the first arrival while the partner's native overlap is still active")
runPartnerRetry()
actors[11]:setRunning("ClickMove_Self", "MoveOver")
tick()
assert(#queued == 4, "Wait for the first actor's native recovery before returning")
actors[11]:setRunning()
tick()
assert(#queued == 5 and queued[5].who == 11 and queued[5].bag == RETRY)
assert(queued[5].point == destination, "Return to the original verified destination")
arrived(11, RETRY)
tick()
reply(nonce, "arrival", "validate_start", {valid = false, code = "furniture_unavailable"})

nonce, destination = prepareApproach()
arrived(11)
tick()
pushAside(destination)
arrived(12)
tick()
assert(#queued == 3 and not wire["encounter." .. nonce .. ".arrival"], "No reapproach without a native overlap")

nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11)
tick()
pushAside(destination)
arrived(12, RETRY)
event("started", 11, -1, "ClickMove_Self", "User")
tick()
assert(#queued == 4 and not wire["encounter." .. nonce .. ".arrival"], "A player action takes priority")

nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11)
tick()
pushAside(destination)
arrived(12, RETRY)
actors[11]:setRunning("Eat", "Autonomy")
tick()
assert(#queued == 4 and not wire["encounter." .. nonce .. ".arrival"], "Preserve unrelated native activity")

nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11)
tick()
pushAside(destination, 300)
arrived(12, RETRY)
tick()
assert(#queued == 4 and not wire["encounter." .. nonce .. ".arrival"], "A different floor is never a displaced arrival")

nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11)
tick()
pushAside(destination)
arrived(12, RETRY)
actors[31]:move(destination)
tick()
assert(#queued == 5 and not wire["encounter." .. nonce .. ".arrival"], "A new occupant does not block a return walk")
arrived(11, RETRY)
tick()
reply(nonce, "arrival", "validate_start", valid(11, 12))
confirmPrivacy(nonce)
reply(nonce, "start", "start_autonomous_scene", {accepted = true})
observers.event({name = "session_start_failed", request_id = "encounter." .. nonce .. ".start",
    addon_id = "hzoi.gameplay", code = "start_failed"})

nonce, destination = prepareApproach()
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11)
tick()
pushAside(destination)
arrived(12, RETRY)
tick()
assert(#queued == 5)
event("finished", 11, -1, RETRY)
tick()
assert(#queued == 5 and not wire["encounter." .. nonce .. ".arrival"], "Allow only one return")
invite.shutdown()

invite.on_begin()
for _, person in pairs(actors) do person:move(point(300)); person:setRunning() end
local ready, pauseConversation = invite.beginNpc(11, 12)
assert(ready, pauseConversation)
preflight(pauseConversation, 11, 12)
reply(pauseConversation, "venue-1", "validate_start", valid(11, 12))
local branch = "HZoiGameplay_InviteDialogue"
event("started", 11, 12, "HZoiGameplay_Invite")
event("finished", 11, 12, "HZoiGameplay_Invite")
event("started", 11, 12, branch)
actors[11]:setRunning(branch, "Autonomy", 12)
local actions = actors[12]:GetComponent(1)
actions.InteractionQueue = {
    {InteractionQueueId = 51, InteractionBagId = branch .. "_Feedback", PickedEntityId = entity(11)},
    {InteractionQueueId = 52, InteractionBagId = branch .. "_Feedback", PickedEntityId = entity(31)},
}
local canceledBefore, queuedBefore = #canceled, #queued
actors[11]:autonomyAllowed(false)
tick()
assert(#canceled == canceledBefore + 3 and canceled[canceledBefore + 1].bag == "HZoiGameplay_Invite")
assert(canceled[canceledBefore + 2].who == 11 and canceled[canceledBefore + 2].queue == 42)
assert(canceled[canceledBefore + 3].who == 12 and canceled[canceledBefore + 3].queue == 51,
    "Cancel only the matching conversation roles when the initiator's autonomy changes")
actors[11]:autonomyAllowed(true)
nativeConversation(11, 12)
assert(#queued == queuedBefore, "Late canceled conversation events must not start the approach")
actions.InteractionQueue = nil

nonce = prepareApproach()
arrived(11)
arrived(12)
tick()
reply(nonce, "arrival", "validate_start", valid(11, 12))
confirmPrivacy(nonce)
reply(nonce, "start", "start_autonomous_scene", {accepted = true})
now = now + 1
actors[11]:autonomyAllowed(false)
tick()
assert(not wire["encounter." .. nonce .. ".cancel-start"],
    "SceneZOI can temporarily disable autonomy between the start reply and playback")
now = now + 60
tick()
local cancelArgs = reply(nonce, "cancel-start", "cancel_start", {accepted = true})
assert(cancelArgs.start_request_id == "encounter." .. nonce .. ".start")
reply(nonce, "observe-1", "get_request_status", {phase = "failed", code = "start_failed"})
actors[11]:autonomyAllowed(true)

nonce = prepareApproach()
arrived(11)
arrived(12)
tick()
reply(nonce, "arrival", "validate_start", valid(11, 12))
confirmPrivacy(nonce)
reply(nonce, "start", "start_autonomous_scene", {accepted = true})
observers.event(snapshot(nonce, "keep-playing", 11, 12, "playing", "session_started"))
now = now + 1
actors[11]:autonomyAllowed(false)
tick()
assert(not wire["encounter." .. nonce .. ".cancel-start"], "An already-playing session can finish")
actors[11]:autonomyAllowed(true)
invite.shutdown()

-- The same two Zois can be invited manually even when the NPC scan must skip them.
do
    invite.on_begin()
    controlled, wire, queued, notices = 11, {}, {}, {}
    inzoi.EB1SiteEventState = {Playing = 3, Closing = 4}
    local duty = {CurrentState = 3, EventDtId = "CompanyEvent_JobInterview"}
    local occupied = 12
    sites.GetCurrentSiteEvent = function(_, member)
        if member.Value == occupied then return duty end
    end
    assert(not invite.beginNpc(11, 12) and #notices == 0 and not next(wire),
        "An autonomous start must recheck the partner after the scan before any venue work")

    occupied = 31
    local accepted, key = invite.beginNpc(11, 12)
    assert(accepted)
    preflight(key, 11, 12)
    reply(key, "venue-1", "validate_start", valid(11, 12))
    assert(#queued == 1 and queued[1].bag == "HZoiGameplay_Invite",
        "A bystander's obligations should not prevent the same pair from trying again")
    occupied = 11
    nativeConversation(11, 12)
    tick()
    assert(#queued == 1 and not next(wire) and #notices == 0,
        "A new duty during an autonomous conversation must silently prevent both venue walks")
    assert(historyRow(key, "accepted") and historyRow(key, "social_event_denied", "participant=11")
        and not historyRow(key, "refused"), "An accepted invitation interrupted by a new duty is not a refusal")

    -- Direct invites need the same host guarantee as the custom picker.
    startRomance(11, 12)
    local outdated = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
    reply(outdated, "features", "get_version", {
        features = setmetatable({preserve_groups_by_default = 0}, {__index = knownFeatures})})
    assert(not next(wire) and #notices == 1 and notices[1].code == "update_scenezoi",
        "Do not start a manual encounter on a host that may eject group members")
    notices = {}

    local function manualInvite()
        queued, notices = {}, {}
        local marker = startRomance(11, 12)
        local id = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
        preflight(id, 11, 12)
        local args = reply(id, "venue-1", "validate_start", valid(11, 12))
        assert(args.expected_group_id == nil and #queued == 1 and queued[1].target == 12
            and queued[1].reason == inzoi.EB1InteractionPlayReason.User)
        assert(markerEffects[#markerEffects].kind == "finished"
            and markerEffects[#markerEffects].id == marker.InteractionQueueId,
            "A manual invitation must retire its Romance marker when the conversation is queued")
        return id
    end
    local function manualPlayback(id, session)
        nativeConversation(11, 12)
        tick()
        assert(walkFor(11) and walkFor(12) and #notices == 0)
        arrived(11, WALK, inzoi.EB1InteractionPlayReason.User)
        arrived(12, WALK, inzoi.EB1InteractionPlayReason.User)
        tick()
        assert(reply(id, "arrival", "validate_start", valid(11, 12)).expected_group_id == nil)
        confirmPrivacy(id)
        local args = reply(id, "start", "start_autonomous_scene", {accepted=true})
        assert(args.expected_group_id == nil and args.context["hzoi.gameplay"].invitation_origin == "player",
            "A manual invitation stays manual even after changing control")
        observers.event(snapshot(id, session, 11, 12, "playing", "session_started"))
        tick()
        assert(historyRow(id, "session_started") and not historyRow(id, "social_event_denied"))
        invite.shutdown()
    end

    occupied = 12
    local direct = manualInvite()
    occupied = 11
    controlled = 1
    manualPlayback(direct, "during-interview")
    assert(#datePlaybacks == 0, "An unrelated event cannot spend a shared date opportunity")
    controlled, notices = 11, {}
    invite.on_begin()
    local date = {CurrentState = 3, EventDtId = "Date", SiteEventId = {CityId="Dowon", Value=5}}
    sites.GetCurrentSiteEvent = function(_, member)
        if member.Value == 11 then return date end
    end
    inzoi.EB1ScriptReason, inzoi.EB1ConditionType = {}, {}
    inzoi.EB1BaseObject, inzoi.EB1CompareType = {}, {}
    inzoi.FB2ScriptContext, inzoi.FB1Condition = function() return {} end, function() return {} end
    inzoi.B2Script_SiteEvent = {Condition_IsPlayingSocialEventScenario=function() return false end}
    actors[11]:move(point(300))
    actors[12]:move(point(300))
    actors[11].group, actors[12].group = 57, 71
    assert(not invite.beginNpc(11, 12) and not next(wire), "An automatic date invitation respects separate groups")
    actors[12].group = 57
    queued = {}
    local ok, auto = invite.beginNpc(11, 12)
    assert(ok)
    preflight(auto, 11, 12)
    assert(reply(auto, "venue-1", "validate_start", valid(11, 12)).expected_group_id == "57")
    nativeConversation(11, 12)
    actors[12].group = 71
    tick()
    assert(#queued == 1 and not next(wire) and #notices == 0 and historyRow(auto, "social_event_denied"),
        "An autonomous invitation rechecks the date group before walking")

    local outside = manualInvite()
    actors[12].group = 72
    manualPlayback(outside, "outside-date")
    assert(actors[11].group == 57 and actors[12].group == 72 and #datePlaybacks == 0
        and not historyRow(outside, "date_playback"), "An outside invitation keeps both groups and the date opportunity")

    -- Even if a date has scripted actions, the player's choice still counts toward automatic pacing.
    invite.on_begin()
    sites.GetCurrentSiteEvent = function() return date end
    inzoi.B2Script_SiteEvent.Condition_IsPlayingSocialEventScenario = function() return true end
    actors[11].group, actors[12].group = nil, nil
    actors[11]:move(point(300))
    actors[12]:move(point(300))
    local together = manualInvite()
    manualPlayback(together, "shared-date")
    assert(#datePlaybacks == 1 and datePlaybacks[1][3] == "Dowon:Date:5" and historyRow(together, "date_playback"))
    sites.GetCurrentSiteEvent = nil
end

local registryFeatures = setmetatable({session_registry = 1}, {__index = knownFeatures})
for _, case in ipairs({
    {held = "11", notice = "session_already_running"},
    {held = "12", notice = "participant_busy"},
    {held = "21"},
}) do
    invite.on_begin()
    controlled, wire, notices = 11, {}, {}
    local queuedBefore = #queued
    startRomance(11, 12)
    local nonce = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
    reply(nonce, "features", "get_version", {features = registryFeatures})
    assert(not wire["encounter." .. nonce .. ".venues"], "Check session membership before venue discovery")
    reply(nonce, "sessions", "list_sessions", {sessions = {{participants = {{id = "31"}, {id = case.held}}}}})
    assert(#queued == queuedBefore, "A registry reply must not queue a native invitation")
    if case.notice then
        assert(not next(wire), "A conflicting SceneZOI roster must stop the Romance action before venue discovery")
        assert(#notices == 1 and notices[1].owner == 11 and notices[1].code == case.notice)
    else
        expect(nonce, "venues", "find_furniture")
        assert(#notices == 0, "Unrelated SceneZOI sessions must leave the Romance action available")
    end
    invite.shutdown()
end

invite.on_begin()
controlled, wire, notices, timeScale = 11, {}, {}, 0
local queuedBeforePause = #queued
local pausedMarker = startRomance(11, 12)
for _, elapsed in ipairs({46, 300}) do
    now = now + elapsed
    tick()
    assert(not next(wire) and #queued == queuedBeforePause and #notices == 0,
        "A paused Romance action must wait without any SDK request, native invitation or timeout")
end
timeScale = 1
tick(300)
local featureKey, feature = next(wire)
local pausedRomance = assert(assert(featureKey):match("^encounter%.(romance%-[^.]+)%.features$"))
assert(feature.age == 0, "The first update after resuming must not age a just-issued request")
timeScale = 0
now = now + 30
timeScale = 1
tick(30)
assert(feature.age > 0 and feature.age <= 1 and #notices == 0,
    "An in-flight SDK request must not receive the full time spent paused")
reply(pausedRomance, "features", "get_version", {features = registryFeatures})
reply(pausedRomance, "sessions", "list_sessions", {sessions = {}})
local _, resumedSearch = expect(pausedRomance, "venues", "find_furniture")
assert(resumedSearch.origin_id == "11" and resumedSearch.participants[1] == "11"
    and resumedSearch.participants[2] == "12" and #notices == 0,
    "Resume the original Romance selection with a fresh preflight deadline")
reply(pausedRomance, "venues", "find_furniture", {furniture = rows})
reply(pausedRomance, "definitions", "get_definitions", definitions)
reply(pausedRomance, "venue-1", "validate_start", valid(11, 12))
assert(#queued == queuedBeforePause + 1 and queued[#queued].target == 12,
    "Resume one native invitation to the originally selected partner")
local order = #markerEffects
assert(markerEffects[order - 1].kind == "invitation" and markerEffects[order - 1].front == true
    and markerEffects[order - 1].id == pausedMarker.InteractionQueueId
    and markerEffects[order].kind == "finished" and markerEffects[order].id == pausedMarker.InteractionQueueId,
    "Queue the actual invitation first and finish exactly the selected native marker afterward")
tick()
assert(#markerEffects == order, "A resumed selection must finish the marker exactly once")
nativeConversation(11, 12, true)
invite.shutdown()

invite.on_begin()
for _, pair in ipairs({{11, 12}, {12, 11}}) do
    local first, second = table.unpack(pair)
    controlled, wire = first, {}
    actors[first]:autonomyAllowed(false)
    actors[second]:autonomyAllowed(false)
    local queuedBefore = #queued
    local selector = actors[first]
    local marker = startRomance(first, second, true)
    event("started", first, -1, menu)
    tick()
    assert(next(wire) == nil, "A start event without native queue promotion must not start a search")
    local otherMarker = startRomance(first, 31, true)
    selector:promoteMarker(otherMarker)
    tick()
    assert(next(wire) == nil, "The same action bag with a different native queue ID must stay untouched")
    selector:cancelMarker(marker)
    selector:cancelMarker(otherMarker)
    event("finished", first, second, menu)
    tick()
    assert(next(wire) == nil, "A canceled Romance interaction must not start a search")

    marker = startRomance(first, second)
    local canceledNonce = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
    selector:cancelMarker(marker)
    reply(canceledNonce, "features", "get_version", {features = registryFeatures})
    tick()
    assert(next(wire) == nil and #queued == queuedBefore,
        "Canceling the active native marker must discard even a late SDK response")

    marker = startRomance(first, second, true)
    event("started", first, -1, menu)
    controlled = 1
    selector:promoteMarker(marker)
    tick()
    local key = assert(next(wire), "Use the clicked partner across possession changes")
    local nonce = assert(key:match("^encounter%.(romance%-[^.]+)%.features$"))
    preflight(nonce, first, second)
    local args = reply(nonce, "venue-1", "validate_start", valid(first, second))
    assert(not args.background and args.furniture_id == "411", "Use the shared venue ranking for player starts")
    local invitation = assert(queued[#queued])
    assert(invitation.reason == inzoi.EB1InteractionPlayReason.User
        and invitation.who == first and invitation.target == second)
    nativeConversation(first, second, true)
    assert(#queued == queuedBefore + 1, "Refusal does not walk to the venue or start a session")
end

controlled, wire, queued = 11, {}, {}
for _, person in pairs(actors) do
    person:move(point(300))
    person:setRunning()
end
startRomance(11, 12)
local romance = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
preflight(romance, 11, 12)
reply(romance, "venue-1", "validate_start", valid(11, 12))
nativeConversation(11, 12)
tick()
assert(#queued == 3)
event("canceled", 12, -1, WALK, "CharacterOverlap")
arrived(11, WALK, inzoi.EB1InteractionPlayReason.User)
tick()
pushAside(walkFor(11).point)
arrived(12, RETRY, inzoi.EB1InteractionPlayReason.User)
event("started", 11, -1, "ClickMove_Self", "User")
tick()
assert(#queued == 4 and not wire["encounter." .. romance .. ".arrival"],
    "A player action after a Romance invitation supersedes an automatic return walk")
invite.shutdown()
assert(historyRow(romance, "walk_recovery_blocked", "reason=player_action"))
assert(historyRow(romance, "failed", "phase=walking") and not historyRow(romance, "both_arrived"))
local displaced = assert(historyRow(romance, "participant_state", "participant=11"))
assert(tonumber(displaced:match(" horizontal_cm=(%S+)")) == 111 and displaced:find(" max_horizontal_cm=80", 1, true),
    "A failed bed approach records how far the participant was from the target and the permitted distance")

-- Recreate a player invitation that reaches the bed but never opens scene mode.
-- The initiator is no longer selected when privacy fails, so no toast appears.
do
    invite.on_begin()
    controlled, wire, queued, notices = 11, {}, {}, {}
    actors[11]:move(point(300))
    actors[12]:move(point(300))
    startRomance(11, 12)
    local key = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
    preflight(key, 11, 12)
    local selected = reply(key, "venue-1", "validate_start", valid(11, 12))
    assert(selected.furniture_id == "411")
    nativeConversation(11, 12)
    tick()
    arrived(11, WALK, inzoi.EB1InteractionPlayReason.User)
    arrived(12, WALK, inzoi.EB1InteractionPlayReason.User)
    tick()
    controlled = 12
    reply(key, "arrival", "validate_start", valid(11, 12))
    confirmPrivacy(key, {{id = "31"}})
    tick()
    assert(#notices == 0 and not next(wire))
    assert(historyRow(key, "both_arrived", "furniture=411") and historyRow(key, "api_reply", "step=arrival"))
    assert(historyRow(key, "arrival_privacy_denied", "witness=31") and historyRow(key, "failed", "code=arrival_privacy_denied"))
    assert(historyRow(key, "notice_suppressed", "reason=not_controlled") and not historyRow(key, "api_request", "step=start"))
    invite.shutdown()
end

invite.on_begin()
local function prepareRomanceHandoff()
    controlled, wire, queued, notices, schedulers = 11, {}, {}, {}, {}
    for _, person in pairs(actors) do
        person:move(point(300))
        person:setRunning()
    end
    startRomance(11, 12)
    local key = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
    preflight(key, 11, 12)
    reply(key, "venue-1", "validate_start", valid(11, 12))
    event("started", 11, 12, "HZoiGameplay_Invite")
end
local relationship = require("EncounterRelationship")
local onRefusal = relationship.onRefusal
local refusalCount = 0
relationship.onRefusal = function()
    refusalCount = refusalCount + 1
end
local coop = {GetEntityId = function() return entity(900) end, HostId = entity(11), MainTargetId = entity(12),
    OriginInteractionBagId = "Co_TryTo_Mood_Lover", CoopId = "HZoiGameplay_Coop_Refuse", CurrentResult = "None"}
prepareRomanceHandoff()
schedulers = {coop}
event("canceled", 11, 12, "HZoiGameplay_Invite", "Coop")
tick()
assert(#notices == 0 and refusalCount == 0)
coop.OriginInteractionBagId = "HZoiGameplay_Invite"
tick()
local refusal = "HZoiGameplay_InviteDialogue_Fail"
event("started", 11, 12, refusal)
event("started", 12, 11, refusal .. "_Feedback")
event("finished", 11, 12, refusal)
assert(refusalCount == 0, "Wait for both Zois to finish the native refusal")
event("finished", 12, 11, refusal .. "_Feedback")
event("finished", 12, 11, refusal .. "_Feedback")
assert(refusalCount == 1 and #queued == 1 and #notices == 0, "Complete the refusal once without walking")

prepareRomanceHandoff()
coop.MainTargetId = entity(21)
schedulers = {coop}
event("canceled", 11, 12, "HZoiGameplay_Invite", "Coop")
now = now + 2
tick()
assert(refusalCount == 1 and #queued == 1 and #notices == 1 and notices[1].code == "failed",
    "An unrelated scheduler must not turn a real cancellation into a dispatch")
relationship.onRefusal = onRefusal
invite.shutdown()

invite.on_begin()
controlled, wire, queued, schedulers = 11, {}, {}, {}
for _, person in pairs(actors) do
    person:move(point(300))
    person:setRunning()
end
actors[11]:autonomyAllowed(true)
local ready, interrupted = invite.beginNpc(11, 12)
assert(ready)
preflight(interrupted, 11, 12)
actors[12]:setRunning("ordinary_task", inzoi.EB1InteractionPlayReason.Autonomy)
actors[12]:finishSoon(true)
reply(interrupted, "venue-1", "validate_start", valid(11, 12))
assert(#queued == 0)
actors[12]:finishSoon(false)
actors[12]:setRunning()
actors[11]:busy(true)
local canceledBefore = #canceled
tick()
assert(#queued == 0 and #canceled == canceledBefore,
    "A player action queued while waiting supersedes the invitation without being canceled")
actors[11]:busy(false)
assert(invite.beginNpc(11, 12), "A superseded invitation releases both Zois")
invite.shutdown()

do
    invite.on_begin()
    controlled, wire, queued, notices, timeScale = 1, {}, {}, {}, 0
    local originalPermission, originalPath = site.IsCharacterAllowedInRoom, site.IsExistInternalPath
    site.IsCharacterAllowedInRoom = function() return true end
    site.IsExistInternalPath = function(_, _, _, params)
        assert(params.bIgnorePermission == false and actors[params.EntityId.Value])
        return true
    end
    local denialsBefore = #entryDenials
    local requesters, markers, genders = {11, 12, 21, 22, 31}, {}, {}
    for _, who in ipairs(requesters) do
        local person = actors[who]
        person:move(point(300))
        person:setRunning()
        genders[who] = person.GetGenderType
        person.GetGenderType = function() return inzoi.EB1GenderType.Female end
        local marker = person:queueMarker(1)
        markers[who] = marker
        -- The queue row is already gone and a different Zoi is controlled.
        -- Recognition must read this marker's current reason, not old work.
        person:promoteMarker(marker)
        event("started", who, 1, menu)
        tick()
    end
    local effectsBefore = #markerEffects
    now = now + 600
    tick()
    assert(next(wire) == nil and #queued == 0 and #notices == 0 and #markerEffects == effectsBefore,
        "Five paused User Romance markers remain on their original female requesters")
    timeScale = 1
    tick(600)
    local count, nonce = 0
    for key in pairs(wire) do
        count = count + 1
        nonce = assert(key:match("^encounter%.(romance%-[^.]+)%.features$"))
    end
    assert(count == 1 and #notices == 4 and #markerEffects == effectsBefore + 4,
        "On resume one requester reserves the shared male partner before any SDK response")
    assert(#entryDenials == denialsBefore + 4, "Every denied marker writes one structured diagnostic")
    local denied = {}
    for _, notice in ipairs(notices) do
        assert(notice.code == "busy" and markers[notice.owner] and not denied[notice.owner],
            "Every overlapping non-controlled User requester receives its own busy notice once")
        denied[notice.owner] = true
    end
    for index = denialsBefore + 1, #entryDenials do
        local denial = entryDenials[index]
        assert(denied[tonumber(denial.initiator)] and denial.target == "1" and denial.reason == "busy"
            and denial.queue_id == markers[tonumber(denial.initiator)].InteractionQueueId,
            "A busy diagnostic identifies the original requester, partner and native marker")
    end
    local winner
    for _, who in ipairs(requesters) do if not denied[who] then assert(not winner); winner = who end end
    assert(winner and controlled == 1, "Arbitration does not change possession or replace the requested pair")
    preflight(nonce, winner, 1)
    local args = reply(nonce, "venue-1", "validate_start", valid(winner, 1))
    assert(args.initiator == tostring(winner) and args.participants[1] == tostring(winner)
        and args.participants[2] == "1" and args.start_mode == "start_autonomous_scene",
        "The successful request uses the original pair and the autonomous background start path")
    assert(#queued == 1 and queued[1].who == winner and queued[1].target == 1
        and queued[1].reason == inzoi.EB1InteractionPlayReason.User,
        "Exactly one native invitation follows the five resumed Romance markers")
    nativeConversation(winner, 1, true)
    tick()
    assert(next(wire) == nil and #queued == 1 and #notices == 4,
        "The first refusal finishes normally without reviving the four rejected markers")
    assert(invite.beginNpc(11, 12) and invite.beginNpc(21, 22),
        "After arbitration the released Zois can still start disjoint autonomous encounters")
    invite.shutdown()
    for who, getter in pairs(genders) do actors[who].GetGenderType = getter end
    site.IsCharacterAllowedInRoom, site.IsExistInternalPath = originalPermission, originalPath
end

-- A player invitation and an autonomous one share the inviter's history.
-- Exercise real claims and playback evidence across several searches.
do
    invite.on_begin()
    objects[431] = furniture(3425)
    local venues = {rows[1], {furniture_id = "431", profile = {kind = "shower.booth"}, available = true}}
    local function choose(first, second, manual, expected, rejectBooth)
        for _, person in pairs(actors) do
            person:move(point(300))
            person:setRunning()
        end
        controlled, wire, queued, notices = first, {}, {}, {}
        local id
        if manual then
            startRomance(first, second)
            id = assert(assert(next(wire)):match("^encounter%.(romance%-[^.]+)%.features$"))
        else
            local ok
            ok, id = invite.beginNpc(first, second)
            assert(ok, id)
        end
        preflight(id, first, second, venues)
        if rejectBooth then
            local rejected = reply(id, "venue-1", "validate_start", {valid = false, code = "no_matching_scenes"})
            assert(rejected.furniture_id == "431", "Try the booth before repeating the bed")
        end
        local args = reply(id, rejectBooth and "venue-2" or "venue-1", "validate_start", valid(first, second))
        assert(args.furniture_id == expected and not args.furniture_pair_id, "Unexpected venue " .. tostring(args.furniture_id))
        return id
    end
    local function play(first, second, manual, expected)
        local id = choose(first, second, manual, expected)
        nativeConversation(first, second)
        tick()
        local reason = manual and inzoi.EB1InteractionPlayReason.User or inzoi.EB1InteractionPlayReason.Autonomy
        arrived(first, WALK, reason)
        arrived(second, WALK, reason)
        tick()
        assert(reply(id, "arrival", "validate_start", valid(first, second)).furniture_id == expected)
        confirmPrivacy(id)
        local args = reply(id, "start", "start_autonomous_scene", {accepted = true})
        assert(args.furniture_id == expected and not args.furniture_pair_id)
        local sid = "rotation-" .. id
        observers.event(snapshot(id, sid, first, second, "playing", "session_started"))
        observers.event(snapshot(id, sid, first, second, "ended", "session_ended",
            {cleanup_complete = true, stop_reason = "ok", stop_origin = {source = "framework"}, playing_seconds = 3}))
        tick()
        return id
    end
    play(11, 12, false, "411")
    choose(12, 11, true, "411") -- being invited does not spend the partner's turn
    nativeConversation(12, 11, true)
    tick()
    local fallback = choose(11, 12, true, "411", true)
    nativeConversation(11, 12, true)
    tick()
    assert(historyRow(fallback, "venue_claimed", "repeat_fallback=true"))
    choose(11, 12, false, "431")
    nativeConversation(11, 12, true)
    tick()
    local booth = play(11, 22, true, "431") -- refusal and a change of partner preserve the last venue
    assert(historyRow(booth, "venues_ranked", "previous_group=beds"))
    local back = play(11, 12, false, "411")
    assert(historyRow(back, "venues_ranked", "previous_group=showers"))
    rewind()
    play(11, 12, false, "411")
    invite.shutdown()
    invite.on_begin()
    choose(11, 12, true, "411")
    invite.shutdown()
end

emit("NPC invitation checks passed: concurrent sessions, privacy, venue rotation, and one-time return after native overlap.")
