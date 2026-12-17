-- One short, cancellable native action for the first Zoi at a venue.
-- The encounter owns only this queue entry, never the participant's autonomy.
local History = require("GameplayDiagnostics")
local M = {bag = "HZoiGameplay_WaitForPartner"}

local function find(actions, expected)
    local function matches(bag, key)
        return tostring(bag) == M.bag and key and key >= 0 and (not expected or expected == key)
    end
    local key = actions:GetCurrentInteractionQueueId()
    if matches(actions:GetCurrentInteractionBagId(), key) then return key, true end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if matches(row.InteractionBagId, row.InteractionQueueId) then return row.InteractionQueueId, false end
    end
end

function M.begin(attempt, who, actions, walk, enqueue)
    -- Don't jump ahead of a player command, a scheduled activity or a co-op.
    -- A just-completed walk can still be visible in the native queue.
    local function busy(bag, key)
        return tostring(bag) ~= walk.bag or (walk.queueId and key ~= walk.queueId)
    end
    local current = actions:GetCurrentInteractionQueueId()
    local function skip(reason, key)
        History.record("partner_wait_skipped", {participant = who, reason = reason, queue_id = key}, attempt)
    end
    if current and current >= 0 and busy(actions:GetCurrentInteractionBagId(), current) then
        return skip("busy", current)
    end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if busy(row.InteractionBagId, row.InteractionQueueId) then return skip("queued", row.InteractionQueueId) end
    end
    local wait = {who = who}
    attempt.partnerWait = wait -- AddInteractionQueueByParam can synchronously emit started.
    local ok, queued, result = pcall(enqueue)
    if attempt.partnerWait ~= wait then return end
    wait.id = wait.id or find(actions)
    if not wait.id and (not ok or not queued) then
        attempt.partnerWait = nil
        return skip(ok and tostring(result) or "enqueue_error")
    end
    History.record("partner_wait_queued", {participant = who, queue_id = wait.id}, attempt)
end

function M.playerQueued(actions)
    local function player(bag, reason)
        return tostring(bag) ~= M.bag and (reason == inzoi.EB1InteractionPlayReason.User or tostring(reason) == "User")
    end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        if player(row.InteractionBagId, row.PlayReason) then return true end
    end
    return false
end

local function finish(person, wait)
    if not person then return "unloaded" end
    local actions = person:GetComponent(inzoi.EB2ComponentType.Interaction)
    local key, active = find(actions, wait.id)
    if not key then return "gone" end
    if active then
        local ok, finished = pcall(function()
            local delay = actions:GetCurrentAction(inzoi.EB1ActionType.Delay)
            return delay and delay:TryFinish(inzoi.EB2InteractionFailReason.None) ~= false
        end)
        if ok and finished then return "finished" end
    end
    -- The partner may arrive before this entry plays, or while it is promoted.
    if find(actions, key) then
        actions:TryCancelInteraction(key, inzoi.EB1InteractionCancelReason.User, "HZoi Gameplay wait ended")
    end
    return "withdrawn"
end

function M.release(attempt, actor, reason)
    local wait = attempt.partnerWait
    if not wait then return end
    attempt.partnerWait = nil -- callbacks from our own cleanup are not player cancellations
    local ok, result = pcall(function() return finish(actor(wait.who), wait) end)
    History.record("partner_wait_released", {participant = wait.who, queue_id = wait.id,
        reason = reason, result = ok and result or "cleanup_error"}, attempt)
end

return M
