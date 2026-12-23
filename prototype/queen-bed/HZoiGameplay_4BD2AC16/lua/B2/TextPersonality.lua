-- SPDX-License-Identifier: GPL-3.0-only
-- Only choose the tone of an eligible exchange. The scheduler owns permission,
-- timing, and whether a verified callback is available for this pair.
local M = {}

-- Preferred opener, base yes %, base later %. The remainder is no.
local profiles = {
    plain           = {nil,       58, 28},
    Perfectionist   = {"suggest", 54, 34},
    Activist        = {"play",    64, 24},
    Helper          = {"close",   54, 30},
    Popular         = {"play",    62, 26},
    Achiever        = {"suggest", 56, 32},
    Artist          = {"play",    61, 25},
    Independent     = {"suggest", 51, 29},
    Observer        = {"hint",    51, 34},
    Intellect       = {"hint",    53, 33},
    ["Risk-averse"] = {"hint",    45, 39},
    Cooperator      = {"play",    64, 22},
    Entertainer     = {"play",    64, 24},
    Adventurer      = {"play",    67, 22},
    Arrogant        = {"suggest", 53, 24},
    Leader          = {"suggest", 58, 26},
    Peacemaker      = {"close",   56, 33},
    Dreamer         = {"close",   60, 29},
    Romantic        = {"close",   66, 23},
}

-- Current emotion favors one style and shifts the two reply thresholds.
-- Feeling tired mostly delays a response. Irritation favors declining.
local moods = {
    Normal        = {nil,         0,  0},
    Preoccupied   = {"suggest", -24, 21},
    Curious       = {"hint",      6, -3},
    Convinced     = {"suggest",   5, -4},
    Excited       = {"play",     10, -7},
    Enchanting    = {"close",    14, -9},
    Funny         = {"play",      6, -4},
    Calm          = {"close",     2, -1},
    Touched       = {"close",     8, -5},
    Surprised     = {"hint",     -4,  4},
    Bored         = {"play",      1, -3},
    Tired         = {"hint",    -32, 28},
    Sad           = {"close",   -22, 14},
    Uncomfortable = {"hint",    -24, 15},
    Uneasy        = {"hint",    -20, 15},
    Cringing      = {"hint",    -22, 10},
    Irritated     = {"hint",    -36,  5},
    Worried       = {"close",   -25, 20},
}

local function readMood(person)
    local component = person:GetComponent(inzoi.EB2ComponentType.Emotion)
    local current = component:GetCurrentEmotionType()
    local types = inzoi.EB1EmotionType
    if current == nil then return "Normal" end
    if current == types.Sleep then return "Sleep" end
    for name in pairs(moods) do
        if current == types[name] then return name end
    end
end

function M.getMood(person)
    local ok, mood = pcall(readMood, person)
    return ok and mood or "Normal"
end

local function category(id)
    if type(id) == "string" then return id:match("^before%.(%w+)") end
end

local styles = {"hint", "suggest", "play", "close"}

function M.opening(voice, mood, hasCallback, previous, roll)
    roll = roll or math.random
    local last = category(previous)
    if hasCallback and last ~= "callback" and roll(100) <= 35 then return "before.callback" end

    local favorite = (profiles[voice] or profiles.plain)[1]
    local current = (moods[mood] or moods.Normal)[1]
    local total, weights = 0, {}
    for i, style in ipairs(styles) do
        local weight = 2 + (style == favorite and 5 or 0) + (style == current and 3 or 0)
        weights[i] = style ~= last and weight or 0
        total = total + weights[i]
    end
    local choice = roll(total)
    for i, style in ipairs(styles) do
        choice = choice - weights[i]
        if choice <= 0 then return "before." .. style end
    end
end

function M.reply(voice, mood, opener, roll)
    local profile = profiles[voice] or profiles.plain
    local current = moods[mood] or moods.Normal
    local style = category(opener)
    -- A welcome style shifts a little weight from later to yes.
    local match = style and (style == profile[1] or style == current[1]) and 5 or 0
    local yes = profile[2] + current[2] + match
    local later = profile[3] + current[3] - match
    local choice = (roll or math.random)(100)
    if choice <= yes then return "yes" end
    if choice <= yes + later then return "later" end
    return "no"
end

return M
