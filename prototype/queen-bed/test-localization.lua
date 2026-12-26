-- B1 reads the player's native language, including a language-pack selection.
package.path = "HZoiGameplay_4BD2AC16/lua/B1/?.lua;" .. package.path
local time, reads, setting = 1, 0, "ko-KR_mod"
local Json = require("SceneZOIAddon.Json")
os.time = function() return time end
inzoi = {cli = {execute = function(command)
    assert(command == "gameplay.get_settings")
    reads = reads + 1
    if setting == false then error("Settings unavailable") end
    return true, "", Json.encode({language = setting})
end}}
local Localization = require("Localization")
assert(Localization.culture() == "ko-kr")
assert(Localization.text("Your Zoi cannot ask in this mood.") == "현재 기분으로는 상대에게 제안할 수 없습니다.")
assert(reads == 1, "Toast text uses a cached language read")
time, setting = 4, "pt-BR"
assert(Localization.text("Your Zoi cannot ask in this mood.") == "Seu Zoi não pode fazer esse convite nesse estado de espírito.")
time, setting = 7, false
assert(Localization.culture() == "pt-br", "A transient settings error preserves the last language")
time, setting = 10, "unknown"
assert(Localization.text("Your Zoi cannot ask in this mood.") == "Your Zoi cannot ask in this mood.")
time, setting = 13, "en"
assert(Localization.culture() == "en-us")
time = 16
local execute = inzoi.cli.execute
inzoi.cli.execute = function()
    return true, '{"padding":"' .. string.rep("x", 8300) .. '","Language":"ja_JP-MOD"}'
end
assert(Localization.culture() == "ja-jp")
inzoi.cli.execute = execute
time, setting = 19, "ja"
assert(Localization.culture() == "ja-jp")
time, setting = 22, "ru"
assert(Localization.culture() == "ru-ru")
time, setting = 25, "ru-RU_mod"
assert(Localization.culture() == "ru-ru")
local notices = {
    "Text sent.",
    "Delivery unconfirmed. Check Messages before sending again.",
    "These Zois can’t flirt by text right now.",
    "These Zois need each other’s phone numbers.",
    "One of these Zois has blocked the other.",
    "This conversation is waiting for a reply.",
    "This Zoi can’t receive texts right now.",
    "Couldn’t send the text.",
    "The selected shower booth is occupied or unavailable.",
    "Both Zois need a clear path to the selected shower booth.",
    "SceneZOI could not find a supported venue here.",
    "That furniture is occupied or unavailable.",
    "An event interrupted the invitation. Try again when both Zois are free.",
    "One or both Zois have event duties. Try again when both are free.",
    "This invitation could interrupt a group activity.",
    "Pause Scripted Actions in the event panel and wait for both Zois to finish their current actions.",
}
local count = 0
for culture, messages in pairs(require("Translations")) do
    time, setting = time + 3, culture .. "_mod"
    for _, notice in ipairs(notices) do
        assert(messages[notice] and Localization.text(notice) == messages[notice], culture)
        assert((culture == "en-us") == (messages[notice] == notice), culture)
    end
    count = count + 1
end
assert(count == 15, "All invitation notices must cover every game language")
print("Retail language selection, native language-pack aliases, translated toasts and fallback passed.")
