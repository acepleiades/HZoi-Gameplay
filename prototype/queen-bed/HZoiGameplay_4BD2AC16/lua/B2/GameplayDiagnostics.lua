-- SPDX-License-Identifier: GPL-3.0-only
-- The simulation owns the invitation timeline. The client owns cfg storage.
-- Never send whole requests, replies, localized strings or native error text.
local Json = require("SceneZOIAddon.Json")
local M = {}
-- prepare-release.py stamps the staged copy from the plugin descriptor.
M.build = "source"
local MESSAGE = "HZoiGameplay.History"
local MAX_PENDING, MAX_PACKET = 128, 12000
local rows, run, sequence, retryAt, dropped = {}, "unknown", 0, 0, 0
local omit = {name=true, message=true, text=true, error=true, bubble=true, lines=true}

-- SceneZOI can report several causes under the same start_failed code.
-- Recognize only fixed diagnostics, never forward arbitrary exception text.
local known = {
    ["Start bridge timed out"] = "bridge_timeout",
    ["Controls declined the start"] = "controls_declined",
    ["Participant unloaded"] = "participant_unloaded",
    ["Another session started"] = "session_conflict",
    ["Cancelled by its add-on"] = "cancelled_by_addon",
    ["Could not leave a gameplay group"] = "group_departure_failed",
    ["The SceneZOI message carrier is unavailable"] = "carrier_unavailable",
    ["The selected pair no longer meets the invitation rules"] = "pair_ineligible",
    ["The initiator no longer has autonomy enabled"] = "autonomy_disabled",
    ["Selected pair is unavailable"] = "pair_unavailable",
    ["Path finder unavailable"] = "path_finder_unavailable",
    ["SceneZOI did not identify the ground anchor"] = "missing_ground_anchor",
    ["SceneZOI did not accept the start"] = "start_not_accepted",
}

local function token(value)
    if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
    if type(value) == "string" and #value <= 160 and value:match("^[%w_.:+%-]+$") then return value end
    return "redacted"
end

-- Preserve a location for Lua failures without exposing local user paths.
function M.errorCode(problem)
    if type(problem) ~= "string" then return "exception" end
    local location, text = problem:match("([%w_]+%.lua:%d+): (.*)")
    return known[text or problem] or location or "exception"
end

-- Only for the controller's own failure reasons. Transport messages and
-- exceptions must be classified at the call site before reaching here.
function M.failureReason(reason)
    if type(reason) ~= "string" then return token(reason) end
    if reason:find("%.lua:%d+:") then return M.errorCode(reason) end
    if #reason > 160 or reason:find("[^%w_ .:,()'%-]") then return "unavailable" end
    return (reason:gsub(": ", ":"):gsub("[ ,()']+", "_"))
end

local function format(value, depth, budget, key)
    if value == Json.null then return "null" end
    if type(value) ~= "table" then
        if key == "reason" and type(value) == "string" and value:find("%.lua:%d+:") then
            return M.errorCode(value)
        end
        return token(value)
    end
    if depth > 5 then return "truncated" end
    local parts = {}
    for k, v in pairs(value) do
        if budget.left <= 0 then parts[#parts+1] = "truncated" break end
        budget.left = budget.left - 1
        if not omit[k] and (type(k) == "number" or type(k) == "string" and #k <= 80 and k:match("^[%w_.%-]+$")) then
            parts[#parts+1] = tostring(k) .. "=" .. format(v, depth+1, budget, k)
        end
    end
    table.sort(parts)
    if depth == 0 then return table.concat(parts, " ") end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function record(event, details, attempt)
    local now = os.time()
    local stamp = os.date and os.date("!%Y-%m-%dT%H:%M:%SZ", now) or now
    sequence = sequence + 1
    local line = stamp .. " source=B2 run=" .. run .. " seq=" .. sequence .. " event=" .. token(event)
    if attempt then
        line = line .. " attempt=" .. token(attempt.nonce) .. " phase=" .. token(attempt.phase)
            .. " initiator=" .. token(attempt.initiator)
        if attempt.partner then line = line .. " partner=" .. token(attempt.partner) end
        if attempt.furniture then line = line .. " furniture=" .. token(attempt.furniture) end
        if attempt.seats then line = line .. " seat_pair=" .. token(attempt.seats.id) end
        if attempt.kind then line = line .. " venue=" .. token(attempt.kind) end
        if attempt.createdAt then line = line .. " elapsed_s=" .. (now - attempt.createdAt) end
    end
    if details then
        local fields = format(details, 0, {left=112})
        if #fields > 8192 then fields = fields:sub(1,8192) .. " truncated=true" end
        if fields ~= "" then line = line .. " " .. fields end
    end
    if #rows == MAX_PENDING then
        table.remove(rows, 1)
        dropped = dropped + 1
    end
    rows[#rows+1] = line
end

function M.begin(clientId)
    run, sequence, retryAt = token(clientId or os.time()), 0, 0
end

function M.record(event, details, attempt)
    pcall(record, event, details, attempt)
end

-- Error-prone native reads are only used for additional diagnostics.
function M.inspect(event, read, attempt)
    local ok, fields = pcall(read)
    M.record(event, ok and fields or {unavailable=M.errorCode(fields)}, attempt)
end

-- Only query event membership after a native interruption. Membership alone
-- does not tell us which action interrupted a walk. Avoid custom event names.
local function currentSiteEvent(who)
    local member = inzoi.FB1EntityId()
    member.Value = tonumber(who)
    local ok, current = pcall(function()
        return inzoi.getB2Manager("FB2SiteEventManager"):GetCurrentSiteEvent(member)
    end)
    if ok then return current end
    return inzoi.FB2SiteEventManager.StaticGetCurrentSiteEvent(member)
end

local function describeSiteEvent(who, fields)
    local current = currentSiteEvent(who)
    if current == nil then return "absent" end
    local id = current.SiteEventId
    if id then
        fields.site_event_id = id.Value
        fields.site_event_city = id.CityId
    end
    fields.site_event_dt = current.EventDtId
    fields.site_event_type = current.EventType
    fields.site_event_state = current.CurrentState
    if fields.site_event_id or fields.site_event_dt or fields.site_event_type or fields.site_event_state then
        return "present"
    end
end

function M.socialInterruption(attempt, who, bag, status, queueId)
    local fields = {participant = who, bag = bag, status = status, queue_id = queueId, reason = "SocialEventAction"}
    local ok, result = pcall(describeSiteEvent, who, fields)
    fields.site_event_lookup = ok and result or "unavailable"
    M.record("social_event_interrupted", fields, attempt)
end

local function send()
    local carrier = inzoi.FB2ControllerSystem.GetPossessEntityId()
    if not carrier or (tonumber(carrier.Value) or 0) <= 0 then return false end
    -- Possession can still name an unloaded character during a switch.
    if not inzoi.getB2Manager("FB2EntityManager"):FindCharacter(carrier) then return false end
    while #rows > 0 do
        local prefix = dropped > 0 and ("dropped=" .. dropped .. " ") or ""
        local last, bytes = 1, #prefix + #rows[1]
        while rows[last+1] and bytes + 1 + #rows[last+1] <= MAX_PACKET do
            last = last + 1
            bytes = bytes + 1 + #rows[last]
        end
        local packet = prefix .. table.concat(rows, "\n", 1, last)
        if inzoi.message.send_to_client(carrier, MESSAGE, packet) == false then return false end
        dropped = 0
        for _=1,last do table.remove(rows, 1) end
    end
    return true
end

function M.flush(force)
    if #rows == 0 or not force and os.time() < retryAt then return end
    local ok, sent = pcall(send)
    if not ok or not sent then retryAt = os.time() + 1 end
end

return M
