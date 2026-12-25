local UI = require("Components.InvitationUI")
local Json = require("SceneZOIAddon.Json")
local History = require("GameplayHistory")
local writingLocale = require("WritingLocaleEnabled") and require("Localization")
local nextLocaleCheck

-- Native table entries resolve their own locale. Only the phone opener
-- needs the UI culture on the simulation side, before it enters chat history.
local function syncLocale(context, now)
    if not writingLocale or now < nextLocaleCheck then return end
    nextLocaleCheck = now + 2
    local language = writingLocale.culture()
    if language == UI.writingLanguage then return end
    local controller = UE.UGameplayStatics.GetPlayerController(context, 0)
    local controlled = controller and controller:GetCharacterEntityId()
    if controlled and controlled.Value and tostring(controlled.Value) ~= "0" then
        -- The UI can start before the simulation is listening. Retry until
        -- the simulation acknowledges the language, then only on changes.
        inzoi.message.send_to_sim(controlled, "HZoiGameplay.WritingLocale", language)
    end
end
local M = {}
local MOD = "HZoiGameplay_4BD2AC16"
local COMMAND = "uimod.cfg_load mod_id=" .. MOD .. " section=gameplay key=furniture_invite"
local BLOCKING_MOODS = {Sad = true, Uneasy = true, Cringing = true, Irritated = true, Worried = true}
local lastCommand, elapsed

local function blockingMood(controller)
    if not controller then return end
    local character = controller:GetB1Character()
    if not character or not inzoi.UB1EmotionComponent then return end
    local components = character:K2_GetComponentsByClass(inzoi.UB1EmotionComponent:StaticClass())
    local emotion = components and components[1]
    local info = emotion and emotion.CurrentEmotionInfo
    if not info or (tonumber(info.Level) or 0) < 3 then return end
    local mood = tostring(info.EmotionId)
    if BLOCKING_MOODS[mood] then return mood end
end

local function readBlockingMood(controller)
    local ok, mood = pcall(blockingMood, controller)
    if ok then return mood end
end

local function readCommand()
    local ok, label, data = inzoi.cli.execute(COMMAND)
    if not ok then return end
    local value = data or label
    if type(value) ~= "string" then return end
    return value:match('^invite%-%d+%-%d+|[1-9]%d*|[1-9]%d*$')
        or value:match('"value"%s*:%s*"(invite%-%d+%-%d+|[1-9]%d*|[1-9]%d*)"')
end

local function restoreViewportFocus()
    local ok, label, data = inzoi.cli.execute("ui.get_blocking")
    if not ok then return end
    local state = Json.decode(data or label)
    if type(state) ~= "table" or state.blocked ~= false or state.esc_stack_remains
        or (state.input_block_ui_type and state.input_block_ui_type ~= "")
        or type(state.pause_reasons) ~= "table" or next(state.pause_reasons) then return end
    UE.UWidgetBlueprintLibrary.SetFocusToGameViewport()
end

local function pollFurnitureClick(context)
    local command = readCommand()
    if not command or command == lastCommand then return end
    lastCommand = command
    local nonce, time, initiator, furniture = command:match("^(invite%-(%d+)%-%d+)|(%d+)|(%d+)$")
    local info = {click = nonce, initiator = initiator, furniture = furniture}
    if math.abs(os.time() - math.floor(tonumber(time) / 1000)) > 5 then
        info.status = "stale"
        return History.client("furniture_click", info)
    end
    local controller = UE.UGameplayStatics.GetPlayerController(context, 0)
    local controlled = controller and controller:GetCharacterEntityId()
    -- The trigger view has hidden. Give the keyboard back before validation or a picker opens.
    if controlled then pcall(restoreViewportFocus) end
    info.controlled = controlled and controlled.Value
    if not controlled or tostring(controlled.Value) ~= initiator then
        info.status = "not_controlled"
        return History.client("furniture_click", info)
    end
    info.mood = readBlockingMood(controller)
    if info.mood then
        info.status = "mood_blocked"
    else
        local sent = inzoi.message.send_to_sim(controlled, "HZoiGameplay.FurnitureInvite", command)
        info.status = sent == false and "failed" or "forwarded"
    end
    History.client("furniture_click", info)
end

function M.on_begin()
    nextLocaleCheck, UI.writingLanguage = 0, nil
    History.client("client_ready", {schema = 1})
    lastCommand = readCommand()
    elapsed = 0
end

function M.on_tick(dt, moduleDt)
    local now = os.time()
    History.flush(now)
    local context = UI.context
    if not context then return end
    elapsed = (elapsed or 0) + (moduleDt or dt or 0)
    if elapsed >= 0.1 then
        elapsed = 0
        -- The native menu closes before the click command reaches the bridge.
        syncLocale(context, now)
        pollFurnitureClick(context)
    end
end

function M.on_end()
    History.flush()
    lastCommand = nil
end

return M
