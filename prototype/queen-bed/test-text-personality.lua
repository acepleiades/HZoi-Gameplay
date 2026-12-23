-- SPDX-License-Identifier: GPL-3.0-only
local Text = require("TextPersonality")
local catalog = require("MemoryCatalog")

local types = {
    None = 0, Normal = 1, Sleep = 2, Preoccupied = 3, Curious = 4,
    Convinced = 5, Excited = 6, Enchanting = 7, Funny = 8, Calm = 9,
    Touched = 10, Surprised = 11, Bored = 12, Tired = 13, Sad = 14,
    Uncomfortable = 15, Uneasy = 16, Cringing = 17, Irritated = 18, Worried = 19,
}
inzoi = {EB2ComponentType = {Emotion = 7}, EB1EmotionType = types}
local current
local person = {GetComponent = function(_, kind)
    assert(kind == 7)
    return {GetCurrentEmotionType = function() return current end}
end}
for name, value in pairs(types) do
    current = value
    assert(Text.getMood(person) == (name == "None" and "Normal" or name))
end
current = 100
assert(Text.getMood(person) == "Normal")
assert(Text.getMood(nil) == "Normal")
assert(Text.getMood({GetComponent = function() error("unloaded") end}) == "Normal")

local function countOpenings(voice, mood, previous)
    local total
    local counts = {}
    Text.opening(voice, mood, false, previous, function(n) total = n return 1 end)
    for i = 1, total do
        local id = Text.opening(voice, mood, false, previous, function() return i end)
        counts[id] = (counts[id] or 0) + 1
    end
    assert(not counts["before.callback"])
    return counts
end
local function preferred(voice, mood, expected)
    local counts = countOpenings(voice, mood)
    for _, id in ipairs({"before.hint", "before.play", "before.suggest", "before.close"}) do
        if id ~= expected then assert(counts[id] > 0 and counts[id] < counts[expected]) end
        assert(not countOpenings(voice, mood, id .. ".free.sender." .. voice)[id])
    end
end
preferred("Romantic", "Normal", "before.close")
preferred("Risk-averse", "Normal", "before.hint")
preferred("Leader", "Normal", "before.suggest")
preferred("Activist", "Normal", "before.play")
preferred("unmapped", "Excited", "before.play")
local callbacks = 0
for i = 1, 100 do
    local function roll(n) return n == 100 and i or 1 end
    if Text.opening("Romantic", "Touched", true, nil, roll) == "before.callback" then
        callbacks = callbacks + 1
    end
    assert(Text.opening("Romantic", "Touched", true, "before.callback", roll) ~= "before.callback")
end
assert(callbacks == 35)

local function replies(voice, mood, opener)
    local counts = {yes = 0, later = 0, no = 0}
    for i = 1, 100 do
        local choice = Text.reply(voice, mood, opener, function(n) assert(n == 100) return i end)
        counts[choice] = counts[choice] + 1
    end
    assert(counts.yes > 0 and counts.later > 0 and counts.no > 0)
    return counts
end
for _, voice in ipairs(catalog.voices) do
    for mood in pairs(types) do
        for _, style in ipairs({"hint", "play", "close", "suggest", "callback"}) do
            replies(voice, mood, "before." .. style)
        end
    end
end
local baseline = replies("Romantic", "Normal", "before.hint")
assert(replies("Romantic", "Normal", "before.close.free.sender.Activist").yes > baseline.yes)
assert(replies("Romantic", "Tired", "before.hint").later > baseline.later)
assert(replies("Romantic", "Irritated", "before.hint").no > baseline.no)
assert(replies("Romantic", "Enchanting", "before.hint").yes > baseline.yes)
assert(replies("unknown", nil, nil).yes == replies("plain", "Normal").yes)
print("Text voice, mood, opener variety, callback rate and all reply branches passed.")
