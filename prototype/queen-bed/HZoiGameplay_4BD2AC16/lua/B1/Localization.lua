local Json = require("SceneZOIAddon.Json")
local Translations = require("Translations")
local M = {}
local language, nextRead = "en-us", 0
local aliases = {ja = "ja-jp", en = "en-us", ko = "ko-kr", ru = "ru-ru", zh = "zh-cn", ["zh-hans"] = "zh-cn", ["zh-hant"] = "zh-tw"}

function M.culture()
    local now = os.time()
    if now < nextRead then return language end
    nextRead = now + 2
    local called, ok, label, data = pcall(inzoi.cli.execute, "gameplay.get_settings")
    local raw = data or label
    if called and ok and type(raw) == "string" then
        local decoded, settings = pcall(Json.decode, raw, 8192)
        local name = decoded and type(settings) == "table" and (settings.language or settings.Language)
        -- Some game builds return a settings payload larger than our small JSON reader.
        name = name or raw:match('"[Ll]anguage"%s*:%s*"([%w_-]+)"')
        if type(name) == "string" then
            name = name:lower():gsub("_", "-"):gsub("%-mod$", "")
            language = aliases[name] or name
        end
    end
    return language
end

function M.text(english)
    local strings = Translations[M.culture()]
    return strings and strings[english] or english
end

return M
