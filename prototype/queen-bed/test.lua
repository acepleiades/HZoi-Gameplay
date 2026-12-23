local callbacks, clientCallbacks, pending, queued, logs = {}, nil, {}, {}, {}
local clock, ownerId, partnerId, bedId, alternateBedId = 100, 20522, 20524, 21166, 21167
local showerId, sofaId, sofaLocation = 21169, 21168, {X = 900, Y = 500, Z = 0}
local controlled, blockedSide, queueResult = ownerId, false, "Success"
local notices, privacyQueries, speech = {}, {}, {}
local simulationRunning = true
local observerId = 20526
local scores = {}
local partnerStage, partnerGender, ownerGender = 32, 2, 1
local pairEligible, initiatorMood = true, true
local gameplayGroups = {}
local walkable = function() return true end
local bedPath = function() return true end
local bedRoom = function() return true end
local bedSlots
local SELECT_VENUE = "HZoiGameplay_SelectVenue"
local QUEUED_FURNITURE = "HZoiGameplay_QueuedFurniture"
local INVITE = "HZoiGameplay_Invite"
local pendingCoops, currentCoops = {}, {}
local nativeSchedulers = {}
local nativeQueues, nativeInteractions, nativePlayReasons = {}, {}, {}
local markerSequence, markerEffects = 100, {}
local function entity(i) return {Value = i or -1} end
local function point(x, y, z) return {X = x, Y = y, Z = z} end
local function actor(i)
    local pos = point(0, 0, 0)
    local activeMarker, activeBag, activeReason
    local component
    local function enqueueMarker(bag, target, location, front)
        markerSequence = markerSequence + 1
        local row = {InteractionQueueId = markerSequence, InteractionBagId = bag,
            PickedEntityId = entity(target), ImpactPoint = location, PlayReason = inzoi.EB1InteractionPlayReason.User}
        table.insert(component.InteractionQueue, front and 1 or #component.InteractionQueue + 1, row)
        markerEffects[#markerEffects + 1] = {kind = "queued", id = row.InteractionQueueId, front = front}
        return row
    end
    local function endMarker(row, kind, reason)
        if activeMarker == row then activeMarker = nil end
        for index, queuedRow in ipairs(component.InteractionQueue) do
            if queuedRow == row then table.remove(component.InteractionQueue, index); break end
        end
        markerEffects[#markerEffects + 1] = {kind = kind, id = row.InteractionQueueId}
        callbacks["interaction." .. kind]({entity_id = entity(i), target_entity_id = row.PickedEntityId,
            interaction_bag_id = row.InteractionBagId, interaction_queue_id = row.InteractionQueueId, reason = reason})
    end
    component = {
        IsCurrentInteractionCoop = function() return currentCoops[i] == true end,
        IsPendingCoop = function() return pendingCoops[i] == true end,
        GetCurrentCoopSchedulerId = function() return entity() end,
        IsQueueEmpty = function() return not nativeQueues[i] and #component.InteractionQueue == 0 end,
        IsPlayingInteraction = function()
            return activeMarker ~= nil or activeBag ~= nil or currentCoops[i] == true or nativeInteractions[i] == true
        end,
        GetCurrentInteractionPlayReason = function()
            return activeMarker and activeMarker.PlayReason or activeReason or nativePlayReasons[i] or 0
        end,
        GetCurrentInteractionBagId = function() return activeMarker and activeMarker.InteractionBagId or activeBag or "None" end,
        GetCurrentInteractionQueueId = function()
            return activeMarker and activeMarker.InteractionQueueId or (activeBag and 76 or -1)
        end,
        GetCurrentInteractionPickedEntityId = function() return activeMarker and activeMarker.PickedEntityId or entity() end,
        GetCurrentInteractionTargetEntityId = function() return activeMarker and activeMarker.PickedEntityId or entity() end,
        GetCurrentAction = function(_, actionType)
            assert(actionType == inzoi.EB1ActionType.Delay)
            local row = activeMarker
            if row then
                return {NonTargetLocation = row.ImpactPoint, TryFinish = function(_, reason)
                    assert(reason == inzoi.EB2InteractionFailReason.None)
                    endMarker(row, "finished", reason)
                    return true
                end}
            end
        end,
        InteractionQueue = {},
        AddInteractionQueueByParam = function(_, target, destination, bag, _, front)
            if bag == SELECT_VENUE or bag == QUEUED_FURNITURE or bag == "HZoiGameplay_WaitForPartner" then
                if queueResult ~= "Success" then return queueResult end
                enqueueMarker(bag, target.Value, destination, front)
                return "Success"
            end
            if queueResult ~= "Success" then return queueResult end
            queued[#queued + 1] = {id = i, target = target.Value, destination = destination, bag = bag, front = front}
            if bag == INVITE and activeMarker then
                markerEffects[#markerEffects + 1] = {kind = "invitation", id = activeMarker.InteractionQueueId, front = front}
            end
            return "Success"
        end,
        TryCancelInteractionByBagId = function(_, bag)
            logs[#logs + 1] = "native_cancel " .. bag
        end,
        TryCancelInteraction = function(_, queueId, reason)
            if activeMarker and activeMarker.InteractionQueueId == queueId then
                endMarker(activeMarker, "canceled", reason)
                return
            end
            for _, row in ipairs(component.InteractionQueue) do
                if row.InteractionQueueId == queueId then endMarker(row, "canceled", reason); return end
            end
        end,
    }
    return {
        GetEntityId = function() return entity(i) end,
        GetZoiGroupId = function() return entity(gameplayGroups[i]) end,
        GetComponent = function() return component end,
        GetGrowthStep = function() return i == partnerId and partnerStage or 32 end,
        IsSpawned = function() return true end,
        GetGenderType = function() return i == ownerId and ownerGender or partnerGender end,
        GetLocation = function() return pos end,
        ClickVenue = function(_, target, location) return enqueueMarker(SELECT_VENUE, target, location, false) end,
        StartVenue = function(_, row, beforePromotion, beforeCurrent)
            local function promote()
                activeMarker = row
                for index, queuedRow in ipairs(component.InteractionQueue) do
                    if queuedRow == row then table.remove(component.InteractionQueue, index); break end
                end
            end
            if not beforePromotion then promote() end
            if beforePromotion == "unlisted" then
                for index, queuedRow in ipairs(component.InteractionQueue) do
                    if queuedRow == row then table.remove(component.InteractionQueue, index); break end
                end
            end
            callbacks["interaction.started"]({entity_id = entity(i), target_entity_id = row.PickedEntityId,
                interaction_bag_id = row.InteractionBagId, interaction_queue_id = row.InteractionQueueId})
            if beforeCurrent then beforeCurrent() end
            if beforePromotion then promote() end
        end,
        CancelVenue = function(_, row, reason) endMarker(row, "canceled", reason or inzoi.EB1InteractionCancelReason.User) end,
        SetOrdinaryAction = function(_, bag, reason) activeBag, activeReason = bag, reason end,
        MoveTo = function(_, p) pos = p end,
    }
end
local owner, partner, observer = actor(ownerId), actor(partnerId), actor(observerId)
local bed = {
    GetLocation = function() return point(300, 300, 0) end,
    GetRotation = function() return {Yaw = 90} end,
    GetComponent = function() return bedSlots end,
}
local site = {
    IsIn = function() return true end,
    IsSameRoom = function(_, _, destination) return bedRoom(destination) end,
    IsExistInternalPath = function(_, _, destination, params)
        assert(params.bIgnorePermission == false)
        return bedPath(destination, params.EntityId.Value)
    end,
}
local manager = {
    GetAllEntities = function(_, kind)
        if kind == inzoi.EB2EntityType.CoopScheduler then return nativeSchedulers end
        return {owner, partner}
    end,
    FindCharacter = function(_, i)
        if i.Value == ownerId then return owner end
        if i.Value == partnerId then return partner end
        if i.Value == observerId then return observer end
    end,
    FindGameObject = function(_, i)
        if i.Value == bedId or i.Value == showerId then return bed end
        if i.Value == sofaId then
            return {GetLocation = function() return sofaLocation end, GetRotation = bed.GetRotation}
        end
        if i.Value == alternateBedId then
            return {GetLocation = function() return point(600, 300, 0) end, GetRotation = bed.GetRotation}
        end
    end,
}
local line = print
print = function(text) logs[#logs + 1] = text end
os.time = function() return clock end
-- Run the real B1 receiver and writer against an in-memory history.cfg.
-- Validate the saved records, since a malformed B2 message can be discarded.
local history = require("GameplayHistory")
local historyFile = ""
local function historyCommand(command)
    local address = " mod_id=HZoiGameplay_4BD2AC16 section=gameplay_runtime key=history"
    if command == "uimod.cfg_load" .. address then return false, "Key not found" end
    local save = "uimod.cfg_save" .. address .. ' value="'
    assert(command:sub(1, #save) == save and command:sub(-1) == '"')
    historyFile = command:sub(#save + 1, -2)
    return true
end
local function historyRow(requestKey, event, field)
    history.flush()
    local nonce = assert(requestKey:match("^encounter%.([%w_%-]+)%."))
    for row in historyFile:gmatch("[^\n]+") do
        if row:match(" attempt=(%S+)") == nonce and row:match(" event=(%S+)") == event
            and (not field or (row .. " "):find(" " .. field .. " ", 1, true)) then
            return row
        end
    end
    error(("Missing history.cfg record for %s, %s %s"):format(nonce, event, field or ""))
end
UE = {FVector = point}
inzoi = {
    cli = {execute = historyCommand},
    FB1ZoiGroupId = entity,
    FB1EntityId = entity, getB2Manager = function(name)
        if name == "FB2SiteManager" then return {FindClosestSite = function() return site end} end
        return manager
    end,
    FB1NavigationQueryParams = function() return {} end,
    getB2Subsystem = function()
        return {IsOnWalkableGrid = function(_, p) return (not blockedSide or p.X >= 600) and walkable(p) end}
    end,
    EB2EntityType = {Character = 3, CoopScheduler = 4}, EB1GenderType = {Male = 1, Female = 2},
    message = {send_to_client = function(target, kind, value)
        if kind == "HZoiGameplay.History" then return history.receive(value) end
        if kind == "HZoiGameplay.WitnessTrace" then
            local query = require("SceneZOIAddon.Json").decode(value)
            query.testCarrier = target.Value
            if query.kind == "arrival" then privacyQueries[#privacyQueries + 1] = query end
        else
            assert(kind == "HZoiGameplay.Notice")
            notices[#notices + 1] = value
        end
    end},
    FB2TargetSlotParam = function() return {} end, EB1SlotType = {Interaction = 7},
    EB1ActionType = {Delay = 33},
    EB2InteractionFailReason = {None = 0},
    EB2ComponentType = {Interaction = 1, Slot = 2}, EB1InteractionPlayReason = {User = 1, SocialEventAction = 33},
    EB1InteractionCancelReason = {None = 0, User = 1, CharacterOverlap = 77, FailedMoveOver = 78,
        CoopCanceled = 79, SocialEventAction = 69},
    EB1AddInteractionQueueResult = {Success = "Success", EnqueueConditionCheckFail = "EnqueueConditionCheckFail"},
    FB2ControllerSystem = {GetPossessEntityId = function() return entity(controlled) end},
    event = {
        on = function(key, func) callbacks[key] = func; return 1 end,
        off = function(key) callbacks[key] = nil end,
    },
}
local completions, outcomes = {}, {}
local refusalEffects, resultEffects = {}, {}
package.loaded.EncounterRelationship = {
    onRefusal = function(attempt, initiator, partner)
        assert(initiator:GetEntityId().Value == tonumber(attempt.initiator))
        assert(partner:GetEntityId().Value == tonumber(attempt.partner))
        refusalEffects[#refusalEffects + 1] = attempt.nonce
    end,
    onResult = function(attempt, record, result, initiator, partner)
        assert(initiator:GetEntityId().Value == tonumber(attempt.initiator))
        assert(partner:GetEntityId().Value == tonumber(attempt.partner))
        assert(record.ended and result.apply_outcome and result.cleanup_complete)
        resultEffects[#resultEffects + 1] = record.session_id
    end,
}
package.loaded["EncounterConsequences"] = {
    onCompletion = function(record, who, task, index)
        completions[#completions + 1] = {session = record.session_id, who = who, task = task, index = index}
    end,
    onResult = function(record, result)
        outcomes[#outcomes + 1] = {record = record, result = result}
    end,
}
package.loaded["SceneZOIAddon.Client"] = {
    new = function(_, observers)
        clientCallbacks = observers
        return {
            client_id = "client.test",
            refresh_owner = function() end,
            tick = function() end,
            request = function(_, carrier, key, op, args)
                pending[#pending + 1] = {key = key, op = op, args = args, carrier = carrier:GetEntityId().Value}
            end,
        }
    end,
}
package.loaded.NpcInitiative = {
    new = function() end,
    isSimulationRunning = function() return simulationRunning end,
}
package.loaded.InvitationEligibility = {
    moodAllowsInvitation = function(who) return who ~= nil and initiatorMood end,
    meetsRelationshipThreshold = function(first, second) return first ~= nil and second ~= nil and pairEligible end,
    canInvite = function(first, second) return first ~= nil and second ~= nil and pairEligible and initiatorMood end,
}
package.loaded.WitnessNative = {
    isGhost = function(person) return person.testGhost == true end,
    say = function(...) speech[#speech + 1] = {...} end,
    relationshipScore = function(witness, target, stat)
        assert(witness == observer, "Read the score from the observer's side")
        return scores[target:GetEntityId().Value][stat]
    end,
}
local module = require("Components.VenueInvite")
local component = {GetOwnerEntityId = function() return entity(controlled) end}
local state = {}
module.on_begin(state, component)
local function tick() module.tick(.05) end
local function request(op)
    local call = assert(table.remove(pending, 1), op)
    assert(call.op == op, call.op)
    return call
end
local function reply(op, value, sessions)
    local call = request(op)
    clientCallbacks.response({request_id = call.key, ok = true, result = value})
    if op == "get_version" and pending[1] and pending[1].op == "list_sessions" then
        reply("list_sessions", {sessions = sessions or {}})
    end
    return call
end
local json = require("SceneZOIAddon.Json")
local function privacyReply(query, seen, diagnostic)
    local receiver = {GetOwnerEntityId = function() return entity(query.testCarrier) end}
    module.on_lua_message(state, receiver, "HZoiGameplay.WitnessResult", json.encode({
        kind = "arrival", token = query.token, revision = query.revision,
        observations = seen and json.array(seen) or nil, diagnostic = diagnostic,
    }))
end
local function confirmPrivacy()
    privacyReply(assert(table.remove(privacyQueries, 1)), {})
end
local function snapshot(call, sessionId, phase, properties)
    local value = {
        addon_id = "hzoi.gameplay", addon_client_id = "client.test", request_id = call.key,
        id = sessionId, phase = phase, participants = {{id = tostring(ownerId)}, {id = tostring(partnerId)}},
    }
    for key, item in pairs(properties or {}) do value[key] = item end
    return value
end
local function taskCounts(first, second)
    return {
        {participant_id = tostring(ownerId), task_id = "excitement", completions = first},
        {participant_id = tostring(partnerId), task_id = "excitement", completions = second},
    }
end
local ordinaryEnd = {cleanup_complete = true, cleanup_code = "ok", stop_reason = "ok",
    stop_origin = {source = "framework", reason = "ok"}, playing_seconds = 1}
local function fire(kind, player, bag, victim, reason, nativeReason, queueId)
    callbacks["interaction." .. kind]({
        entity_id = entity(player), target_entity_id = entity(victim), interaction_bag_id = bag,
        reason = reason, Reason = nativeReason, interaction_queue_id = queueId,
    })
end
local function features(hasStopExplanation, missingFeature)
    return setmetatable({stop_session_display_reason = hasStopExplanation}, {__index = function(_, feature)
        if feature == missingFeature then return end
        if feature ~= "stop_session_display_reason" then return 1 end
    end})
end

local furnitureClicks = 0
local function selectFurniture(furniture, leaveQueued)
    furnitureClicks = furnitureClicks + 1
    local selector = controlled == ownerId and owner or partner
    local before = #markerEffects
    module.on_lua_message(state, component, "HZoiGameplay.FurnitureInvite",
        ("invite-1234567890000-%d|%d|%d"):format(furnitureClicks, controlled, furniture))
    if #markerEffects == before then return end
    local marker = selector:GetComponent().InteractionQueue[#selector:GetComponent().InteractionQueue]
    if not leaveQueued then
        selector:StartVenue(marker, true)
        tick()
    end
    return marker
end

local function invite(partner, bed, bedStatus, rejection, cancelPicker, preflightResult, legacyFurnitureSearch)
    local before = #queued
    selectFurniture(bed)
    reply("get_version", {features = features(1, legacyFurnitureSearch and "exact_furniture_search" or nil)})
    local venues = reply("find_furniture", {furniture = {
        {furniture_id = tostring(bedId), profile = {kind = "bed.queen"}, status = bedStatus or "available"},
        {furniture_id = tostring(alternateBedId), profile = {kind = "bed.single"}, status = "available"}
    }})
    assert(venues.args.origin_id == tostring(controlled))
    if legacyFurnitureSearch then
        assert(venues.args.furniture_id == nil, "Use the older host's nearby furniture search")
    else
        assert(venues.args.furniture_id == tostring(bed), "Inspect only the selected bed when the host supports it")
    end

    if bedStatus == "occupied" then return end
    if not pairEligible then
        assert(#pending == 0 and notices[#notices] == "no_eligible_partners")
        return
    end
    local picker = reply("open_participant_picker", {accepted = true})
    assert(picker.args.nearby == true and picker.args.mode == "roster" and picker.args.self == "required" and picker.args.min == 2 and picker.args.max == 2)
    assert(#picker.args.candidate_ids == 2 and picker.args.candidate_ids[1] == tostring(controlled)
        and picker.args.candidate_ids[2] == tostring(partner) and picker.args.disabled == nil)
    clientCallbacks.event({name = "participant_picker_finished", request_id = "unrelated", outcome = "confirmed", participants = {tostring(controlled), "999"}})
    assert(#queued == before and #pending == 0)
    if cancelPicker then
        clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key, outcome = "cancelled"})
        return
    end
    clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key,
        outcome = "confirmed", participants = {tostring(controlled), tostring(partner)}})
    reply("get_definitions", {actions = {
        handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"},
        vaginal_sex = {sexual_activity = "coital", content_rating = "EXPLICIT"},
        anal_sex = {sexual_activity = "penetrative_non_coital", content_rating = "EXPLICIT"},
    }})
    queueResult = rejection or "Success"
    local preflight = reply("validate_start", preflightResult or {valid = true})
    queueResult = "Success"
    assert(preflight.args.check_start_distance == false and preflight.args.placement.max_start_distance_m == nil)
    assert(table.concat(preflight.args.search.any_actions, ",") == "anal_sex,handjob,vaginal_sex",
        "Role bindings and feasible goals decide which scenes fit this pair, regardless of invitation direction")
    assert(not preflight.args.auto_restrictions, "A compatible anal scene must remain available in Auto")
    assert(preflight.args.furniture_id == tostring(bed) and preflight.args.stages == 4)
    assert(#preflight.args.goals == 2 and preflight.args.start_mode == "start_autonomous_scene")
    assert(preflight.args.context == nil, "Invitation context belongs to the actual playback request")
    return preflight.key
end
local WALK, RETRY = "HZoiGameplay_Walk", "HZoiGameplay_WalkRetry"
local COOP_WALK = "ClickMove_Self"

local function cancelNativeApproach(origin, coopId, targetId, withDialogue, cancelReason, failedWalker)
    local schedulerId = 25000
    fire("started", ownerId, INVITE, partnerId)
    fire("finished", ownerId, INVITE, partnerId)
    if withDialogue then fire("started", ownerId, "HZoiGameplay_InviteDialogue", partnerId) end

    local coop = {
        CoopId = coopId, OriginInteractionBagId = origin,
        HostId = entity(ownerId), MainTargetId = entity(targetId),
        GetEntityId = function() return entity(schedulerId) end,
        bSuppressNextCancelToast = false,
    }
    nativeSchedulers = {coop}
    -- In retail, started is emitted while the action is still in the queue.
    for _, who in ipairs({partnerId, ownerId}) do
        local person = who == ownerId and owner or partner
        local actions = person:GetComponent()
        actions.InteractionQueue = {{InteractionBagId = COOP_WALK, CoopSchedulerId = entity(schedulerId)}}
        fire("started", who, COOP_WALK, -1)
        actions.InteractionQueue = {}
    end
    local ownedApproach = origin == INVITE and targetId == partnerId and not withDialogue
    assert(coop.bSuppressNextCancelToast == ownedApproach,
        "Only the owned invitation approach may suppress the native cancel toast")

    failedWalker = failedWalker or partnerId
    local other = failedWalker == partnerId and ownerId or partnerId
    local reason = inzoi.EB1InteractionCancelReason[cancelReason or "FailedMoveOver"]
    fire("canceled", failedWalker, COOP_WALK, -1, nil, reason)
    fire("canceled", other, COOP_WALK, -1, "CoopCanceled")
    nativeSchedulers = {}
end

local function conversation(refusal, switchAfterRefusal, switchDuringDialogue)
    local first, second = controlled, controlled == ownerId and partnerId or ownerId
    local bag = INVITE
    local action = "HZoiGameplay_InviteDialogue" .. (refusal and "_Fail" or "")
    local count, effects = #queued, #refusalEffects
    fire("started", first, bag, second)
    fire("finished", first, bag, second)
    tick()
    assert(#queued == count and #pending == 0 and #refusalEffects == effects, "RequestCoop alone is not an answer")
    fire("started", first, action, second)
    fire("started", second, action .. "_Feedback", first)
    if switchDuringDialogue then controlled = switchDuringDialogue end
    fire("finished", first, action, second)
    tick()
    assert(#queued == count and #pending == 0 and #refusalEffects == effects, "Wait for the selected partner's response")
    fire("finished", second, action .. "_Feedback", first)
    assert(#refusalEffects == effects + (refusal and 1 or 0), "Settle the confirmed refusal immediately")
    if switchAfterRefusal then controlled = observerId end
    tick()
    if switchAfterRefusal then
        controlled = first
        fire("finished", second, action .. "_Feedback", first)
    end
    assert(#refusalEffects == effects + (refusal and 1 or 0), "Settle the confirmed refusal only once")
end


fire("finished", controlled, SELECT_VENUE, bedId)
fire("started", partnerId, SELECT_VENUE, bedId)
assert(#pending == 0, "Only a native start from the controlled Zoi opens the picker")
local ownerActions = owner:GetComponent()
local ordinaryWork = {InteractionQueueId = 61, InteractionBagId = "Read"}
ownerActions.InteractionQueue = {ordinaryWork}
local queuedMarker = assert(selectFurniture(bedId, true))
assert(ownerActions.InteractionQueue[1] == ordinaryWork and ownerActions.InteractionQueue[2] == queuedMarker
    and markerEffects[#markerEffects].front == false and queuedMarker.PickedEntityId.Value == -1
    and queuedMarker.InteractionBagId == QUEUED_FURNITURE,
    "The waiting action must keep its place in the queue without targeting the furniture")
tick()
assert(#pending == 0, "A queued native furniture action cannot preflight before it becomes current")
owner:CancelVenue(queuedMarker)
tick()
assert(#pending == 0 and ownerActions.InteractionQueue[1] == ordinaryWork,
    "Canceling a queued furniture action preserves ordinary work and makes no SDK calls")
ownerActions.InteractionQueue = {}
do
    -- Native bulk queue clearing does not necessarily emit a canceled event.
    simulationRunning = false
    assert(selectFurniture(bedId, true))
    ownerActions.InteractionQueue = {}
    local retry = assert(selectFurniture(alternateBedId, true))
    assert(retry.PickedEntityId.Value == -1)
    owner:CancelVenue(retry)
    simulationRunning = true

    local original = owner:ClickVenue(bedId)
    ownerActions.InteractionQueue[#ownerActions.InteractionQueue + 1] = ordinaryWork
    owner:StartVenue(original)
    tick()
    local replacement = ownerActions.InteractionQueue[1]
    assert(#pending == 0 and replacement.InteractionBagId == QUEUED_FURNITURE
        and replacement.PickedEntityId.Value == -1 and ownerActions.InteractionQueue[2] == ordinaryWork,
        "Retire a native furniture target before preflight without advancing past the invitation")
    owner:StartVenue(replacement)
    tick()
    reply("get_version", {features = features(1)})
    assert(pending[1].op == "find_furniture")
    owner:CancelVenue(replacement)
    reply("find_furniture", {furniture = {}})
    ownerActions.InteractionQueue = {}
end
local activeMarker = assert(selectFurniture(bedId))
owner:CancelVenue(activeMarker)
reply("get_version", {features = features(1)})
tick()
assert(#pending == 0 and #queued == 0, "Canceling the active furniture marker discards late preflight replies")
invite(partnerId, bedId, nil, nil, true, nil, true)
assert(#queued == 0 and #pending == 0 and logs[#logs]:find("picker_cancelled"))
invite(partnerId, bedId)
assert(queued[1].bag == INVITE and queued[1].target == partnerId)
do
    local last = #markerEffects
    assert(queued[1].front == true and markerEffects[last - 1].kind == "invitation"
        and markerEffects[last].kind == "finished" and markerEffects[last - 1].id == markerEffects[last].id,
        "Put the real invitation first, then finish the selected furniture marker")
    tick()
    assert(#markerEffects == last, "Finish the native furniture marker exactly once")
end
conversation(true, true)
assert(logs[#logs]:find("refused") and #queued == 1 and #pending == 0)

-- The same action can be used by another selected Zoi, at a different bed.
controlled = partnerId
blockedSide = true
queued = {}
invite(ownerId, alternateBedId)
assert(queued[1].id == partnerId and queued[1].target == ownerId)
local noticesAfterInvite = #notices
conversation(false, false, observerId)
assert(queued[2].bag == WALK and queued[2].id == partnerId
    and queued[3].bag == WALK and queued[3].id == ownerId and #pending == 0,
    "Switching to a bystander during dialogue keeps the original pair and walks")
local p1, p2 = queued[2].destination, queued[3].destination
assert(p1.X >= 600 and p2.X >= 600, "The wall-side points must be rejected")
assert((p1.X - p2.X)^2 + (p1.Y - p2.Y)^2 >= 150^2)
partner:MoveTo(point(p1.X, p1.Y, p1.Z + 90))
fire("finished", partnerId, WALK, -1)
controlled = ownerId
tick()
assert(#pending == 0 and #notices == noticesAfterInvite,
    "Switching to the invited partner during the walk still waits for both arrivals")
owner:MoveTo(point(p2.X, p2.Y, p2.Z + 90))
fire("finished", ownerId, WALK, -1)
controlled = observerId
tick()
local arrival = reply("validate_start", {valid = true, scene_id = "hzoi.bed", bindings = {male = "20522", female = "20524"}})
assert(arrival.args.check_start_distance == nil and arrival.args.furniture_id == tostring(alternateBedId)
    and arrival.args.initiator == tostring(partnerId) and arrival.carrier == observerId)
assert(#pending == 0 and #privacyQueries == 1, "Wait for sight proof before starting")
local query = table.remove(privacyQueries, 1)
assert(query.points[tostring(partnerId)].x == p1.X and query.points[tostring(ownerId)].x == p2.X)
privacyReply(query, nil, "observer_view_unavailable")
assert(#pending == 0 and #privacyQueries == 0)
controlled = ownerId
clock = clock + 1
tick()
local retryQuery = assert(table.remove(privacyQueries, 1))
assert(retryQuery.token ~= query.token and retryQuery.revision == query.revision + 1)
controlled = observerId
privacyReply(query, {})
assert(#pending == 0, "An obsolete sight reply cannot start the encounter")
scores = {[ownerId] = {Romance = 30}, [partnerId] = {Romance = 0, Friendship = 30}}
privacyReply(retryQuery, {{id = tostring(observerId)}})
local start = reply("start_autonomous_scene", {accepted = true, stages = 4})
assert(start.args.scene_id == "hzoi.bed" and start.args.bindings.male == "20522")
assert(start.args.initiator == tostring(partnerId) and start.carrier == observerId and #notices == noticesAfterInvite,
    "Accept the outstanding privacy result and dispatch playback without changing the original initiator")
local origin = start.args.context["hzoi.gameplay"]
assert(origin.version == 1 and origin.invitation_origin == "player" and origin.initiator_id == tostring(partnerId),
    "Retain the original player invitation through the privacy retry and change of control")
local stageIntent = origin.stage_intent
assert(stageIntent.version == 1 and #stageIntent.participant_ids == 2
    and stageIntent.participant_ids[1] == tostring(partnerId) and stageIntent.participant_ids[2] == tostring(ownerId)
    and stageIntent.lead_in_stage == 2 and stageIntent.preferred_contact_stage == 3
    and stageIntent.late_stage == 4 and stageIntent.contact_action == "vaginal_sex",
    "Publish the original invited pair and the vaginal lead-in policy when coital metadata supports it")
assert(logs[#logs]:find("start_accepted") and not logs[#logs]:find("session_started"))
clientCallbacks.event(snapshot(start, "unrelated", "playing", {name = "session_started",
    addon_client_id = "different.client"}))
clientCallbacks.event(snapshot(start, "unrelated", "playing", {name = "session_started",
    participants = {{id = tostring(ownerId)}, {id = "999"}}}))
assert(not logs[#logs]:find("session_started"))
clientCallbacks.event(snapshot(start, "test", "playing", {name = "session_started", focused = false}))
assert(logs[#logs]:find("session_started"))
for _ = 1, 500 do
    clientCallbacks.event(snapshot(start, "test", "playing", {name = "game_clock_changed", focused = false}))
end
clientCallbacks.event(snapshot(start, "test", "playing", {name = "game_clock_changed", focused = true}))

-- The policy decides whether to leave. VenueInvite must not ask a Close
-- witness or another participant to play the startled animation.
do
    local witness, reaction = require("EncounterWitness"), require("WitnessReaction")
    local replyBefore, beginBefore = witness.reply, reaction.begin
    local onSight, calls = nil, {}
    witness.reply = function(_, _, _, _, _, sight) onSight = sight end
    module.on_lua_message(state, component, "HZoiGameplay.WitnessResult", json.encode({token = start.key .. ".1"}))
    witness.reply = replyBefore
    reaction.begin = function(who, target, session, actor, busy)
        calls[#calls + 1] = {witness = actor(who), target = actor(target), session = session, busy = busy(who)}
    end
    local who, seen = tostring(observerId), tostring(partnerId)
    assert(controlled == observerId)
    onSight(who, seen, true)
    assert(not calls[1].busy, "The selected witness can react to a first sighting")
    controlled = ownerId
    onSight(who, seen, false)
    assert(#calls == 1, "The Close pool must not request a flinch")
    onSight(seen, tostring(ownerId), true)
    assert(calls[2].busy, "An active participant cannot react to another encounter")
    onSight(who, seen, true)
    assert(#calls == 3 and not calls[3].busy and calls[3].witness == observer
        and calls[3].target == partner and calls[3].session == "test")
    controlled, reaction.begin = observerId, beginBefore
end

local function reportWitnessStop(session, startCall, expectedDisplayReason)
    local json = require("SceneZOIAddon.Json")
    local witness = require("EncounterWitness")
    local original = witness.reply
    local message = "Jaewoo and Minah decided to stop after someone walked in on them."
    witness.reply = function(record, _, _, _, _, _, stop)
        if session == "test" then
            assert(record.arrivalWitnesses[tostring(observerId)], "Successful arrival establishes the continuity baseline")
        end
        stop("witness_sighting", message)
    end
    module.on_lua_message(state, component, "HZoiGameplay.WitnessResult",
        json.encode({token = startCall.key .. ".1"}))
    witness.reply = original
    local stop = reply("request_stop", {accepted = true})
    assert(stop.args.session_id == session and stop.args.reason == "witness_sighting")
    assert(stop.args.display_reason == (expectedDisplayReason and message or nil))
end

reportWitnessStop("test", start, true)
local completion = snapshot(start, "test", "playing", {name = "task_completed", participant_id = tostring(ownerId),
    task = {id = "excitement", completion_index = 1}})
clientCallbacks.event(completion)
clientCallbacks.event(completion)
clientCallbacks.event(snapshot(start, "other", "ended", {name = "session_ended", task_state = taskCounts(5, 5),
    result_facts = ordinaryEnd}))
assert(#completions == 1 and #outcomes == 0, "Ignore duplicate completions and foreign sessions")
local ended = snapshot(start, "test", "ended", {name = "session_ended", task_state = taskCounts(2, 0),
    result_facts = ordinaryEnd})
clientCallbacks.event(ended)
clientCallbacks.event(ended)
assert(#completions == 2 and completions[2].index == 2 and #outcomes == 1)
assert(outcomes[1].record.completions[tostring(partnerId)].excitement == 0)
assert(outcomes[1].record.furniture == tostring(alternateBedId))
assert(outcomes[1].result.task_counts_complete and logs[#logs]:find("session_ended"))
assert(#resultEffects == 1 and resultEffects[1] == "test", "Apply the relationship result once after cleanup")
tick()
do
    -- The message carrier changed during the walk. The original pair, venue,
    -- retry and playback milestones should still share the same attempt ID.
    historyRow(start.key, "attempt_started", "initiator=" .. partnerId)
    historyRow(start.key, "walk_arrived", "participant=" .. partnerId)
    historyRow(start.key, "walk_arrived", "participant=" .. ownerId)
    local arrived = historyRow(start.key, "both_arrived", "furniture=" .. alternateBedId)
    assert(arrived:match(" initiator=(%d+)") == tostring(partnerId) and arrived:match(" partner=(%d+)") == tostring(ownerId))
    historyRow(start.key, "api_request", "step=arrival")
    historyRow(start.key, "api_reply", "step=arrival")
    historyRow(start.key, "arrival_privacy_unresolved")
    historyRow(start.key, "arrival_privacy_confirmed")
    historyRow(start.key, "api_request", "step=start")
    historyRow(start.key, "api_reply", "step=start")
    historyRow(start.key, "start_accepted")
    historyRow(start.key, "session_started", "session=test")
    historyRow(start.key, "session_focus", "focused=false")
    historyRow(start.key, "session_focus", "focused=true")
    assert(not historyFile:find("game_clock_changed") and not historyFile:find("Jaewoo"))
    historyRow(start.key, "session_ended", "session=test")
end

controlled, blockedSide, queued = ownerId, false, {}
invite(partnerId, bedId)
fire("canceled", ownerId, INVITE, partnerId)
tick()
assert(#pending == 0 and #queued == 1 and logs[#logs - 1]:find("failed"))

queued = {}
invite(partnerId, bedId)
local noticeCount = #notices
fire("started", ownerId, INVITE, partnerId)
fire("finished", ownerId, INVITE, partnerId)
clock = clock + 9
tick()
assert(#notices == noticeCount, "Allow time for the conversation to enter the native queue")
pendingCoops[partnerId] = true
clock = clock + 15
tick()
assert(#notices == noticeCount, "Wait while the partner's native conversation is pending")
pendingCoops[partnerId], currentCoops[ownerId] = nil, true
clock = clock + 15
tick()
assert(#notices == noticeCount, "Wait while the initiator is in the native conversation")
currentCoops[ownerId] = nil
tick()
clock = clock + 1
tick()
clock = clock + 1
tick()
assert(#notices == noticeCount, "Deferral allows the end events to be delivered after both Coops clear")
clock = clock + 1
tick()
assert(#notices == noticeCount + 1 and notices[#notices] == "failed" and #queued == 1 and #pending == 0,
    "An abandoned conversation should end promptly and never start walks or SceneZOI")

queued = {}
invite(partnerId, bedId)
noticeCount = #notices
local dialogue = "HZoiGameplay_InviteDialogue"
fire("started", ownerId, INVITE, partnerId)
fire("finished", ownerId, INVITE, partnerId)
fire("started", ownerId, dialogue, partnerId)
fire("started", partnerId, dialogue .. "_Feedback", ownerId)
currentCoops[ownerId], currentCoops[partnerId] = true, true
clock = clock + 15
tick()
assert(#notices == noticeCount and #queued == 1, "Keep waiting while the expected dialogue is playing")
currentCoops[ownerId], currentCoops[partnerId] = nil, nil
clock = clock + 1
tick()
clock = clock + 1
tick()
fire("finished", ownerId, dialogue, partnerId)
fire("finished", partnerId, dialogue .. "_Feedback", ownerId)
tick()
tick()
assert(#notices == noticeCount and #queued == 3 and queued[2].bag == WALK and queued[3].bag == WALK,
    "Both late dialogue endings should advance to walking once")
fire("failed", partnerId, WALK, -1)

queued = {}
invite(partnerId, bedId)
fire("started", ownerId, INVITE, partnerId)
fire("failed", ownerId, INVITE, partnerId, nil, "CannotFindSpace")
assert(logs[#logs - 1]:find("CannotFindSpace", 1, true), "Keep the native event's failure reason in diagnostics")

local nativeConversationPoint = require("VenueApproach").conversationPoint
require("VenueApproach").conversationPoint = function() end
local acceptCoop = "HZoiGameplay_Coop_Accept"
queued = {}
invite(partnerId, bedId)
noticeCount = #notices
cancelNativeApproach(INVITE, acceptCoop, partnerId)
tick()
assert(#queued == 1, "Do not requeue in the frame of a canceled approach")
nativeQueues[partnerId] = true
clock = clock + 2
tick()
assert(#queued == 1, "Wait for the partner's native queue to empty")
nativeQueues[partnerId], nativeInteractions[partnerId] = nil, true
clock = clock + 1
tick()
assert(#queued == 1, "Wait for the partner's native overlap recovery action")
nativeInteractions[partnerId] = nil
clock = clock + 1
tick()
assert(#queued == 2 and queued[2].bag == INVITE and queued[2].id == ownerId and queued[2].target == partnerId
    and #pending == 0 and #notices == noticeCount, "Retry the same native invitation once both Zois are idle")
conversation(false)
assert(#queued == 4 and queued[3].bag == WALK and queued[4].bag == WALK,
    "Retry must await both native dialogue endings before walking")
fire("failed", partnerId, WALK, -1)

queued = {}
invite(partnerId, bedId)
cancelNativeApproach(INVITE, acceptCoop, partnerId)
clock = clock + 2
tick()
assert(#queued == 2 and queued[2].bag == INVITE)
cancelNativeApproach(INVITE, acceptCoop, partnerId)
clock = clock + 2
tick()
assert(#queued == 2 and #pending == 0, "A second native approach failure must never requeue again")
clock = clock + 91
tick()

queued = {}
invite(partnerId, bedId)
noticeCount = #notices
cancelNativeApproach(INVITE, acceptCoop, partnerId)
nativeInteractions[partnerId] = true
clock = clock + 12
tick()
nativeInteractions[partnerId] = nil
clock = clock + 1
tick()
assert(#queued == 1 and #pending == 0 and #notices == noticeCount + 1,
    "A retry must expire if either Zoi stays busy")

queued = {}
invite(partnerId, bedId)
noticeCount = #notices
cancelNativeApproach(INVITE, acceptCoop, partnerId)
nativePlayReasons[ownerId] = inzoi.EB1InteractionPlayReason.User
fire("started", ownerId, "OtherInteraction", -1)
nativePlayReasons[ownerId] = nil
clock = clock + 3
tick()
assert(#queued == 1 and #pending == 0 and #notices == noticeCount + 1,
    "A new player action must supersede the invitation retry")

for _, unrelated in ipairs({{origin = "OtherInvite", target = partnerId}, {origin = INVITE, target = observerId}}) do
    queued = {}
    invite(partnerId, bedId)
    cancelNativeApproach(unrelated.origin, acceptCoop, unrelated.target)
    clock = clock + 2
    tick()
    assert(#queued == 1 and #pending == 0, "An unrelated native cooperative walk must never requeue the invitation")
    fire("canceled", ownerId, INVITE, partnerId)
end

queued = {}
invite(partnerId, bedId)
cancelNativeApproach(INVITE, acceptCoop, partnerId, true)
clock = clock + 2
tick()
assert(#queued == 1 and #pending == 0, "Never retry after either Zoi starts the native dialogue")
fire("canceled", ownerId, INVITE, partnerId)

-- A clear short walk can break the native approach collision. Its completion
-- still needs to result in a fresh native answer from both Zois.
do
    local approach = require("VenueApproach")
    local reposition = point(115, 30, 0)
    local function beginRecovery(reason, walker, coop)
        local failed = walker == ownerId and owner or partner
        local other = walker == ownerId and partner or owner
        approach.conversationPoint = function(person, counterpart)
            assert(person == failed and counterpart == other, "Only the blocked walker moves for approach recovery")
            return reposition
        end
        owner:MoveTo(point(0, 0, 90))
        partner:MoveTo(point(30, 0, 90))
        queued = {}
        invite(partnerId, alternateBedId)
        local before = #notices
        cancelNativeApproach(INVITE, coop, partnerId, nil, reason, walker)
        clock = clock + 2
        tick()
        assert(#queued == 2 and queued[2].bag == RETRY and queued[2].id == walker
            and queued[2].destination == reposition and #pending == 0 and #notices == before,
            "One native recovery walk for a blocked participant before repeating the invitation")
        tick()
        assert(#queued == 2 and #pending == 0, "Wait for the recovery move before asking again")
        return failed
    end

    local function expectNativeRetry(index)
        clock = clock + 1
        tick()
        local call = queued[index]
        assert(#queued == index and call.bag == INVITE and call.id == ownerId
            and call.target == partnerId and #pending == 0, "Recovery returns to the original native invitation")
    end

    local function finishRecovery(person, who, spot, nextInvite)
        person:MoveTo(point(spot.X, spot.Y, spot.Z + 90))
        fire("finished", who, RETRY, -1)
        expectNativeRetry(nextInvite)
    end

    for _, case in ipairs({
        {reason = "CharacterOverlap", walker = partnerId, coop = acceptCoop},
        {reason = "FailedMoveOver", walker = ownerId, coop = "HZoiGameplay_Coop_Refuse", refusal = true},
    }) do
        local failed = beginRecovery(case.reason, case.walker, case.coop)
        finishRecovery(failed, case.walker, reposition, 3)
        conversation(case.refusal)
        if case.refusal then
            assert(#queued == 3 and #pending == 0 and logs[#logs]:find("refused"),
                "Native refusal after recovery applies the refusal without a venue walk")
        else
            assert(#queued == 5 and queued[4].bag == WALK and queued[5].bag == WALK and #pending == 0,
                "Native acceptance after recovery begins the venue walk")
            fire("failed", partnerId, WALK, -1)
        end
    end

    local secondSpot = point(-120, 20, 0)
    local function secondCollision(walker, firstMoveFailed, spot)
        local failed = beginRecovery("CharacterOverlap", partnerId, acceptCoop)
        if firstMoveFailed then
            fire("canceled", partnerId, RETRY, -1, "CharacterOverlap")
            expectNativeRetry(3)
        else
            finishRecovery(failed, partnerId, reposition, 3)
        end
        local before = #notices
        approach.conversationPoint = function(person, counterpart)
            assert(person == owner and counterpart == partner, "The same Zoi cannot stage a second recovery move")
            return spot
        end
        cancelNativeApproach(INVITE, acceptCoop, partnerId, nil, "FailedMoveOver", walker)
        clock = clock + 2
        tick()
        return before
    end

    noticeCount = secondCollision(ownerId, false, secondSpot)
    assert(#queued == 4 and queued[4].id == ownerId and queued[4].bag == RETRY
        and queued[4].destination == secondSpot and #pending == 0 and #notices == noticeCount,
        "After the first reposition succeeds, allow one reposition for the other blocked Zoi")
    clock = clock + 1
    tick()
    assert(#queued == 4 and #pending == 0, "The third native invitation waits for the second reposition")
    finishRecovery(owner, ownerId, secondSpot, 5)
    conversation(false)
    assert(#queued == 7 and queued[6].bag == WALK and queued[7].bag == WALK,
        "Both roles still finish the native acceptance dialogue after the two recovery moves")
    fire("failed", partnerId, WALK, -1)

    noticeCount = secondCollision(ownerId, false, secondSpot)
    finishRecovery(owner, ownerId, secondSpot, 5)
    cancelNativeApproach(INVITE, acceptCoop, partnerId, nil, "CharacterOverlap", partnerId)
    clock = clock + 2
    tick()
    assert(#queued == 5 and #pending == 0 and #notices == noticeCount + 1,
        "Once each Zoi has repositioned, native approach failures are final")

    for _, case in ipairs({
        {walker = partnerId, spot = secondSpot, expected = "The same Zoi cannot move twice"},
        {walker = ownerId, firstMoveFailed = true, spot = secondSpot,
            expected = "A failed first reposition cannot authorize a third invitation"},
        {walker = ownerId, expected = "A missing safe second point cannot authorize a third invitation"},
    }) do
        noticeCount = secondCollision(case.walker, case.firstMoveFailed, case.spot)
        assert(#queued == 3 and #pending == 0 and #notices == noticeCount + 1, case.expected)
    end

    for _, reason in ipairs({"FailedMoveOver", "User"}) do
        noticeCount = secondCollision(ownerId, false, secondSpot)
        fire("canceled", ownerId, RETRY, -1, reason)
        clock = clock + 3
        tick()
        assert(#queued == 4 and #pending == 0 and #notices == noticeCount + 1,
            "A failed or canceled second reposition cannot restart the invitation")
    end

    beginRecovery("FailedMoveOver", partnerId, acceptCoop)
    noticeCount = #notices
    fire("canceled", partnerId, RETRY, -1, "User")
    clock = clock + 3
    tick()
    assert(#queued == 2 and #pending == 0 and #notices == noticeCount + 1,
        "The player can cancel the recovery move without the invitation restarting")

    beginRecovery("CharacterOverlap", ownerId, acceptCoop)
    noticeCount = #notices
    nativePlayReasons[partnerId] = inzoi.EB1InteractionPlayReason.User
    fire("started", partnerId, "OtherInteraction", -1)
    nativePlayReasons[partnerId] = nil
    clock = clock + 3
    tick()
    assert(#queued == 2 and #pending == 0 and #notices == noticeCount + 1,
        "A new player action from either participant supersedes the recovery")

    beginRecovery("CharacterOverlap", partnerId, acceptCoop)
    noticeCount = #notices
    local actions = owner:GetComponent()
    actions.InteractionQueue = {{InteractionBagId = COOP_WALK, PlayReason = inzoi.EB1InteractionPlayReason.User}}
    fire("started", ownerId, COOP_WALK, -1)
    actions.InteractionQueue = {}
    clock = clock + 3
    tick()
    assert(#queued == 2 and #pending == 0 and #notices == noticeCount + 1,
        "A player Move Here using the native approach bag supersedes the recovery")

    queued = {}
    invite(partnerId, alternateBedId)
    noticeCount = #notices
    cancelNativeApproach(INVITE, acceptCoop, partnerId, nil, "User")
    clock = clock + 3
    tick()
    assert(#queued == 1 and #pending == 0 and #notices == noticeCount + 1,
        "A canceled native approach never falls back or queues a recovery move")

    approach.conversationPoint = nativeConversationPoint
    owner:MoveTo(point(0, 0, 0))
    partner:MoveTo(point(0, 0, 0))
end

queued = {}
invite(partnerId, bedId)
conversation(false)
fire("failed", partnerId, WALK, -1)
tick()
assert(#pending == 0 and #queued == 3 and notices[#notices] == "walk_failed")

queued = {}
invite(partnerId, bedId)
conversation(false)
local first, second = queued[2].destination, queued[3].destination
owner:MoveTo(point(first.X, first.Y, first.Z + 300))
partner:MoveTo(point(second.X, second.Y, second.Z + 90))
fire("finished", ownerId, WALK, -1)
fire("finished", partnerId, WALK, -1)
tick()
assert(#pending == 0 and notices[#notices] == "walk_failed", "Reject another floor")

queued = {}
invite(partnerId, bedId, "occupied")
assert(#queued == 0 and notices[#notices] == "furniture_unavailable")
invite(partnerId, bedId, nil, nil, nil, {valid = false, code = "furniture_unavailable"})
assert(#queued == 0 and notices[#notices] == "furniture_unavailable",
    "If the bed becomes occupied during the picker, reject it before queuing the invitation")
invite(partnerId, bedId, nil, "EnqueueConditionCheckFail")
assert(#queued == 0 and notices[#notices] == "not_eligible")

local ordinaryNotices = #notices
simulationRunning = false
selectFurniture(bedId)
tick()
assert(#pending == 0 and #queued == 0 and #notices == ordinaryNotices,
    "Pause must defer the session lookup as well as venue discovery")
simulationRunning = true
tick()
reply("get_version", {features = features(1)}, {{participants = {{id = tostring(ownerId)}}}})
assert(#pending == 0 and #queued == 0 and notices[#notices] == "session_already_running",
    "Reject a busy Zoi on resume before asking or opening a picker")
ordinaryNotices = #notices
simulationRunning = false
selectFurniture(bedId)
local pauseStart = clock
clock = clock + 600
tick()
assert(#pending == 0 and #queued == 0 and #notices == ordinaryNotices,
    "A paused invitation waits without timing out or starting")
simulationRunning = true
tick()
reply("get_version", {features = features(1)})
assert(pending[1].op == "find_furniture", "Resume the saved furniture selection")
reply("find_furniture", {furniture = {{furniture_id = tostring(bedId), profile = {kind = "bed.queen"}}}})
local pausedPicker = request("open_participant_picker")
simulationRunning = false
clientCallbacks.response({request_id = pausedPicker.key, ok = false, code = "game_paused", message = "Game paused"})
tick()
assert(#pending == 0 and #queued == 0 and #notices == ordinaryNotices)
simulationRunning = true
tick()
local resumedPicker = reply("open_participant_picker", {accepted = true})
assert(resumedPicker.key ~= pausedPicker.key, "Retry a raced picker request under a fresh ID")
clientCallbacks.event({name = "participant_picker_finished", request_id = pausedPicker.key, outcome = "cancelled"})
clientCallbacks.event({name = "participant_picker_finished", request_id = resumedPicker.key, outcome = "cancelled"})
assert(logs[#logs]:find("picker_cancelled"))
clock = pauseStart
invite(partnerId, bedId, nil, nil, true)

do
    local savedClock, noticesBefore, effectsBefore = clock, #notices, #markerEffects
    local actions = owner:GetComponent()
    local futureWork = {InteractionQueueId = 71, InteractionBagId = "Read"}
    simulationRunning = false
    local marker = assert(selectFurniture(bedId, true))
    actions.InteractionQueue[#actions.InteractionQueue + 1] = futureWork
    controlled = observerId
    owner:StartVenue(marker)
    clock = clock + 600
    tick()
    simulationRunning = true
    tick()
    assert(#pending == 0 and #queued == 0 and #markerEffects == effectsBefore + 1,
        "A non-controlled User marker promoted before its callback waits on the original Zoi")
    owner:CancelVenue(marker)
    tick()
    assert(#pending == 0 and #notices == noticesBefore and actions.InteractionQueue[1] == futureWork,
        "Canceling a deferred marker preserves later ordinary work and sends no SDK request")
    actions.InteractionQueue = {}

    controlled = ownerId
    marker = assert(selectFurniture(alternateBedId, true))
    owner:SetOrdinaryAction("Read", inzoi.EB1InteractionPlayReason.User)
    controlled = observerId
    owner:StartVenue(marker, "unlisted", function()
        tick()
        assert(#pending == 0, "Do not use the previous current action's User reason before native promotion")
    end)
    tick()
    callbacks["interaction.canceled"]({entity_id = entity(ownerId), target_entity_id = entity(alternateBedId),
        interaction_bag_id = QUEUED_FURNITURE, interaction_queue_id = marker.InteractionQueueId - 1,
        reason = inzoi.EB1InteractionCancelReason.User})
    clock = clock + 600
    tick()
    assert(#pending == 0, "Keep the original venue marker while its picker owner is not controlled")
    controlled = ownerId
    tick()
    controlled = observerId
    reply("get_version", {features = features(1)})
    local discovery = reply("find_furniture", {furniture = {
        {furniture_id = tostring(alternateBedId), profile = {kind = "bed.single"}, status = "available"}}})
    assert(discovery.args.origin_id == tostring(ownerId) and #pending == 0,
        "Preflight retains the same initiator and ignores a different marker's stale cancellation")
    clock = clock + 600
    tick()
    assert(#pending == 0 and #notices == noticesBefore, "Waiting for control does not consume the preflight deadline")
    controlled = ownerId
    tick()
    local raced = request("open_participant_picker")
    controlled = observerId
    clientCallbacks.response({request_id = raced.key, ok = false, code = "initiator_not_controlled"})
    tick()
    controlled = ownerId
    tick()
    local opened = reply("open_participant_picker", {accepted = true})
    assert(opened.key ~= raced.key, "A raced picker retry uses a new request ID")
    controlled = observerId
    tick()
    clientCallbacks.event({name = "participant_picker_finished", request_id = opened.key, outcome = "unavailable"})
    controlled = ownerId
    tick()
    local resumed = reply("open_participant_picker", {accepted = true})
    clientCallbacks.event({name = "participant_picker_finished", request_id = opened.key, outcome = "confirmed", participants = {tostring(controlled), tostring(partnerId)}})
    assert(#pending == 0 and #queued == 0, "A replaced picker's late selection cannot choose a partner")
    controlled = observerId
    clientCallbacks.event({name = "participant_picker_finished", request_id = resumed.key, outcome = "cancelled"})
    assert(#pending == 0 and #queued == 0 and #notices == noticesBefore,
        "Canceling the current picker while another Zoi is controlled releases the original marker")
    owner:SetOrdinaryAction()

    controlled = ownerId
    local floorPoint = point(120, 150, 0)
    marker = owner:ClickVenue(-1, floorPoint)
    controlled = observerId
    owner:StartVenue(marker)
    tick()
    assert(#pending == 0, "A ground invitation also waits for its original picker owner")
    controlled = ownerId
    tick()
    reply("get_version", {features = features(1)})
    local groundPicker = reply("open_participant_picker", {accepted = true})
    clientCallbacks.event({name = "participant_picker_finished", request_id = groundPicker.key, outcome = "cancelled"})
    assert(#pending == 0 and logs[#logs]:find("picker_cancelled"), "The deferred ground picker can be canceled normally")

    marker = owner:ClickVenue(bedId)
    marker.PlayReason = 8
    owner:SetOrdinaryAction("Read", inzoi.EB1InteractionPlayReason.User)
    controlled = observerId
    owner:StartVenue(marker, "unlisted", function() tick() end)
    tick()
    assert(#pending == 0, "A previous User action does not authorize a non-User marker")
    owner:CancelVenue(marker)
    owner:SetOrdinaryAction()
    controlled, clock = ownerId, savedClock
end

do
    local function preparePicker()
        selectFurniture(bedId)
        reply("get_version", {features = features(1)})
        reply("find_furniture", {furniture = {{furniture_id = tostring(bedId), profile = {kind = "bed.queen"}}}})
    end

    local function pick()
        local picker = reply("open_participant_picker", {accepted = true})
        assert(picker.args.candidate_ids[2] == tostring(partnerId))
        clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key,
            outcome = "confirmed", participants = {tostring(ownerId), tostring(partnerId)}})
        return picker
    end

    local function cancel()
        local picker = reply("open_participant_picker", {accepted = true})
        clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key, outcome = "cancelled"})
        return picker.args
    end

    -- Only partners who reach the score threshold belong in the roster.
    local beforeEmpty = #notices
    preparePicker()
    local distant = reply("open_participant_picker", {accepted = true})
    assert(distant.args.nearby and distant.args.self == "required")
    clientCallbacks.event({name = "participant_picker_finished", request_id = distant.key,
        outcome = "unavailable", code = "no_candidates"})
    assert(#pending == 0 and #queued == 0 and #notices == beforeEmpty + 1 and notices[#notices] == "no_eligible_partners",
        "No nearby selectable partner gives the usual empty-list notice")
    local previous = manager.GetAllEntities
    partner.testGhost = true
    local noticeCount = #notices
    preparePicker()
    assert(#pending == 0 and #queued == 0 and #notices == noticeCount + 1 and notices[#notices] == "no_eligible_partners",
        "A ghost alone cannot fill the second slot")
    manager.GetAllEntities = function(self, kind)
        if kind == inzoi.EB2EntityType.Character then return {owner, partner, observer} end
        return previous(self, kind)
    end
    preparePicker()
    local mixed = cancel()
    assert(#mixed.candidate_ids == 3 and mixed.disabled[tostring(partnerId)] and not mixed.disabled[tostring(observerId)],
        "A qualifying ghost stays visible but disabled beside a selectable partner")
    partner.testGhost, manager.GetAllEntities = nil, previous

    -- Manual venue entry is independent of events, even when a new one
    -- starts while choosing a partner. Neither Zoi must leave a group.
    local duty = {CurrentState = 3, EventDtId = "CompanyEvent_JobPromotion"}
    local date = {CurrentState = 3, EventDtId = "Date", SiteEventId = {CityId = "TestCity", Value = 71}}
    local events, reads = {}, 0
    inzoi.EB1SiteEventState = {Playing = 3, Closing = 4}
    manager.GetCurrentSiteEvent = function(_, member)
        reads = reads + 1
        return events[member.Value]
    end
    for _, case in ipairs({{owner=duty}, {partner=duty}, {owner=date, partner=date}, {changed=true}}) do
        local before = #notices
        events[ownerId], events[partnerId] = case.owner, case.partner
        gameplayGroups[ownerId], gameplayGroups[partnerId] = 42, 47
        preparePicker()
        if case.changed then
            events[partnerId] = duty
            gameplayGroups[partnerId] = 48
        end
        pick()
        reply("get_definitions", {actions = {
            handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"},
        }})
        local check = reply("validate_start", {valid = true})
        assert(not check.args.expected_group_id and #queued == 1 and queued[1].bag == INVITE
            and queued[1].target == partnerId and #pending == 0 and #notices == before,
            "A player can invite the selected partner regardless of either Zoi's event or group")
        tick()
        historyRow(check.key, "picker_result", "selected=" .. partnerId)
        conversation(true)
        assert(gameplayGroups[ownerId] == 42 and gameplayGroups[partnerId] == (case.changed and 48 or 47))
        queued = {}
    end
    assert(reads == 0, "Manual preflight and a refusal have no reason to query event policy")
    manager.GetCurrentSiteEvent, gameplayGroups[partnerId] = nil, nil

    gameplayGroups[ownerId] = 42
    preparePicker()
    assert(cancel().self == "required" and #pending == 0 and #queued == 0,
        "An ordinary gameplay group does not prevent browsing partners")
    assert(gameplayGroups[ownerId] == 42, "Opening an invitation must leave the gameplay group intact")
    gameplayGroups[ownerId] = nil

    for _, replyCase in ipairs({{"picker_busy", "picker_busy"}, {"invalid_request", "picker_unavailable"}}) do
        preparePicker()
        local picker = request("open_participant_picker")
        clientCallbacks.response({request_id = picker.key, ok = false, code = replyCase[1]})
        assert(#pending == 0 and #queued == 0 and notices[#notices] == replyCase[2],
            "Distinguish an open participant picker from an unexpected failure")
    end

    for _, finishCase in ipairs({{false, "picker_unavailable"}, {42, "picker_unavailable"}}) do
        preparePicker()
        local picker = reply("open_participant_picker", {accepted = true})
        gameplayGroups[ownerId] = finishCase[1] or nil
        clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key, outcome = "unavailable"})
        assert(#pending == 0 and #queued == 0 and notices[#notices] == finishCase[2],
            "A picker failure does not ask the player to leave a group")
        gameplayGroups[ownerId] = nil
    end

    invite(partnerId, bedId, nil, nil, true)
    assert(logs[#logs]:find("picker_cancelled"), "Retry after a picker failure must open normally")
end

do
    selectFurniture(bedId)
    local offline = request("get_version")
    clientCallbacks.response({request_id = offline.key, ok = false, code = "transport_timeout",
        message = "UntrustedDetail"})
    tick()
    historyRow(offline.key, "api_reply", "code=transport_timeout")
    historyRow(offline.key, "failed", "last_step=features")
    assert(not historyFile:find("UntrustedDetail"), "Only save classified API errors")
end
for _, missing in ipairs({"autonomous_auto_speed_minimum", "shared_interaction_menu", "preserve_groups_by_default", "participant_picker", "participant_picker_proximity"}) do
    local noticeCountBeforeOldHost = #notices
    selectFurniture(bedId)
    local outdated = reply("get_version", {features = features(1, missing), runtime_build = "test.previous"})
    tick()
    historyRow(outdated.key, "api_reply", "framework_build=test.previous")
    historyRow(outdated.key, "failed", "reason=Missing_SceneZOI_feature_" .. missing)
    assert(#pending == 0 and #queued == 0 and #notices == noticeCountBeforeOldHost + 1
        and notices[#notices] == "update_scenezoi", "A host missing " .. missing .. " needs an update")
end
invite(partnerId, bedId, nil, nil, true)

selectFurniture(bedId)
reply("get_version", {features = features(1)})
reply("find_furniture", {furniture = {{furniture_id = tostring(bedId), profile = {kind = "bed.queen"}}}})
local lostPicker = reply("open_participant_picker", {accepted = true})
clock = clock + 60
tick()
selectFurniture(bedId)
assert(#pending == 0 and notices[#notices] == "picker_busy", "A repeated request must leave the existing picker open")
clock = clock + 241
tick()
assert(notices[#notices] == "timeout", "Recover a picker without a completion event")
assert(request("cancel_participant_picker").args.picker_request_id == lostPicker.key)
clientCallbacks.event({name = "participant_picker_finished", request_id = lostPicker.key,
    outcome = "confirmed", participants = {tostring(controlled), tostring(partnerId)}})
assert(#pending == 0, "Ignore a selection for an expired invitation")
invite(partnerId, bedId, nil, nil, true)

line("Invitation checks passed: dynamic pair and venue, refusal, wall side, both arrivals, cleanup, cancellation, wrong floor, occupied bed and native enqueue refusal.")

local profile = {
    kind = "sofa.pair",
    sitting_spots = {
        {id = "a", offset_cm = {x = -30, y = -100, z = 0}, yaw_degrees = 0},
        {id = "b", offset_cm = {x = 30, y = -100, z = 0}, yaw_degrees = 0},
        {id = "c", offset_cm = {x = -100, y = -45, z = 0}, yaw_degrees = -90},
        {id = "d", offset_cm = {x = -100, y = 35, z = 0}, yaw_degrees = -90},
    },
}
local function sofaRow(isSide, available, furniture)
    return {furniture_id = tostring(furniture or sofaId), furniture_pair_id = isSide and "side" or "front",
        sitting_spots = isSide and {"c", "d"} or {"a", "b"}, profile = profile, available = available,
        status = available and "available" or "occupied"}
end
local function sofaInvite(available)
    queued = {}
    selectFurniture(sofaId)
    reply("get_version", {features = setmetatable({}, {__index = function() return 1 end})})
    local discovery = reply("find_furniture", {furniture = {sofaRow(false, false), sofaRow(true, false)}})
    assert(discovery.args.furniture_id == tostring(sofaId), "Inspect only the selected sofa before the picker")
    local picker = reply("open_participant_picker", {accepted = true})
    clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key,
        outcome = "confirmed", participants = {tostring(controlled), tostring(partnerId)}})
    local search = reply("find_furniture", {furniture = {
        sofaRow(false, true, sofaId + 1), sofaRow(false, false), sofaRow(true, available),
    }})
    assert(search.args.participants[1] == tostring(ownerId) and search.args.participants[2] == tostring(partnerId))
    assert(search.args.furniture_id == tostring(sofaId), "Recheck that sofa for the chosen pair")
    if not available then return end
    reply("get_definitions", {actions = {
        handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"},
        vaginal_sex = {sexual_activity = "coital", content_rating = "EXPLICIT"},
    }})
    local preflight = reply("validate_start", {valid = true, furniture_pair_id = "side"})
    assert(preflight.args.furniture_id == tostring(sofaId) and preflight.args.furniture_pair_id == "side")
    assert(preflight.args.check_start_distance == false and #queued == 1)
end
local function arriveAtSofa()
    conversation(false)
    assert(#queued == 3 and queued[2].bag == WALK and queued[3].bag == WALK)
    local first, second = queued[2].destination, queued[3].destination
    -- Yaw 90 + pair yaw -90 faces +Y, and the pair lies 100 cm behind the
    -- object origin along world Y. The other arm would get different points.
    assert(math.abs(first.Y - 490) < .01 and math.abs(second.Y - 490) < .01)
    assert(math.abs((first.X + second.X) / 2 - 905) < .01 and math.abs(first.X - second.X) == 110)
    owner:MoveTo(point(first.X, first.Y, first.Z + 90))
    fire("finished", ownerId, WALK, -1)
    tick()
    assert(#pending == 0)
    partner:MoveTo(point(second.X, second.Y, second.Z + 90))
    fire("finished", partnerId, WALK, -1)
    tick()
end

sofaInvite(false)
assert(#pending == 0 and #queued == 0 and notices[#notices] == "sofa_unavailable")
sofaInvite(true)
conversation(true)
assert(#pending == 0 and #queued == 1 and logs[#logs]:find("refused"))
sofaInvite(true)
arriveAtSofa()
local blocked = reply("validate_start", {valid = false, code = "furniture_unavailable"})
assert(blocked.args.furniture_pair_id == "side" and blocked.args.check_start_distance == nil)
assert(#pending == 0 and notices[#notices] == "sofa_unavailable", "An alternate pair must never replace the chosen pair on arrival")
sofaInvite(true)
arriveAtSofa()
reply("validate_start", {valid = true, furniture_pair_id = "front"})
assert(#pending == 0 and notices[#notices] == "sofa_unavailable")
sofaInvite(true)
arriveAtSofa()
sofaLocation = point(900, 520, 0)
reply("validate_start", {valid = true, furniture_pair_id = "side"})
assert(#pending == 0 and notices[#notices] == "sofa_unavailable")
sofaLocation = point(900, 500, 0)
sofaInvite(true)
arriveAtSofa()
local sofaArrival = reply("validate_start", {valid = true, furniture_pair_id = "side", scene_id = "hzoi.sofa",
    bindings = {male = tostring(ownerId), female = tostring(partnerId)}})
assert(sofaArrival.args.furniture_pair_id == "side")
confirmPrivacy()
local sofaStart = reply("start_autonomous_scene", {accepted = true, stages = 4})
assert(sofaStart.args.furniture_id == tostring(sofaId) and sofaStart.args.furniture_pair_id == "side")
assert(sofaStart.args.scene_id == "hzoi.sofa")
assert(sofaStart.args.reservation == nil and sofaStart.args.sitting_spots == nil)
-- Recover a missed SceneZOI start and end event through the original request.
clock = clock + 9
tick()
local query = reply("get_request_status", {phase = "ended", session_id = "sofa"})
assert(query.args.request_id == sofaStart.key)
local recovered = reply("get_session_result", {result = snapshot(sofaStart, "sofa", "ended", {
    result_facts = ordinaryEnd, task_state = taskCounts(1, 1), plan = {outcome = "goals_met"},
})})
assert(recovered.args.session_id == "sofa" and logs[#logs]:find("session_ended"))
assert(#completions == 4 and #outcomes == 2 and outcomes[2].record.furniture_pair == "side")
line("Sofa invitations passed: actual roster, exact pair across start checks, occupied or moved sofa, refusal, rotated corner sofa approach and cleanup.")


do
    local function showerInvite(status)
        queued = {}
        selectFurniture(showerId)
        reply("get_version", {features = features()})
        local discovery = reply("find_furniture", {furniture = {
            {furniture_id = tostring(bedId), profile = {kind = "bed.queen"}, status = "available"},
            {furniture_id = tostring(showerId), profile = {kind = "shower.booth"}, status = status},
        }})
        assert(discovery.args.furniture_id == tostring(showerId) and discovery.args.include_unavailable)
        if status == "occupied" then return end
        local picker = reply("open_participant_picker", {accepted = true})
        clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key,
            outcome = "confirmed", participants = {tostring(ownerId), tostring(partnerId)}})
        reply("get_definitions", {actions = {
            handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"},
            vaginal_sex = {sexual_activity = "coital", content_rating = "EXPLICIT"},
        }})
        local preflight = reply("validate_start", {valid = true})
        assert(preflight.args.furniture_id == tostring(showerId) and not preflight.args.furniture_pair_id)
        assert(preflight.args.check_start_distance == false and #queued == 1)
        conversation(false)
    end

    showerInvite("occupied")
    assert(#pending == 0 and #queued == 0 and notices[#notices] == "shower_unavailable",
        "An occupied booth rejects before opening the picker")
    walkable = function() return false end
    showerInvite("available")
    assert(#pending == 0 and #queued == 1 and notices[#notices] == "shower_walk_failed")
    walkable = function() return true end

    local entrance = {ComponentName = "Custom", SlotName = "Door"}
    bedSlots = {
        SlotStateInfos = {{ComponentName = "Custom", SlotName = "Water"}, entrance},
        FindSlotStateInfoBySlotParam = function(_, kind, param)
            assert(kind == inzoi.EB1SlotType.Interaction)
            if param.SlotName == "Door" then return entrance end
        end,
        GetSlotLocationBySlotStateInfo = function(_, state)
            assert(state == entrance, "Never route to a shower effect slot")
            return true, point(390, 300, 0)
        end,
    }
    showerInvite("available")
    assert(#queued == 3 and queued[2].bag == WALK and queued[3].bag == WALK)
    local first, second = queued[2].destination, queued[3].destination
    assert(first.X == 390 and second.X == 390 and math.abs(first.Y - second.Y) == 110)
    owner:MoveTo(point(first.X, first.Y, first.Z + 90))
    fire("finished", ownerId, WALK, -1)
    partner:MoveTo(point(second.X, second.Y, second.Z + 90))
    fire("finished", partnerId, WALK, -1)
    tick()
    local arrival = reply("validate_start", {valid = true, scene_id = "hzoi.shower",
        bindings = {male = tostring(ownerId), female = tostring(partnerId)}})
    assert(arrival.args.furniture_id == tostring(showerId) and arrival.args.check_start_distance == nil)
    confirmPrivacy()
    local start = reply("start_autonomous_scene", {accepted = true, stages = 4})
    assert(start.args.furniture_id == tostring(showerId) and not start.args.furniture_pair_id
        and start.args.scene_id == "hzoi.shower")
    clientCallbacks.event({name = "session_start_failed", addon_id = "hzoi.gameplay",
        request_id = start.key, code = "furniture_unavailable"})
    assert(#pending == 0 and notices[#notices] == "shower_unavailable",
        "An occupied booth at start must never redirect a manual invitation")
    bedSlots = nil
    line("Shower invitations passed: occupied booth, blocked walk, native entrance, exact booth through start.")
end

local clickedFloor = point(900, 650, 340)
local standing = {valid = true, scene_id = "hzoi.standing", anchor_participant_id = tostring(ownerId),
    bindings = {lead = tostring(ownerId), second = tostring(partnerId)}}

local function selectGround(inQueue)
    queued = {}
    local selector = controlled == ownerId and owner or partner
    local marker = selector:ClickVenue(-1, clickedFloor)
    selector:StartVenue(marker, inQueue)
    tick()
end

local function groundInvite()
    selectGround(controlled == ownerId)
    reply("get_version", {features = features()})
    local picker = reply("open_participant_picker", {accepted = true})
    clientCallbacks.event({name = "participant_picker_finished", request_id = picker.key,
        outcome = "confirmed", participants = {tostring(controlled), tostring(controlled == ownerId and partnerId or ownerId)}})
    reply("get_definitions", {actions = {
        handjob = {sexual_activity = "non_penetrative", content_rating = "EXPLICIT"},
        vaginal_sex = {sexual_activity = "coital", content_rating = "EXPLICIT"},
    }})
    local preflight = reply("validate_start", standing)
    assert(not preflight.args.furniture_id and not preflight.args.furniture_pair_id)
    assert(#queued == 1 and queued[1].bag == INVITE)
end

-- Keep the original floor, sidestep a blocked direction, and preserve the
-- animated Zoi's anchor even when the other participant controls the picker.
local function arriveAtGround(wrongFloor)
    controlled = partnerId
    owner:MoveTo(point(900, 800, 430))
    partner:MoveTo(point(1100, 650, 430))
    groundInvite()
    walkable = function(p) return p.X <= clickedFloor.X and p.Z == clickedFloor.Z end
    conversation(false)
    assert(#queued == 3 and queued[2].id == partnerId and queued[3].id == ownerId)
    assert(queued[2].bag == WALK and queued[3].bag == WALK)
    local second, anchor = queued[2].destination, queued[3].destination
    assert(anchor.X == clickedFloor.X and anchor.Y == clickedFloor.Y and anchor.Z == clickedFloor.Z)
    assert(second.X <= anchor.X and second.Z == anchor.Z)
    assert(math.abs((anchor.X - second.X)^2 + (anchor.Y - second.Y)^2 - 150^2) < .01)
    partner:MoveTo(point(second.X, second.Y, second.Z + 90))
    fire("finished", partnerId, WALK, -1)
    tick()
    assert(#pending == 0, "A ground scene must wait for both walk actions")
    owner:MoveTo(point(anchor.X, anchor.Y, anchor.Z + (wrongFloor and 300 or 90)))
    fire("finished", ownerId, WALK, -1)
    tick()
    walkable = function() return true end
    return anchor
end

walkable = function() return false end
selectGround(true)
assert(#pending == 0 and #queued == 0 and notices[#notices] == "ground_unavailable")

-- An unrelated current action can have a point of its own. Never use it
-- when neither the ground queue row nor the active ground action exists.
local clickComponent = owner:GetComponent()
clickComponent.InteractionQueue = {}
local missingPoint = owner:ClickVenue(-1)
owner:StartVenue(missingPoint)
tick()
assert(#pending == 0 and #queued == 0 and notices[#notices] == "ground_click_missing")
walkable = function() return true end
groundInvite()
conversation(true)
assert(#queued == 1 and #pending == 0 and logs[#logs]:find("refused"))

groundInvite()
walkable = function(p) return p.X == clickedFloor.X and p.Y == clickedFloor.Y end
conversation(false)
assert(#queued == 1 and #pending == 0 and notices[#notices] == "ground_walk_failed")
walkable = function() return true end

arriveAtGround(true)
assert(#pending == 0 and notices[#notices] == "ground_walk_failed")
local anchor = arriveAtGround(false)
owner:MoveTo(point(anchor.X + 90, anchor.Y, anchor.Z + 90))
reply("validate_start", standing)
assert(#pending == 0 and notices[#notices] == "ground_walk_failed")
arriveAtGround(false)
walkable = function(p) return p.X ~= clickedFloor.X or p.Y ~= clickedFloor.Y end
reply("validate_start", standing)
assert(#pending == 0 and notices[#notices] == "ground_walk_failed")
walkable = function() return true end

arriveAtGround(false)
local arrivalCheck = reply("validate_start", standing)
assert(arrivalCheck.args.check_start_distance == nil)
assert(arrivalCheck.args.scene_id == standing.scene_id and arrivalCheck.args.bindings == standing.bindings)
confirmPrivacy()
local groundStart = reply("start_autonomous_scene", {accepted = true})
assert(groundStart.args.scene_id == standing.scene_id and groundStart.args.bindings == standing.bindings)
assert(not groundStart.args.furniture_id and not groundStart.args.furniture_pair_id)
assert(groundStart.args.context["hzoi.gameplay"].invitation_origin == "player")
clientCallbacks.event(snapshot(groundStart, "ground", "playing", {name = "session_started"}))
reportWitnessStop("ground", groundStart, false)
clock = clock + 9
tick()
local current = request("get_session")
assert(current.args.session_id == "ground")
clientCallbacks.response({request_id = current.key, ok = false, code = "session_not_found"})
reply("get_session_result", {result = snapshot(groundStart, "ground", "ended", {
    plan = {goals = {
        {participant_id = tostring(ownerId), task_id = "excitement", completed = 1},
        {participant_id = tostring(partnerId), task_id = "excitement", completed = 0},
    }},
    result_facts = {cleanup_complete = false, cleanup_code = "restore_timeout", stop_reason = "ok",
        stop_origin = ordinaryEnd.stop_origin},
})})
assert(logs[#logs]:find("session_ended") and #completions == 5 and #outcomes == 2)
line("Ground invitations passed: native click handoff, both answers, separate destinations, blocked ground, wrong floor, departure and revalidation.")

arriveAtGround(false)
reply("validate_start", standing)
scores[ownerId].Romance = 29
local refusalBefore, outcomeBefore = #refusalEffects, #resultEffects
local noticesBefore = #notices
local refusedSightline = {
    id = tostring(observerId),
    visible_target = tostring(ownerId),
    observer_eye = {x = 162463, y = -72964, z = 3390},
    target_point = {x = 162077, y = -72511, z = 3390},
}
local deniedQuery = assert(table.remove(privacyQueries, 1))
privacyReply(deniedQuery, {refusedSightline})
local denial = json.decode(assert(logs[#logs - 1]:match("arrival_privacy_denied (%b{})")))
assert(denial.witness == refusedSightline.id and denial.reason == "observer_not_qualified")
assert(denial.check.visible_target == refusedSightline.visible_target and denial.check.observer_eye.x == 162463
    and denial.check.target_point.y == -72511 and denial.check.scores[tostring(ownerId)].romance == 29)
assert(#pending == 0 and #notices == noticesBefore + 1 and notices[#notices] == "arrival_privacy_denied",
    "One privacy toast ends the attempt before SceneZOI starts")
assert(#speech == 0, "Save walk-in dialogue for an active encounter")
assert(#refusalEffects == refusalBefore and #resultEffects == outcomeBefore, "Keep relationships unchanged")
tick()
do
    local detailed = historyRow(deniedQuery.token, "arrival_privacy_denied", "witness=" .. observerId)
    assert(detailed:find("visible_target=" .. ownerId) and detailed:find("observer_eye=")
        and detailed:find("x=162463") and detailed:find("y=%-72511") and detailed:find("romance=29"))
    historyRow(deniedQuery.token, "notice_requested", "code=arrival_privacy_denied")
end

for _, other in ipairs({ownerId, observerId}) do
    arriveAtGround(false)
    reply("validate_start", standing)
    local query = assert(table.remove(privacyQueries, 1))
    assert(query.testCarrier == partnerId, "The initiator is controlled when the trace is requested")
    controlled = other
    local noticesBefore = #notices
    privacyReply(query, {{id = tostring(observerId)}})
    assert(logs[#logs - 1]:find("arrival_privacy_denied", 1, true) and #pending == 0 and #notices == noticesBefore,
        "A privacy denial still cancels silently while the invited partner or a bystander is controlled")
    tick()
    historyRow(query.token, "arrival_privacy_denied", "witness=" .. observerId)
    historyRow(query.token, "failed")
    historyRow(query.token, "notice_suppressed")
end

arriveAtGround(false)
reply("validate_start", standing)
for revision = 1, 3 do
    local missingProof = assert(table.remove(privacyQueries, 1))
    assert(missingProof.revision == revision)
    clock = clock + 2
    tick()
    privacyReply(missingProof, {})
    assert(#pending == 0, "An expired sight reply cannot start the encounter")
    if revision < 3 then clock = clock + 1; tick() end
end
assert(#privacyQueries == 0 and #speech == 0 and notices[#notices] == "failed",
    "Unresolved sight proof uses the technical failure toast")

arriveAtGround(false)
reply("validate_start", standing)
confirmPrivacy()
local startFailed = reply("start_autonomous_scene", {accepted = true})
clientCallbacks.event({name = "session_start_failed", request_id = startFailed.key, addon_id = "hzoi.gameplay",
    code = "start_failed", message = "Start bridge timed out"})
assert(notices[#notices] == "start_failed" and #completions == 5 and #outcomes == 2)
tick()
historyRow(startFailed.key, "start_accepted")
historyRow(startFailed.key, "session_start_failed", "detail=bridge_timeout")
historyRow(startFailed.key, "failed", "playback=false")
historyRow(startFailed.key, "notice_requested", "code=start_failed")

arriveAtGround(false)
reply("validate_start", standing)
confirmPrivacy()
local timedOut = reply("start_autonomous_scene", {accepted = true})
clock = clock + 60
tick()
local cancelCall = reply("cancel_start", {accepted = true})
assert(cancelCall.args.start_request_id == timedOut.key)
reply("get_request_status", {phase = "failed", code = "start_failed"})
assert(notices[#notices] == "timeout", "Confirm cancellation before dropping the owned start")
tick()
historyRow(timedOut.key, "start_accepted")
historyRow(timedOut.key, "start_cancel_requested")
historyRow(timedOut.key, "start_cancel_reply")
historyRow(timedOut.key, "failed", "phase=starting")

arriveAtGround(false)
reply("validate_start", standing)
confirmPrivacy()
local interrupted = reply("start_autonomous_scene", {accepted = true})
clientCallbacks.event(snapshot(interrupted, "interrupted", "playing", {name = "session_started"}))
clientCallbacks.event(snapshot(interrupted, "interrupted", "ended", {name = "session_ended",
    result_facts = {stop_reason = "runtime_error", cleanup_code = "runtime_error", cleanup_complete = true},
    task_state = taskCounts(0, 1)}))
assert(#completions == 6 and #outcomes == 2, "An interruption preserves confirmed completions")
tick()
historyRow(interrupted.key, "session_ended", "reason=runtime_error")
historyRow(interrupted.key, "session_ended", "playback=true")

arriveAtGround(false)
reply("validate_start", standing)
confirmPrivacy()
local missing = reply("start_autonomous_scene", {accepted = true})
clientCallbacks.event(snapshot(missing, "missing", "playing", {name = "session_started"}))
local witness = require("EncounterWitness")
local previousWitnessTick = witness.tick
witness.tick = function(record)
    record.witnessPolicy = {incidents = {{
        session_id = record.session_id, witness_id = tostring(observerId),
        cheater_id = tostring(ownerId), other_participant_id = tostring(partnerId),
    }}}
end
clock = clock + 9
tick()
witness.tick = previousWitnessTick
current = request("get_session")
clientCallbacks.response({request_id = current.key, ok = false, code = "session_not_found"})
reply("get_session_result", {result = require("SceneZOIAddon.Json").null})
assert(logs[#logs]:find("No verified ended result") and #completions == 6 and #outcomes == 2)
local terminalFailure = json.decode(assert(logs[#logs]:match("^%[HZoiGameplay%] failed (.+)$")))
assert(#terminalFailure.witness_incidents == 1
    and terminalFailure.witness_incidents[1].witness_id == tostring(observerId)
    and terminalFailure.witness_incidents[1].cheater_id == tostring(ownerId)
    and terminalFailure.witness_incidents[1].session_id == "missing",
    "Retain verified incidents when the terminal result cannot be recovered")
assert(#resultEffects == 2, "Ineligible outcomes never reach the relationship bonus")

line("Encounter results passed: request and roster matching, deduplication, lost notifications, cleanup, and unknown outcomes.")

local function recoveryAction(who, bag, reason)
    local actions = who:GetComponent()
    who:SetOrdinaryAction(bag, reason)
    actions.InteractionQueue = {}
end

local function prepareOverlap()
    controlled, queued = ownerId, {}
    owner:MoveTo(point(0, 0, 0))
    partner:MoveTo(point(0, 0, 0))
    recoveryAction(owner)
    recoveryAction(partner)
    local key = invite(partnerId, bedId)
    conversation(false)
    assert(#queued == 3 and #pending == 0)
    return queued[2].destination, queued[3].destination, key
end

local function finishWalk(who, id, position, bag)
    who:MoveTo(point(position.X, position.Y, position.Z + 90))
    fire("finished", id, bag or WALK, -1)
end

do
    local WAIT = "HZoiGameplay_WaitForPartner"
    local function arriveFirst(who, id, destination)
        finishWalk(who, id, destination)
        tick()
        local actions = who:GetComponent()
        assert(#actions.InteractionQueue == 1 and #pending == 0)
        local row = actions.InteractionQueue[1]
        assert(row.InteractionBagId == WAIT)
        return actions, row
    end

    local first, second, key = prepareOverlap()
    local actions, row = arriveFirst(owner, ownerId, first)
    owner:StartVenue(row)
    clock = clock + 8
    tick()
    assert(actions:GetCurrentInteractionBagId() == WAIT and #actions.InteractionQueue == 0 and #pending == 0)
    finishWalk(partner, partnerId, second)
    tick()
    assert(actions:GetCurrentInteractionQueueId() == -1 and #actions.InteractionQueue == 0)
    historyRow(key, "partner_wait_queued", "participant=" .. ownerId)
    historyRow(key, "partner_wait_released", "result=finished")
    reply("validate_start", {valid = false, code = "furniture_unavailable"})

    first, second, key = prepareOverlap()
    actions, row = arriveFirst(partner, partnerId, second)
    partner:StartVenue(row)
    local before = #notices
    partner:CancelVenue(row)
    tick()
    assert(#notices == before + 1 and notices[#notices] == "walk_cancelled" and #pending == 0)
    assert(actions:GetCurrentInteractionQueueId() == -1 and #actions.InteractionQueue == 0)

    first, second, key = prepareOverlap()
    actions, row = arriveFirst(owner, ownerId, first)
    owner:StartVenue(row)
    before = #notices
    owner:CancelVenue(row, "Clear")
    finishWalk(partner, partnerId, second)
    tick()
    assert(#notices == before + 1 and notices[#notices] == "walk_cancelled" and #pending == 0,
        "Clearing an active wait must prevent a late arrival from starting the encounter")
    assert(actions:GetCurrentInteractionQueueId() == -1 and #actions.InteractionQueue == 0)

    first, second, key = prepareOverlap()
    actions, row = arriveFirst(owner, ownerId, first)
    owner:StartVenue(row)
    local command = {InteractionBagId = "ClickMove_Self", InteractionQueueId = 901, PlayReason = "User"}
    actions.InteractionQueue[1] = command
    before = #notices
    tick()
    assert(#notices == before + 1 and notices[#notices] == "walk_cancelled" and #pending == 0)
    assert(actions:GetCurrentInteractionQueueId() == -1 and #actions.InteractionQueue == 1
        and actions.InteractionQueue[1] == command, "A player command must survive wait cleanup")

    first, second, key = prepareOverlap()
    actions.InteractionQueue[1] = command
    finishWalk(owner, ownerId, first)
    tick()
    historyRow(key, "partner_wait_skipped", "reason=queued")
    assert(#actions.InteractionQueue == 1 and actions.InteractionQueue[1] == command)
    clock = clock + 61
    tick()
    assert(#actions.InteractionQueue == 1 and actions.InteractionQueue[1] == command)

    first, second, key = prepareOverlap()
    queueResult = "Busy"
    finishWalk(owner, ownerId, first)
    tick()
    queueResult = "Success"
    historyRow(key, "partner_wait_skipped", "reason=Busy")
    finishWalk(partner, partnerId, second)
    tick()
    reply("validate_start", {valid = false, code = "furniture_unavailable"})

    first, second, key = prepareOverlap()
    actions, row = arriveFirst(partner, partnerId, second)
    callbacks["interaction.canceled"]({entity_id = entity(partnerId), interaction_bag_id = WAIT,
        interaction_queue_id = row.InteractionQueueId - 1, reason = "Clear"})
    finishWalk(owner, ownerId, first)
    tick()
    historyRow(key, "partner_wait_released", "result=withdrawn")
    assert(#actions.InteractionQueue == 0, "Withdraw the queued wait even if it never started")
    reply("validate_start", {valid = false, code = "furniture_unavailable"})

    first, second, key = prepareOverlap()
    actions = arriveFirst(owner, ownerId, first)
    clock = clock + 61
    tick()
    assert(#actions.InteractionQueue == 0 and #pending == 0)
    historyRow(key, "partner_wait_released", "result=withdrawn")

    first, second, key = prepareOverlap()
    finishWalk(owner, ownerId, first)
    finishWalk(partner, partnerId, second)
    tick()
    assert(#owner:GetComponent().InteractionQueue == 0 and #partner:GetComponent().InteractionQueue == 0)
    reply("validate_start", {valid = false, code = "furniture_unavailable"})
    line("Arrival waits passed: either Zoi, release, player cancel, new command, timeout, simultaneous arrival.")
end

do
    local social = "social_event_interrupted"
    local function expectOne(before)
        tick()
        assert(#notices == before + 1 and notices[#notices] == social and #pending == 0,
            "A social event interrupts the player invitation once, without retrying or starting playback")
    end
    local before = #notices
    controlled, queued = ownerId, {}
    local marker = assert(selectFurniture(bedId, true))
    owner:CancelVenue(marker, 69)
    expectOne(before)
    before = #notices
    marker = assert(selectFurniture(bedId))
    callbacks["interaction.canceled"]({entity_id = entity(ownerId), interaction_bag_id = marker.InteractionBagId,
        interaction_queue_id = marker.InteractionQueueId, reason = "User",
        Reason = setmetatable({}, {__tostring = function() return "SocialEventAction" end})})
    owner:CancelVenue(marker) -- Late callback after the original cancellation.
    local stale = reply("get_version", {features = features(1)})
    expectOne(before)
    historyRow(stale.key, "invitation_entry", "reason=SocialEventAction")
    historyRow(stale.key, social, "bag=" .. QUEUED_FURNITURE)

    before = #notices
    invite(partnerId, bedId)
    fire("started", ownerId, INVITE, partnerId)
    fire("canceled", ownerId, INVITE, partnerId, "SocialEventAction")
    expectOne(before)

    before, queued = #notices, {}
    invite(partnerId, bedId)
    fire("started", ownerId, INVITE, partnerId)
    fire("finished", ownerId, INVITE, partnerId)
    fire("started", partnerId, dialogue .. "_Feedback", ownerId)
    fire("canceled", partnerId, dialogue .. "_Feedback", ownerId, nil, 69)
    expectOne(before)

    -- The report showed the partner's scheduler-owned approach canceled,
    -- then a CoopCanceled echo for the initiator. Neither is a refusal.
    before, queued = #notices, {}
    local key = invite(partnerId, bedId)
    local refusals = #refusalEffects
    manager.GetCurrentSiteEvent = function(_, member)
        assert(member.Value == partnerId)
        return {SiteEventId = {CityId = "TestCity", Value = 71}, EventDtId = "TestEvent",
            EventType = 1, CurrentState = 3, CustomEventName = "PrivateTitle"}
    end
    cancelNativeApproach(INVITE, acceptCoop, partnerId, false, "SocialEventAction")
    clock = clock + 15
    expectOne(before)
    assert(#refusalEffects == refusals and #queued == 1)
    local row = historyRow(key, social, "participant=" .. partnerId)
    assert(row:find("bag=ClickMove_Self") and row:find("reason=SocialEventAction")
        and row:find("site_event_lookup=present") and row:find("site_event_id=71") and row:find("site_event_city=TestCity")
        and row:find("site_event_dt=TestEvent") and row:find("site_event_type=1") and row:find("site_event_state=3"))
    assert(not historyFile:find("PrivateTitle"))
    manager.GetCurrentSiteEvent = function() return nil end

    -- ClickMove_Self is also Move Here. A reused bag and even a repeated
    -- scheduler cannot transfer ownership to a different queue item.
    local function beginApproach(rowId, startId)
        queued = {}
        local requestKey = invite(partnerId, bedId)
        fire("started", ownerId, INVITE, partnerId)
        fire("finished", ownerId, INVITE, partnerId)
        local coop = {OriginInteractionBagId = INVITE, HostId = entity(ownerId), MainTargetId = entity(partnerId),
            GetEntityId = function() return entity(501) end}
        nativeSchedulers = {coop}
        local actions = partner:GetComponent()
        actions.InteractionQueue = {{InteractionBagId = COOP_WALK, InteractionQueueId = rowId, CoopSchedulerId = entity(501)}}
        if rowId then
            fire("started", partnerId, COOP_WALK, -1, nil, nil, 902)
            assert(not coop.bSuppressNextCancelToast, "A stale start cannot claim the queued approach")
        end
        fire("started", partnerId, COOP_WALK, -1, nil, nil, startId)
        assert(coop.bSuppressNextCancelToast)
        actions.InteractionQueue[1].InteractionQueueId = 902
        fire("started", partnerId, COOP_WALK, -1, nil, nil, 902)
        actions.InteractionQueue = {}
        nativeSchedulers = {}
        return requestKey
    end
    for _, case in ipairs({{row=901}, {start=901, terminal=901}, {row=901, start=901, terminal=901}}) do
        before = #notices
        local owned = beginApproach(case.row, case.start)
        fire("canceled", partnerId, COOP_WALK, -1, "SocialEventAction", nil, 902)
        fire("finished", partnerId, COOP_WALK, -1, nil, nil, 900)
        assert(#notices == before, "An unrelated cancellation cannot end the invitation")
        fire("canceled", partnerId, COOP_WALK, -1, "SocialEventAction", nil, case.terminal)
        expectOne(before)
        historyRow(owned, "conversation_walk_ignored", "expected_queue_id=901")
        historyRow(owned, social, "queue_id=901")
    end
    for _, value in ipairs({inzoi.EB1InteractionCancelReason.User, inzoi.EB1InteractionCancelReason.CharacterOverlap,
            inzoi.EB1InteractionCancelReason.FailedMoveOver}) do
        before = #notices
        beginApproach(901, 901)
        fire("failed", partnerId, COOP_WALK, -1, nil, value, 901)
        clock = clock + 3
        tick()
        assert(#notices == before and #queued == 1, "Failure numbers cannot trigger cancellation or overlap recovery")
        fire("canceled", ownerId, INVITE, partnerId, "User")
    end

    -- The other reported path reached the venue walks after acceptance.
    manager.GetCurrentSiteEvent = function() return nil end
    before = #notices
    local first, second, walkKey = prepareOverlap()
    -- The live game omitted the queue ID from both callbacks. Recover it
    -- from the matching row at start, before cancellation removes the row.
    partner:GetComponent().InteractionQueue = {{InteractionBagId = WALK, InteractionQueueId = 680}}
    fire("started", partnerId, WALK, -1)
    partner:GetComponent().InteractionQueue = {}
    fire("canceled", partnerId, WALK, -1, "SocialEventAction", nil, 679)
    fire("finished", partnerId, WALK, -1, nil, nil, 679)
    fire("canceled", partnerId, "ClickMove_Self", -1, "SocialEventAction")
    assert(#notices == before, "Ignore unrelated native movement")
    fire("canceled", partnerId, WALK, -1, "SocialEventAction")
    fire("canceled", ownerId, WALK, -1, "CoopCanceled")
    expectOne(before)
    historyRow(walkKey, "venue_walk_ignored", "expected_queue_id=680")
    assert(historyRow(walkKey, social, "site_event_lookup=absent"):find("queue_id=680"))
    historyRow(walkKey, "failed", "code=" .. social)

    manager.GetCurrentSiteEvent = function() error("released userdata") end
    before = #notices
    first, second, walkKey = prepareOverlap()
    fire("canceled", partnerId, WALK, -1, "CharacterOverlap")
    finishWalk(owner, ownerId, first)
    tick()
    assert(#queued == 4 and queued[4].bag == RETRY)
    fire("canceled", partnerId, RETRY, -1, nil, 69)
    expectOne(before)
    historyRow(walkKey, social, "site_event_lookup=unavailable")
    assert(not historyFile:find("released userdata"))
    manager.GetCurrentSiteEvent = nil

    before = #notices
    first, second, walkKey = prepareOverlap()
    finishWalk(owner, ownerId, first)
    finishWalk(partner, partnerId, second)
    tick()
    reply("validate_start", {valid = true, scene_id = "hzoi.bed"})
    recoveryAction(partner, "MeetingAction", 33)
    confirmPrivacy()
    local manual = reply("start_autonomous_scene", {accepted = true})
    assert(#notices == before and manual.args.expected_group_id == nil,
        "An event action after arrival cannot veto a manual start")
    assert(partner:GetComponent():GetCurrentInteractionBagId() == "MeetingAction")
    clientCallbacks.event({name = "session_start_failed", request_id = manual.key, addon_id = "hzoi.gameplay",
        code = "start_failed", message = "Test cleanup"})
    recoveryAction(partner)

    -- Starting another event action isn't proof our own action was canceled.
    before = #notices
    first, second, walkKey = prepareOverlap()
    finishWalk(owner, ownerId, first)
    finishWalk(partner, partnerId, second)
    tick()
    callbacks["interaction.started"]({entity_id = entity(partnerId), interaction_bag_id = "MeetingAction",
        play_reason = "SocialEventAction"})
    reply("validate_start", {valid = true, scene_id = "hzoi.bed"})
    assert(#notices == before and #privacyQueries == 1, "Manual invitations still require privacy")
    confirmPrivacy()
    local started = reply("start_autonomous_scene", {accepted = true})
    assert(#notices == before and #privacyQueries == 0)
    clientCallbacks.event({name = "session_start_failed", request_id = started.key, addon_id = "hzoi.gameplay",
        code = "start_failed", message = "Test cleanup"})

    before = #notices
    prepareOverlap()
    fire("failed", partnerId, WALK, -1, nil, 69)
    assert(#notices == before + 1 and notices[#notices] == "walk_failed",
        "Numeric failure 69 is InvalidComponents, unrelated to cancellation 69")
    line("Social event checks passed: native entries, invitation approach, walk, retry and arrival.")
end

local ownerSpot, overlapSpot = prepareOverlap()
fire("canceled", partnerId, WALK, -1, "CharacterOverlap")
tick()
assert(#queued == 3, "Retry waits for the other walk")
recoveryAction(partner, "ClickMove_Self", "MoveOver")
finishWalk(owner, ownerId, ownerSpot)
tick()
assert(#queued == 3, "Retry waits for native recovery movement")
recoveryAction(partner)
tick()
local retry = assert(queued[4])
assert(#pending == 0 and retry.id == partnerId and retry.bag == RETRY)
assert(retry.destination.Z == overlapSpot.Z and retry.destination ~= overlapSpot)
assert((retry.destination.X - ownerSpot.X)^2 + (retry.destination.Y - ownerSpot.Y)^2 >= 150^2)
fire("finished", partnerId, WALK, -1)
tick()
assert(#pending == 0, "A late event from the original walk cannot confirm arrival")
finishWalk(partner, partnerId, retry.destination, RETRY)
tick()
reply("validate_start", {valid = false, code = "furniture_unavailable"})
assert(#pending == 0 and notices[#notices] == "furniture_unavailable", "Retried arrival still revalidates")

ownerSpot = prepareOverlap()
fire("canceled", partnerId, WALK, -1, 77)
local noticeCount = #notices
fire("canceled", partnerId, "ClickMove_Self", -1, "User")
assert(#notices == noticeCount, "An unrelated canceled task does not cancel the recovery walk")
fire("canceled", partnerId, WALK, -1, "User")
tick()
assert(#queued == 3 and #pending == 0 and notices[#notices] == "walk_cancelled",
    "An explicit cancellation of the owned walk prevents a pending recovery")

ownerSpot = prepareOverlap()
fire("canceled", partnerId, WALK, -1, "CharacterOverlap")
finishWalk(owner, ownerId, ownerSpot)
recoveryAction(partner, "Eat", "User")
tick()
assert(#queued == 3 and #pending == 0 and notices[#notices] == "walk_failed")

prepareOverlap()
fire("canceled", ownerId, WALK, -1, "CharacterOverlap")
fire("canceled", partnerId, WALK, -1, "CharacterOverlap")
tick()
assert(#queued == 4 and queued[4].id == ownerId and queued[4].bag == RETRY)
finishWalk(owner, ownerId, queued[4].destination, RETRY)
tick()
assert(#queued == 5 and queued[5].id == partnerId and queued[5].bag == RETRY)
fire("canceled", partnerId, RETRY, -1, "CharacterOverlap")
tick()
assert(#queued == 5 and #pending == 0 and notices[#notices] == "walk_failed", "Only one retry per participant")

prepareOverlap()
fire("canceled", ownerId, WALK, -1, nil, inzoi.EB1InteractionCancelReason.User)
tick()
assert(#queued == 3 and #pending == 0 and notices[#notices] == "walk_cancelled",
    "Canceling the venue walk must report cancellation and never retry the route")
prepareOverlap()
fire("canceled", partnerId, WALK, -1, "FailedFindPath")
tick()
assert(#queued == 3 and #pending == 0 and notices[#notices] == "walk_failed",
    "A genuine path failure still reports the selected venue's path requirement")
line("Arrival overlap checks passed: serial retry, stale events, current native recovery, superseding actions, cancellation, and final revalidation.")

bedSlots = {
    SlotStateInfos = {point(390, 300, 45), point(210, 300, 45)},
    GetSlotLocationBySlotStateInfo = function(_, slot) return true, slot end,
}
local function aisle(p)
    return p.X == 390 and (p.Y == 300 or p.Y == 455) and p.Z == 0
end
local function otherRoom(p)
    return math.abs(p.X - 300) < .01 and math.abs(p.Y - 450) < .01
end
bedRoom = function(p) return not otherRoom(p) end
-- The old points look walkable, but one is beyond a wall and the routes to
-- the others are unusable. Only the close approach and its staggered spot
-- work for these two paths.
walkable = function(p)
    return aisle(p) or math.abs(p.X - 300) < .01
        or (p.X == 210 and (p.Y == 300 or p.Y == 455))
end
bedPath = function(p, who)
    assert(not otherRoom(p), "Do not route to a sample on the other side of the wall")
    return aisle(p) and ((who == ownerId and p.Y == 455) or (who == partnerId and p.Y == 300))
end
local closeFirst, closeSecond = prepareOverlap()
assert(aisle(closeFirst) and closeFirst.Y == 455 and aisle(closeSecond) and closeSecond.Y == 300,
    "Both Zois use separate reachable spots along the same narrow side")
finishWalk(owner, ownerId, closeFirst)
finishWalk(partner, partnerId, closeSecond)
tick()
reply("validate_start", {valid = false, code = "furniture_unavailable"})
assert(#pending == 0 and notices[#notices] == "furniture_unavailable",
    "A narrow-aisle arrival still revalidates the original bed")

bedPath = function() return false end
queued = {}
invite(partnerId, bedId)
conversation(false)
assert(#queued == 1 and #pending == 0 and notices[#notices] == "walk_failed",
    "A bed with no reachable pair queues neither walk")
bedPath, bedRoom, walkable = function() return true end, function() return true end, function() return true end
bedSlots = nil
line("Bed arrival checks passed: room boundary, route permissions for each Zoi, narrow aisle, and unavailable paths.")

local beforeCompatibility = #queued
initiatorMood = false
selectFurniture(bedId)
assert(#pending == 0 and #queued == beforeCompatibility and notices[#notices] == "mood_blocked")
initiatorMood, pairEligible = true, false
invite(partnerId, alternateBedId)
assert(#queued == beforeCompatibility)
pairEligible = true
selectFurniture(bedId)
reply("get_version", {features = features(1)})
reply("find_furniture", {furniture = {{furniture_id = tostring(bedId), profile = {kind = "bed.queen"}}}})
local stalePicker = reply("open_participant_picker", {accepted = true})
pairEligible = false
clientCallbacks.event({name = "participant_picker_finished", request_id = stalePicker.key,
    outcome = "confirmed", participants = {tostring(controlled), tostring(partnerId)}})
assert(#pending == 0 and #queued == beforeCompatibility and notices[#notices] == "not_eligible",
    "A change in the chosen pair while the picker was open blocks the invitation")
pairEligible = true
partnerStage, partnerGender = 1024, 1
invite(partnerId, alternateBedId, nil, nil, false,
    {valid = false, code = "no_matching_scenes"})
assert(#queued == beforeCompatibility and notices[#notices] == "no_matching_scenes")
invite(partnerId, alternateBedId, nil, "EnqueueConditionCheckFail", false,
    {valid = true, scene_id = "custom.male_pair"})
assert(notices[#notices] == "not_eligible", "Same-sex content proceeds to the native invitation check")
ownerGender, partnerGender = 2, 2
invite(partnerId, alternateBedId, nil, "EnqueueConditionCheckFail", false,
    {valid = true, scene_id = "custom.female_pair"})
assert(notices[#notices] == "not_eligible", "Female/female content uses the same native invitation check")
ownerGender = 1
partnerGender = 2

do
    local function prepareManual(kind)
        controlled, queued = ownerId, {}
        owner:MoveTo(point(900, 800, 430))
        partner:MoveTo(point(1100, 650, 430))
        recoveryAction(owner)
        recoveryAction(partner)
        if kind == "ground" then
            groundInvite()
            recoveryAction(owner)
        else
            sofaInvite(true)
        end
        conversation(false)
        assert(#queued == 3 and #pending == 0, "Both Zois must have their original venue walks")
        return queued[2].destination, queued[3].destination
    end

    local function displaceFirst(kind, across, height, supersede)
        local first, second = prepareManual(kind)
        finishWalk(owner, ownerId, first)
        tick()
        assert(#queued == 3 and #pending == 0, "First arrival must wait for the remaining walk")
        owner:MoveTo(point(first.X + across, first.Y, first.Z + height))
        if supersede then supersede() end
        finishWalk(partner, partnerId, second)
        tick()
        return first
    end

    local function expectReturn(first)
        local retry = assert(queued[4], "A verified same-floor arrival can return once after being displaced")
        assert(#queued == 4 and #pending == 0 and retry.id == ownerId and retry.bag == RETRY)
        local destination = retry.destination
        assert(destination.X == first.X and destination.Y == first.Y and destination.Z == first.Z,
            "The return walk must keep the validated approach point")
        return destination
    end

    local first = displaceFirst("ground", 358.6, 90)
    assert(first.X == clickedFloor.X and first.Y == clickedFloor.Y and first.Z == clickedFloor.Z)
    finishWalk(owner, ownerId, expectReturn(first), RETRY)
    tick()
    local arrival = reply("validate_start", {valid = false, code = "furniture_unavailable"})
    assert(not arrival.args.furniture_id and arrival.args.check_start_distance == nil,
        "The recovered ground walk still requires normal arrival validation")

    first = displaceFirst("sofa", 123.7, 90)
    finishWalk(owner, ownerId, expectReturn(first), RETRY)
    tick()
    arrival = reply("validate_start", {valid = false, code = "furniture_unavailable"})
    assert(arrival.args.furniture_id == tostring(sofaId) and arrival.args.furniture_pair_id == "side",
        "The sofa recovery must revalidate the original object and pair")

    first = displaceFirst("ground", 358.6, 90)
    expectReturn(first)
    owner:MoveTo(point(first.X + 250, first.Y, first.Z + 90))
    fire("finished", ownerId, RETRY, -1)
    tick()
    tick()
    assert(#queued == 4 and #pending == 0 and notices[#notices] == "ground_walk_failed",
        "An unsuccessful return must not queue another return")

    displaceFirst("ground", 123.7, 390)
    assert(#queued == 3 and #pending == 0 and notices[#notices] == "ground_walk_failed",
        "Never return after a wrong-floor arrival")

    displaceFirst("ground", 123.7, 90, function()
        fire("started", ownerId, "ClickMove_Self", -1, "User")
    end)
    assert(#queued == 3 and #pending == 0 and notices[#notices] == "walk_cancelled",
        "An explicit player action supersedes the wait before any manual venue return")

    displaceFirst("sofa", 123.7, 90, function()
        recoveryAction(owner, "Eat", "Autonomy")
    end)
    assert(#queued == 3 and #pending == 0 and notices[#notices] == "sofa_walk_failed",
        "An unrelated native action must never be replaced by a venue return")

    local second
    first, second = prepareManual("ground")
    fire("canceled", ownerId, WALK, -1, "FailedMoveOver")
    tick()
    assert(#queued == 3 and #pending == 0, "Wait for the other Zoi before retrying a native move-over failure")
    finishWalk(partner, partnerId, second)
    tick()
    expectReturn(first)
    fire("canceled", ownerId, RETRY, -1, "FailedMoveOver")
    tick()
    assert(#queued == 4 and #pending == 0 and notices[#notices] == "ground_walk_failed",
        "A second native move-over failure ends the attempt")
end
line("Manual venue arrivals passed: original ground and sofa approaches, wrong floor, explicit player and native actions, and bounded move-over recovery.")
