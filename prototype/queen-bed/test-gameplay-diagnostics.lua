-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise the simulation queue through the real B1 packet parser.
local Diagnostics = require("GameplayDiagnostics")
local History = require("GameplayHistory")
local clock, calls, reads = 101, 0, 0
local owner, mode, file, siteEvents
os.time = function() return clock end
inzoi = {
    FB1EntityId = function() return {} end,
    getB2Manager = function(name)
        if name == "FB2SiteEventManager" then return siteEvents end
        return {FindCharacter = function(_, id) return id.Value ~= 404 and {} or nil end}
    end,
    FB2ControllerSystem = {GetPossessEntityId = function()
        reads = reads + 1
        return owner
    end},
    message = {send_to_client = function(recipient, name, packet)
        calls = calls + 1
        assert(name == History.MESSAGE and recipient == owner and #packet <= 12000)
        if mode == "exception" then error("temporary") end
        if mode == "failed" then return false end
        History.receive(packet)
    end},
    cli = {execute = function(command)
        if command:match("^uimod%.cfg_load ") then return false, "Key not found" end
        file = assert(command:match('^uimod%.cfg_save mod_id=HZoiGameplay_4BD2AC16 section=gameplay_runtime key=history value="(.*)"$'))
        return true
    end},
}

Diagnostics.begin("client.101.123")
Diagnostics.record("simulation_ready", {history_schema=1})
Diagnostics.flush()
owner = {Value = 101}
Diagnostics.flush()
assert(calls == 0 and reads == 1, "Wait for control without retrying every frame")
owner = {Value = 404}
Diagnostics.flush(true)
assert(calls == 0, "A stale controlled ID cannot receive a report")
owner = {Value = 101}
mode = "exception"
clock = 102
Diagnostics.flush()
mode = "failed"
clock = 103
Diagnostics.flush()
owner, mode = {Value = 202}, nil
local attempt = {nonce="romance-101-1", phase="walking", initiator="301", partner="302",
    createdAt=101, kind="bed.double", furniture="400"}
local cycle = {}
cycle[1] = cycle
Diagnostics.record("failed", {code="walk_failed", reason="C:/Users/Personal/Game/Form.lua:42: player name",
    check={scores={["302"]={romance=29}},target_point={z=304.3}}, current='bad" ;cmd',
    name="REMOVEME", lines={"REMOVEME"}, message="REMOVEME", text="REMOVEME", error="REMOVEME",
    bubble="REMOVEME", payload=cycle}, attempt)
Diagnostics.inspect("participant_state", function() error("REMOVEME") end, attempt)
Diagnostics.flush(true)
History.flush()
assert(calls == 3 and file:find("run=client.101.123 seq=1 event=simulation_ready", 1, true))
assert(file:find("event=failed attempt=romance-101-1 phase=walking initiator=301 partner=302", 1, true))
assert(file:find("reason=Form.lua:42", 1, true) and file:find("romance=29", 1, true))
assert(file:find("event=participant_state") and file:find("unavailable="))
assert(not file:find("Personal") and not file:find("REMOVEME") and not file:find("cmd"))
assert(Diagnostics.failureReason("Timed out") == "Timed_out")
assert(Diagnostics.errorCode("C:/folder/VenueInvite.lua:40: Selected pair is unavailable") == "pair_unavailable")
local before = reads
Diagnostics.flush()
assert(reads == before, "Empty queues do no native lookups")

-- A long carrier outage drops only the oldest unsent rows. Multiple bounded
-- packets drain in order once a different controlled Zoi becomes available.
owner = {Value = -1}
for i=1,140 do Diagnostics.record("deferred", {index=i, pad=string.rep("x", 135)}) end
Diagnostics.flush(true)
owner = {Value = 303}
clock = 105
Diagnostics.flush()
History.flush()
assert(calls >= 5 and file:find("dropped=12 ", 1, true))
local count = 0
for line in file:gmatch("[^\n]+") do
    if line:find("event=deferred") then
        count = count + 1
        assert(tonumber(line:match("index=(%d+)")) == count + 12)
    end
end
assert(count == 128)

-- Event details should survive the complete B2 -> B1 -> cfg round trip.
-- Even a safe-looking custom title must never appear in an uploaded history.
local function interrupt(queue)
    Diagnostics.socialInterruption(attempt, "302", "HZoiGameplay_Walk", "canceled", queue)
end
siteEvents = {GetCurrentSiteEvent = function(_, member)
    assert(member.Value == 302)
    return {SiteEventId = {CityId = "TestCity", Value = 71}, EventDtId = "Dinner",
        EventType = 1, CurrentState = 3, CustomEventName = "PrivateTitle"}
end}
interrupt(81)
siteEvents.GetCurrentSiteEvent = function() return nil end
interrupt(82)
siteEvents = nil
inzoi.FB2SiteEventManager = {StaticGetCurrentSiteEvent = function(member)
    assert(member.Value == 302)
    return {EventDtId = "Fallback", CustomEventName = "PrivateTitle"}
end}
interrupt(83)
inzoi.FB2SiteEventManager.StaticGetCurrentSiteEvent = function() error("PrivateError") end
interrupt(84)
Diagnostics.flush(true)
History.flush()
local rows = {}
for line in file:gmatch("[^\n]+") do
    if line:find("event=social_event_interrupted ", 1, true) then
        assert(line:find("attempt=romance-101-1 phase=walking initiator=301 partner=302", 1, true))
        assert(line:find("bag=HZoiGameplay_Walk") and line:find("participant=302"))
        assert(line:find("reason=SocialEventAction") and line:find("status=canceled"))
        local queue = assert(tonumber(line:match("queue_id=(%d+)")))
        assert(not rows[queue])
        rows[queue] = line
    end
end
assert(rows[81]:find("site_event_lookup=present") and rows[81]:find("site_event_id=71")
    and rows[81]:find("site_event_city=TestCity") and rows[81]:find("site_event_dt=Dinner")
    and rows[81]:find("site_event_type=1") and rows[81]:find("site_event_state=3"))
assert(rows[82]:find("site_event_lookup=absent") and not rows[82]:find("site_event_id="))
assert(rows[83]:find("site_event_lookup=present") and rows[83]:find("site_event_dt=Fallback"))
assert(rows[84]:find("site_event_lookup=unavailable") and not rows[84]:find("site_event_dt="))
assert(not file:find("PrivateTitle") and not file:find("PrivateError"))
print("Gameplay diagnostics passed carrier changes, backoff, bounded delivery, social events, safe fields and idle checks.")
