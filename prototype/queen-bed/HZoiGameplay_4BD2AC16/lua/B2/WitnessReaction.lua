-- SPDX-License-Identifier: GPL-3.0-only
-- A reaction can outlive the encounter. Keep IDs, never entity references.
local Native = require("WitnessNative")
local History = require("GameplayDiagnostics")
local M = {bag = "HZoiGameplay_WitnessStartled", walk = "HZoiGameplay_WitnessWalk"}
local COOLDOWN_SECONDS = 60
local pending, cooldown = {}, {}

local function note(entry, state, reason)
    History.record(entry.bag == M.walk and "witness_walk" or "witness_shock", {
        witness = entry.who, target = entry.target, session = entry.session,
        queue_id = entry.queueId, status = state, reason = reason,
        original_bag = entry.originalBag, original_id = entry.originalId,
        play_reason = entry.playReason, enqueue_result = entry.result})
end

local function ordinaryOrder(reason)
    local reasons = inzoi.EB1InteractionPlayReason
    return reason ~= nil and (reason == reasons.User or reason == reasons.UserActiveInteraction
        or tostring(reason) == "User" or tostring(reason) == "UserActiveInteraction")
end

-- Yield to other kinds of player input too, including travel and group requests.
local function userRequest(reason)
    if reason == nil then return false end
    local r = inzoi.EB1InteractionPlayReason
    return ordinaryOrder(reason) or tostring(reason):match("^User")
        or reason == r.UserCoop or reason == r.UserSelectedZoiGroupCoop
        or reason == r.UserRequestMoveToSite or reason == r.UserRequestMoveToSiteUsingVehicle
        or reason == r.UserRequestMoveUsingPortal or reason == r.UserRequestMoveUsingLadder
        or reason == r.UserRequestMoveSchedule or reason == r.UserRequestPoolBoundaryMoveInteraction
end

-- An existing order behind the interrupted one belongs to the player. Keep
-- it in the queue. A new order after the sighting overrides even the flinch.
local function playerQueued(actions, entry, snapshot)
    if not snapshot and actions:IsPlayingInteraction() then
        local key = actions:GetCurrentInteractionQueueId()
        if key ~= entry.originalId and key ~= entry.queueId and not entry.orders[key]
            and actions:IsCurrentInteractionUserPlayReason() then return true end
    end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if userRequest(row.PlayReason) then
            if snapshot then
                entry.orders[row.InteractionQueueId] = true
            elseif not entry.orders[row.InteractionQueueId] then
                return true
            end
        end
    end
end

local function ownId(actions, entry)
    local function matches(bag, key)
        return key and key >= 0 and tostring(bag) == entry.bag and (not entry.queueId or entry.queueId == key)
    end
    local key = actions:GetCurrentInteractionQueueId()
    if matches(actions:GetCurrentInteractionBagId(), key) then return key end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if matches(row.InteractionBagId, row.InteractionQueueId) then return row.InteractionQueueId end
    end
end

local function withdraw(entry, actions, reason)
    pending[entry.who] = nil -- cancellation can call back synchronously
    local key = actions and ownId(actions, entry)
    if key then
        local canceled = actions:TryCancelInteraction(key, inzoi.EB1InteractionCancelReason.User, "HZoi Gameplay yielded")
        if not canceled then return note(entry, "withdraw_refused", reason) end
    end
    note(entry, "dropped", reason)
end

local function track(entry, actions, result)
    if entry.started or pending[entry.who] ~= entry then return end
    if result ~= inzoi.EB1AddInteractionQueueResult.Success then
        pending[entry.who] = nil
        return "refused_" .. tostring(result)
    end
    entry.result = tostring(result)
    entry.queueId = ownId(actions, entry)
    note(entry, "queued")
end

local function walk(entry, witness, target, actions)
    local step = {who = entry.who, target = entry.target, session = entry.session,
        age = 0, bag = M.walk, orders = {}}
    pending[step.who] = step
    local result, reason = Native.walkAway(witness, target)
    local refused = track(step, actions, result)
    if refused then note(step, "skipped", reason or refused) end
end

local function enqueue(entry, witness, target, actions)
    local posture = witness:GetComponent(inzoi.EB2ComponentType.Posture)
    if not posture or not posture:IsStanding() then return "posture" end
    if actions:IsPlayingInteraction() then
        local reason = actions:GetCurrentInteractionPlayReason()
        entry.originalId = actions:GetCurrentInteractionQueueId()
        entry.originalBag = tostring(actions:GetCurrentInteractionBagId())
        entry.playReason = tostring(reason)
        if not ordinaryOrder(reason) and reason ~= inzoi.EB1InteractionPlayReason.Autonomy
            and tostring(reason) ~= "Autonomy" then return "protected_action" end
        if not entry.originalId or entry.originalId < 0 or actions:IsCurrentInteractionCoop()
            or actions:IsCurrentInteractionNeverInterrupt()
            -- The retail Lua binding requires the "optional" ignored queue ID.
            or not actions:CanCancelCurrentInteraction(inzoi.EB1InteractionCancelReason.Reaction, -1) then
            return "not_cancelable"
        end
    end

    playerQueued(actions, entry, true)
    -- Reserve the flinch before interrupting anything. A full queue or
    -- refused reaction must leave the witness's current interaction intact.
    pending[entry.who] = entry
    local result = actions:AddInteractionQueueByParam(target:GetEntityId(), target:GetLocation(),
        M.bag, inzoi.EB1InteractionPlayReason.Reaction, true, false, "HZoi Gameplay witness", true, false)
    local refused = track(entry, actions, result)
    if refused then return refused end
    if pending[entry.who] ~= entry or entry.started or not entry.originalId then return end
    if actions:GetCurrentInteractionQueueId() == entry.originalId then
        if not entry.queueId then return withdraw(entry, actions, "missing_queue_id") end
        local accepted = actions:TryCancelInteraction(entry.originalId,
            inzoi.EB1InteractionCancelReason.Reaction, "HZoi Gameplay witness")
        if not accepted and not entry.started and pending[entry.who] == entry then
            return withdraw(entry, actions, "cancel_refused")
        end
        cooldown[entry.who] = COOLDOWN_SECONDS
        note(entry, "interrupt_requested")
    end
end

function M.begin(who, targetId, session, actor, busy)
    if pending[who] or busy(who) then return end
    local entry = {who = who, target = targetId, session = session, age = 0, bag = M.bag, orders = {}}
    if cooldown[who] then return note(entry, "skipped", "cooldown") end
    local witness, target = actor(who), actor(targetId)
    if not witness or not target or Native.isGhost(witness) then return end
    local actions = witness:GetComponent(inzoi.EB2ComponentType.Interaction)
    if not actions then return end
    local ok, reason = pcall(enqueue, entry, witness, target, actions)
    if not ok then
        local method = tostring(reason):match("FB2InteractionComponent::(%w+)")
        return withdraw(entry, actions, method or "unavailable")
    end
    if not reason then return end
    note(entry, "skipped", reason)
    if reason == "posture" or reason:match("^refused_") then
        walk(entry, witness, target, actions)
    end
end

function M.event(kind, who, targetId, event)
    local entry = pending[who]
    if not entry or entry.finished or entry.bag ~= tostring(event.interaction_bag_id) then return end
    local key = tonumber(event.interaction_queue_id)
    if key and key < 0 then key = nil end
    if key and entry.queueId and key ~= entry.queueId then return end
    if entry.bag == M.bag and targetId and targetId ~= "-1" and targetId ~= entry.target then return end
    if kind == "started" then
        if entry.started then return end
        entry.queueId = key or entry.queueId
        entry.started = true
        if entry.bag == M.bag or not cooldown[who] then cooldown[who] = COOLDOWN_SECONDS end
    elseif kind == "finished" and entry.started and entry.bag == M.bag then
        -- The flinch can still be current inside its finish callback.
        entry.finished = true
    else
        pending[who] = nil
    end
    note(entry, kind)
end

local function advance(entry, actor, busy)
    local witness = actor(entry.who)
    local actions = witness and witness:GetComponent(inzoi.EB2ComponentType.Interaction)
    if not actions or busy(entry.who) then return withdraw(entry, actions, "busy") end
    if entry.age > 15 then return withdraw(entry, actions, "timeout") end
    if playerQueued(actions, entry, false) then return withdraw(entry, actions, "player_order") end
    if not entry.finished then return end
    pending[entry.who] = nil
    local target = actor(entry.target)
    if target and not Native.isGhost(witness) then walk(entry, witness, target, actions) end
end

function M.tick(dt, actor, busy, running)
    if not next(pending) and not next(cooldown) then return end
    if dt <= 0 or not running() then return end
    dt = math.min(dt, 1)
    for who, seconds in pairs(cooldown) do
        cooldown[who] = seconds > dt and seconds - dt or nil
    end
    for who, entry in pairs(pending) do
        entry.age = entry.age + dt
        if not pcall(advance, entry, actor, busy) then
            pending[who] = nil
            note(entry, "dropped", "unavailable")
        end
    end
end

function M.unload(who)
    for id, entry in pairs(pending) do
        if who == id or (who == entry.target and entry.bag ~= M.walk) then pending[id] = nil end
    end
end

function M.reset()
    pending, cooldown = {}, {}
end

return M
