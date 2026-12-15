-- SPDX-License-Identifier: GPL-3.0-only
-- Run from prototype/queen-bed with B1 and SceneZOI's SDK on package.path.
local source = "HZoiGameplay_4BD2AC16/lua/B1/"
local Json = require("SceneZOIAddon.Json")
local address = " mod_id=HZoiGameplay_4BD2AC16 section=gameplay_runtime key=history"
local save = "uimod.cfg_save" .. address .. ' value="'
local now, reads, saves, toasts, clicks = 1797000000, 0, 0, 0, 0
local stored, failRead, failWrite, command
local controlled = {Value = 37}
local actor = {GetEntityId = function() return {Value = 37} end}
local controller = {GetCharacterEntityId = function() return controlled end}
local emotion = {EmotionId = "Sad", Level = 1}
function controller:GetB1Character()
    return {K2_GetComponentsByClass = function() return {{CurrentEmotionInfo = emotion}} end}
end
os.time = function() return now end
package.loaded.WitnessTraceBridge = {}
package.loaded.Localization = {text = function() return "Localized information" end}
UE = {UGameplayStatics = {GetPlayerController = function() return controller end}}
inzoi = {
    UB1EmotionComponent = {StaticClass = function() return {} end},
    message = {send_to_sim = function() clicks = clicks + 1 end},
    cli = {execute = function(key)
        if key:find("key=furniture_invite", 1, true) then return true, command end
        if key == "ui.get_blocking" then return false end
        if key:match("^toast%.show") then
            toasts = toasts + 1
            return toasts == 1
        end
        if key == "uimod.cfg_load" .. address then
            reads = reads + 1
            if failRead then error("temporary read failure") end
            if not stored then return false, "Key not found" end
            return true, "loaded", Json.encode({value = stored})
        end
        assert(key:sub(1, #save) == save and key:sub(-1) == '"')
        saves = saves + 1
        if failWrite then return false end
        stored = key:sub(#save + 1, -2)
        return true
    end},
}

local UI = require("Components.InvitationUI")
local Main = assert(loadfile(source .. "Main.lua"))()
local function deliver(kind, content)
    UI.on_lua_message({actor = actor}, nil, kind, content)
end
Main.on_begin()
local first = "2026-12-15T20:23:59Z run=1797-1 seq=4 event=failed reason=walk_failed"
deliver("HZoiGameplay.History", first .. "\n1 event=followup a={b=+1,c=-0.5}")
deliver("HZoiGameplay.History", '2 event=bad " injected')
deliver("HZoiGameplay.History", '2 event=bad \\escape\n2 event=bad ;command\n2 event=bad /path')
deliver("HZoiGameplay.History", '2 event=bad ' .. string.rep("x", 12000))
deliver("HZoiGameplay.History", {})
assert(reads == 0 and saves == 0 and toasts == 0)
Main.on_tick(0) -- no UI.context yet
assert(reads == 1 and saves == 1 and stored:find(first, 1, true))
assert(stored:find("event=client_ready") and stored:find("event=followup") and not stored:find("bad"))
deliver("SceneZOI.InteractionBlocked", "HZoiGameplay_SelectVenue")
deliver("HZoiGameplay.Notice", "walk_failed")
UI.context = actor
command = ("invite-%d-1|37|123"):format(now * 1000)
Main.on_tick(.1)
controlled.Value = 44
deliver("HZoiGameplay.Notice", "arrival_privacy_denied")
command = ("invite-%d-2|37|123"):format(now * 1000)
Main.on_tick(.1)
controlled.Value = 37
emotion.Level = 3
command = ("invite-%d-3|37|123"):format(now * 1000)
Main.on_tick(.1)
command = ("invite-%d-4|37|123"):format((now - 6) * 1000)
Main.on_tick(.1)
assert(saves == 1 and toasts == 2 and clicks == 1)
now = now + 1
Main.on_tick(.1)
assert(saves == 2 and reads == 1 and not stored:find("Localized"))
assert(stored:match("blocked_bag=HZoiGameplay_SelectVenue[^\n]+status=sent"))
assert(stored:match("code=walk_failed[^\n]+status=failed"))
assert(stored:match("code=arrival_privacy_denied controlled=44 recipient=37 status=suppressed"))
assert(stored:match("event=furniture_click[^\n]+furniture=123[^\n]+status=forwarded"))
assert(stored:match("event=furniture_click[^\n]+status=not_controlled"))
assert(stored:match("event=furniture_click[^\n]+mood=Sad status=mood_blocked"))
assert(stored:match("event=furniture_click[^\n]+status=stale"))
assert(select(2, stored:gsub("event=furniture_click", "")) == 4, "Only log new commands")
deliver("HZoiGameplay.History", "3 event=final")
Main.on_end()
assert(saves == 3 and stored:find("event=final"), "Exit flushes pending records immediately")

-- Reload with an existing log, a temporary read error and a failed save.
stored = stored .. '3 event=unsafe " old\n'
package.loaded.GameplayHistory = nil
local History = require("GameplayHistory")
History.receive("4 event=reload")
failRead = true
History.flush(now)
failRead = false
History.flush(now + 4)
assert(reads == 2 and saves == 3, "Do not overwrite an unread history")
failWrite = true
History.flush(now + 5)
failWrite = false
History.receive("5 event=pending")
History.flush(now + 9)
assert(reads == 3 and saves == 4)
History.flush(now + 10)
assert(reads == 3 and saves == 5 and stored:find(first, 1, true))
assert(stored:match("event=final\n4 event=reload\n5 event=pending\n$") and not stored:find("unsafe"))
History.flush(now + 20)
History.flush()
assert(saves == 5, "No writes on idle")
for i = 1, 550 do History.receive(i .. " event=short") end
History.flush()
assert(stored:match("^39 event=short\n") and select(2, stored:gsub("\n", "")) == 512)
for i = 1, 15 do History.receive(i .. " event=long data=" .. string.rep("a", 11000)) end
History.flush()
assert(#stored <= 131072 and stored:match("^5 event=long") and stored:match("15 event=long data=a+\n$"))
print("Gameplay history delivery, notice and click evidence, reload, command safety, retry and limits passed.")
