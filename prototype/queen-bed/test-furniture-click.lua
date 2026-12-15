-- Run from prototype/queen-bed.
local source = "HZoiGameplay_4BD2AC16/lua/B1/"
local context, emotionClass = {}, {}
local controlled = {Value = 37}
local emotion = {CurrentEmotionInfo = {EmotionId = "Sad", Level = 2}}
local time = os.time() * 1000
local command = ("invite-%d-1|37|321"):format(time)
local dispatched = {}
local history
local historyAddress = " mod_id=HZoiGameplay_4BD2AC16 section=gameplay_runtime key=history"
local historySave = "uimod.cfg_save" .. historyAddress .. ' value="'
local restored = 0
local uiState = '{"blocked":false,"input_block_ui_type":"","pause_reasons":[]}'

package.loaded["Components.InvitationUI"] = {context = context}
UE = {
    UGameplayStatics = {GetPlayerController = function(value, index)
        assert(value == context and index == 0)
        return {
            GetCharacterEntityId = function() return controlled end,
            GetB1Character = function()
                return {K2_GetComponentsByClass = function(_, class)
                    assert(class == emotionClass)
                    return {emotion}
                end}
            end,
        }
    end},
    UWidgetBlueprintLibrary = {
        GetAllWidgetsOfClass = function() error("SceneZOI owns menu scanning") end,
        SetFocusToGameViewport = function() restored = restored + 1 end,
    },
}
inzoi = {
    UB1EmotionComponent = {StaticClass = function() return emotionClass end},
    cli = {execute = function(key)
        if key == "ui.get_blocking" then return true, nil, uiState end
        if key == "uimod.cfg_load" .. historyAddress then
            if not history then return false, "Key not found" end
            return true, history
        end
        if key:sub(1, #historySave) == historySave then
            assert(key:sub(-1) == '"')
            history = key:sub(#historySave + 1, -2)
            return true
        end
        assert(key:find("key=furniture_invite", 1, true))
        return true, nil, '{"value":"' .. command .. '"}'
    end},
    message = {send_to_sim = function(who, kind, value)
        assert(who == controlled and kind == "HZoiGameplay.FurnitureInvite")
        dispatched[#dispatched + 1] = value
    end},
}

local Bridge = assert(loadfile(source .. "Main.lua"))()
Bridge.on_begin()
Bridge.on_tick(.1)
assert(#dispatched == 0 and restored == 0, "Ignore the persisted click on startup")

command = ("invite-%d-2|37|987"):format(time)
Bridge.on_tick(.05)
assert(#dispatched == 0, "Poll clicks every tenth of a second")
Bridge.on_tick(.05)
Bridge.on_tick(.1)
assert(#dispatched == 1 and dispatched[1] == command, "Dispatch the exact furniture ID once, even after the menu closes")
assert(restored == 1, "Restore gameplay focus once per furniture click")

command = ("invite-%d-3|38|987"):format(time)
Bridge.on_tick(.1)
command = ("invite-%d-4|37|987"):format(time - 90000)
Bridge.on_tick(.1)
assert(#dispatched == 1, "Ignore another Zoi's command or a stale command")

emotion.CurrentEmotionInfo.Level = 3
command = ("invite-%d-5|37|987"):format(time)
Bridge.on_tick(.1)
assert(#dispatched == 1, "Block the furniture click when the controlled Zoi cannot ask")
assert(restored == 3, "Return focus even when the click cannot start the invitation")
emotion.CurrentEmotionInfo.EmotionId = "Joyful"
Bridge.on_tick(.1)
assert(#dispatched == 1, "Do not replay the blocked click after mood recovery")

uiState = '{"blocked":false,"input_block_ui_type":"","pause_reasons":["ZoiGroupSelect"]}'
command = ("invite-%d-6|37|987"):format(time)
Bridge.on_tick(.1)
assert(#dispatched == 2 and restored == 3, "An existing native picker keeps focus and the invitation still validates")

uiState = '{"blocked":true,"input_block_ui_type":"","pause_reasons":[]}'
command = ("invite-%d-7|37|987"):format(time)
Bridge.on_tick(.1)
assert(#dispatched == 3 and restored == 3, "Do not take focus from blocked native UI")

Bridge.on_end()
local outcomes = {}
for line in history:gmatch("[^\n]+") do
    if line:find("event=furniture_click", 1, true) then
        assert(line:find("furniture=987", 1, true), "Never replay the persisted click")
        outcomes[#outcomes + 1] = assert(line:match("status=([%w_]+)"))
    end
end
assert(table.concat(outcomes, ",") == "forwarded,not_controlled,stale,mood_blocked,forwarded,forwarded")
print("Furniture click delivery, stale click protection, native mood checks and focus restoration passed.")
