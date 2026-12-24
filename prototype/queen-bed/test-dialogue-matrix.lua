-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise the selector directly. The ledger tests cover how each Zoi earns a cue.
local Catalog = require("MemoryCatalog")
local Selection = require("DialogueSelection")
local originalReviews = Catalog.liveReviewed
-- Measure coverage before editorial decisions. Test exact wording pairs below.
Catalog.liveReviewed = {}

local ids = {}
for row in io.lines("../../docs/encounter-writing/speech.csv") do
    ids[row:match("^([^,]+)")] = true
end
local other = {actor = "target", target = "actor"}
local act = {actor = "actor", target = "target", pair = Selection.key("actor", "target"), moments = {}}
local record, acts = {voices = {}}, {act}
local function setup(action, actorCue, targetCue)
    act.action, act.key = action, action .. ":actor:target"
    act.moments.actor, act.moments.target = actorCue or action, targetCue or action
end

local function checkLine(line, who, turn, moment)
    local voice = record.voices[who]
    local rule = Catalog.liveIntents[voice]
    local field = turn == "ask" and "open" or "reply"
    local id = table.concat({"live", turn, moment, who, voice}, ".")
    if moment ~= act.action then
        assert(line.intent == rule[turn == "ask" and "sceneOpen" or "sceneReply"], line.id)
    elseif line.intent ~= rule[field] then
        id = id .. "." .. line.intent
    end
    assert(line.speaker_id == who and line.target_id == other[who], line.id)
    assert(line.moment == moment and line.id == id and ids[id], line.id .. " expected " .. id)
end

local function exchange(lead, expected)
    local lines = Selection.choose(record, acts, nil, lead, true)
    if not lines or #lines ~= 2 then
        error(table.concat({act.action, lead, record.voices[lead], record.voices[other[lead]], "missing reply"}, " / "))
    end
    if lines[1].id:match("%.plain$") or lines[2].id:match("%.plain$") then
        error(table.concat({act.action, lead, record.voices[lead], record.voices[other[lead]],
            "no compatible exchange in both voices"}, " / "))
    end
    checkLine(lines[1], lead, "ask", expected)
    checkLine(lines[2], other[lead], "reply", expected)
    assert(Catalog.liveFits[lines[1].intent][lines[2].intent], lines[1].id .. " / " .. lines[2].id)
    return lines
end

local function matrix(test)
    local count = 0
    for _, actor in ipairs(Catalog.voices) do
        for _, target in ipairs(Catalog.voices) do
            record.voices.actor, record.voices.target = actor, target
            count = count + 1
            for _, lead in ipairs({"actor", "target"}) do
                Selection.reset(count)
                test(lead)
            end
        end
    end
    assert(count == 324)
end

local actionCount, sceneCount = 0, 0
for action, venues in pairs(Catalog.contexts) do
    actionCount = actionCount + 1
    setup(action)
    matrix(function(lead)
        -- Every partner must be able to answer all three openings in their own voice.
        local heard, last = {}, nil
        for i = 1, 4 do
            local lines = exchange(lead, action)
            local intent = lines[1].intent
            if i <= 3 then assert(not heard[intent], "Opening repeated too soon: " .. lines[1].id) end
            assert(intent ~= last, "Immediate repeat after exhausting the pool")
            heard[intent], last = true, intent
            Selection.delivered(lines[1])
            Selection.delivered(lines[2])
        end
    end)

    for _, details in pairs(venues) do
        for _, detail in ipairs(details) do
            local scene = detail[1]
            sceneCount = sceneCount + 1
            setup(action, scene, scene)
            matrix(function(lead)
                local a = Catalog.liveIntents[record.voices[lead]]
                local b = Catalog.liveIntents[record.voices[other[lead]]]
                local fits = Catalog.liveFits[a.sceneOpen][b.sceneReply]
                exchange(lead, fits and scene or action)
            end)
            -- A single cue never lets a detailed line leak into a general exchange.
            setup(action, scene, nil)
            matrix(function(lead) exchange(lead, action) end)
            setup(action, nil, scene)
            matrix(function(lead) exchange(lead, action) end)
        end
    end
end
assert(actionCount == 14 and sceneCount == 21)

-- Reject the Visionary -> Pacifist exchange #007 -> #112 while retaining
-- #007 with the Idealist. Both directions must still have an action exchange.
setup("fellatio", "sofa_kneeling", "sofa_kneeling")
record.voices = {actor = "Artist", target = "Peacemaker"}
Selection.reset(1)
local original = exchange("actor", "sofa_kneeling")
Catalog.liveReviewed.sofa_kneeling = {
    [original[1].id] = {["live.reply.sofa_kneeling.target.Dreamer"] = true}
}
exchange("actor", "fellatio")
exchange("target", "fellatio")
record.voices.target = "Dreamer"
assert(exchange("actor", "sofa_kneeling")[1].id == original[1].id)
-- Perfectionist's preferred reply (steady) matches none of the Visionary's
-- three openings. Pacifist favors warmth, doubling the weight of closeness.
-- Spread deterministic seeds over a broad range and allow five points of drift.
setup("handjob")
local function distribution(partner, expected)
    record.voices.target = partner
    local draws, counts = 2048, {feeling = 0, closeness = 0, tease = 0}
    for i = 1, draws do
        Selection.reset(i * 104729)
        local intent = exchange("actor", "handjob")[1].intent
        counts[intent] = counts[intent] + 1
    end
    for intent, fraction in pairs(expected) do
        assert(math.abs(counts[intent] / draws - fraction) < 0.05, partner .. " / " .. intent)
    end
end
distribution("Perfectionist", {feeling = 4/7, closeness = 2/7, tease = 1/7})
distribution("Peacemaker", {feeling = 4/9, closeness = 4/9, tease = 1/9})
-- A reviewed action needs at least one approved exchange per direction
-- and pairing even if the detailed scene was never written or was vetoed.
Catalog.liveReviewed = originalReviews
for action, allowed in pairs(originalReviews) do
    if Catalog.contexts[action] then
        setup(action)
        matrix(function(lead)
            local lines = exchange(lead, action)
            assert(allowed[lines[1].id][lines[2].id])
        end)
    end
end
print("Dialogue matrix passed for 324 nature pairings in both directions across 14 actions and 21 detailed moments.")
