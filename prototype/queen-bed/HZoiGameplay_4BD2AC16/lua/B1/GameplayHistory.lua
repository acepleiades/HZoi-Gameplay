-- SPDX-License-Identifier: GPL-3.0-only
-- B1 owns the cfg commands. All appearance components share one rolling
-- history, even if the controlled Zoi changes while a notice is in transit.
local Json = require("SceneZOIAddon.Json")
local M = {MESSAGE = "HZoiGameplay.History"}
local ADDRESS = " mod_id=HZoiGameplay_4BD2AC16 section=gameplay_runtime key=history"
local MAX_BYTES, MAX_RECORDS, MAX_PACKET = 131072, 512, 12000
local rows, bytes, nextWrite = {}, 0, 0
local loaded, dirty, warned = false, false, false

local function append(line)
    -- Check both B2 messages and old records before quoting the cfg value.
    if #line > MAX_PACKET or not line:find(" event=", 1, true)
        or not line:match("^[%w_ .:+%-,={}]+$") then return end
    rows[#rows + 1], bytes, dirty = line, bytes + #line + 1, true
    while bytes > MAX_BYTES or #rows > MAX_RECORDS do
        bytes = bytes - #table.remove(rows, 1) - 1
    end
end

function M.receive(packet)
    if type(packet) ~= "string" or #packet > MAX_PACKET then return end
    for line in packet:gmatch("[^\n]+") do append(line) end
end

-- Client events only include internal codes and IDs, never localized text.
local function record(name, fields)
    local now = os.time()
    local stamp = os.date and os.date("!%Y-%m-%dT%H:%M:%SZ", now) or now
    local parts = {}
    for key, value in pairs(fields or {}) do
        local token = tostring(value)
        if #token <= 100 and token:match("^[%w_.:%-]+$") then
            parts[#parts + 1] = key .. "=" .. token
        end
    end
    table.sort(parts)
    append(stamp .. " source=B1 event=" .. name .. " " .. table.concat(parts, " "))
end

function M.client(name, fields)
    pcall(record, name, fields)
end

local function readPrevious()
    local ok, label, data = inzoi.cli.execute("uimod.cfg_load" .. ADDRESS)
    if not ok then
        if type(label) == "string" and label:find("Key not found", 1, true) then return "" end
        return nil
    end
    local raw = data or label
    if type(raw) == "string" and raw:sub(1, 1) == "{" then return Json.decode(raw).value end
    return raw
end

local function write()
    if not loaded then
        -- A failed load must never replace the previous run with an empty log.
        local previous = readPrevious()
        if type(previous) ~= "string" then return false end
        local pending = rows
        rows, bytes = {}, 0
        for line in previous:gmatch("[^\r\n]+") do append(line) end
        for _, line in ipairs(pending) do append(line) end
        loaded = true
    end
    return inzoi.cli.execute("uimod.cfg_save" .. ADDRESS .. ' value="' .. table.concat(rows, "\n") .. '\n"')
end

-- Coalesce bursts, back off on native failures, and force a final flush on exit.
function M.flush(now)
    if not dirty or (now and now < nextWrite) then return end
    local ok, saved = pcall(write)
    if ok and saved then
        dirty, warned = false, false
        nextWrite = (now or os.time()) + 1
    else
        nextWrite = (now or os.time()) + 5
        if not warned then
            warned = true
            print("[HZoiGameplay] Could not update gameplay_runtime/history.cfg. Will retry.")
        end
    end
end

return M
