-- SPDX-License-Identifier: GPL-3.0-only
-- Writing-only randomness and recently delivered speech. Never draw from
-- the simulation's RNG, including when a preview request gets interrupted.
local Catalog = require("MemoryCatalog")
local M = {}
local world, pools, order, speakers, speakerOrder
local WINDOW = 3
local modulus = 2147483647

function M.reset(seed)
    world, pools, order, speakers, speakerOrder = seed or os.time(), {}, {}, {}, {}
end
M.reset()

function M.key(a, b)
    return a < b and a .. ":" .. b or b .. ":" .. a
end

local function pool(key)
    if pools[key] then return pools[key] end
    if #order >= 64 then pools[table.remove(order, 1)] = nil end
    local seed = world % modulus
    for i = 1, #key do seed = (seed * 131 + key:byte(i)) % modulus end
    local p = {seed = math.max(1, seed), spoken = {}, combinations = {}, acts = {}}
    pools[key], order[#order + 1] = p, key
    return p
end

local function draw(p, size)
    p.seed = (p.seed * 48271) % modulus
    return p.seed % size + 1
end

function M.draw(key, size)
    return draw(pool(key), size)
end

local function remember(list, key, limit)
    list[#list + 1] = key
    if #list > limit then table.remove(list, 1) end
end

local function age(list, key)
    for i = #list, 1, -1 do
        if list[i] == key then return i end
    end
    return 0
end

-- Number of entries to release, oldest first, before this line is legal.
-- Even with just one line in history, that line is the most recent.
local function exclusion(last, id)
    local i = age(last, id)
    return i > 0 and WINDOW - (#last - i) or 0
end

-- Shuffle ten opportunities. Each partner leads two exchanges (1, 2)
-- and three remarks (3, 4). Consume only on the first delivery.
local function nextTurn(p)
    if not p.turns or #p.turns == 0 then
        local turns, remaining, previous = {}, {2, 2, 3, 3}, p.previous
        for slots = 10, 1, -1 do
            local options = {}
            for turn, count in ipairs(remaining) do
                if turn ~= previous then
                    -- A majority needs every other slot starting now.
                    if count * 2 > slots then options = {turn}; break end
                    for i = 1, count do options[#options + 1] = turn end
                end
            end
            previous = options[draw(p, #options)]
            remaining[previous] = remaining[previous] - 1
            turns[#turns + 1] = previous
        end
        p.turns = turns
    end
    return p.turns[1]
end

local function choices(record, act, who, turn, p, fallback)
    local other = act.actor == who and act.target or act.actor
    local side = act.actor == who and "actor" or "target"
    local last = speakers[who] or {}
    local nature = record.voices and record.voices[who] or "plain"
    if fallback == "plain" then nature = "plain" end
    local choices = {}
    local function add(moment, trait)
        local focus = trait and Catalog.characteristicPrefix .. trait or nature
        local stem = table.concat({turn, moment, side, focus}, ".")
        local intents, scene = Catalog.liveIntents[focus], moment ~= act.action
        local function offer(intent, weight, variant)
            local id = variant and (stem .. "." .. intent) or stem
            choices[#choices + 1] = {
                id = id, moment = moment, intent = intent, weight = weight, characteristic = trait,
                speaker_id = who, target_id = other, pair = act.pair, action = act.key, recent = exclusion(last, id),
            }
        end
        -- Detailed cues, characteristics and the neutral voice keep a single
        -- assignment. Only named action voices have a range of intentions.
        local extra = not scene and Catalog.extraOpenings[focus]
        if turn == "live.ask" then
            offer(intents[scene and "sceneOpen" or "open"], trait and 2 or 4)
            if extra then
                offer(extra[1], 2, true)
                offer(extra[2], 1, true)
            end
        elseif turn == "live.reply" then
            offer(intents[scene and "sceneReply" or "reply"], 2)
            if extra then
                for _, intent in ipairs(Catalog.replyIntents) do
                    if intent ~= intents.reply then offer(intent, 1, true) end
                end
            end
        else
            offer(nil, 1)
        end
    end
    add(act.moments[who])
    -- Introduce the speaker through their nature on first contact.
    if not p.spoken[who] and fallback ~= "action" and choices[1].recent == 0 then return choices end
    if act.moments[who] ~= act.action then add(act.action) end
    if not p.spoken[who] or fallback == "plain" then return choices end
    local conflicts = Catalog.liveConflicts[nature] or {}
    for _, trait in ipairs(record.characteristics and record.characteristics[who] or {}) do
        if age(conflicts[trait] or {}, turn) == 0 then add(act.action, trait) end
    end
    return choices
end

-- A scene cue can be true for just one participant. Never combine
-- separately written scene and action pools, even on a fallback.
local function compatible(a, b)
    if a.moment ~= b.moment or not Catalog.liveFits[a.intent][b.intent] then return false end
    local approved = Catalog.liveReviewed[a.moment]
    return not approved or (approved[a.id] and approved[a.id][b.id])
end

-- Keep the last three complete turns out when the pool allows it.
-- Small pools can reuse the oldest of those turns instead of going silent.
local function recentTurn(p, seen)
    return seen > 0 and math.max(0, seen + 3 - #p.combinations) or 0
end

-- Relax only as far as the most constrained speaker needs. When a lone
-- reply must repeat, still protect the opening (and vice versa).
local function exclusionCost(a, b)
    local x, y = a.recent, b and b.recent or 0
    return math.max(x, y) * (WINDOW + 1) + math.min(x, y)
end

-- Filter complete, compatible turns by the strictest window both speakers
-- can satisfy. A different reply cannot make a recent opening fresh.
local function match(first, second, p)
    local options, windowLoss, best, latest = {}, math.huge, math.huge, nil
    for _, a in ipairs(first) do
        for _, b in ipairs(second) do
            if not b or compatible(a, b) then
                local name = b and (a.id .. "/" .. b.id) or a.id
                local seen = age(p.combinations, name)
                local loss = exclusionCost(a, b)
                local score = b and seen > 0 and 1 + recentTurn(p, seen) or seen
                if loss < windowLoss or (loss == windowLoss and score < best) then
                    options, windowLoss, best, latest = {}, loss, score, nil
                end
                if loss == windowLoss and score == best then
                    local item = {a=a, b=b, name=name, seen=seen, weight=a.weight * (b and b.weight or 1)}
                    options[#options + 1] = item
                    if b and seen > 0 and (not latest or latest.seen < seen) then latest = item end
                end
            end
        end
    end
    if #options == 0 then return end
    local pick = options[1]
    if #options > 1 then
        if latest then latest.weight = 0 end
        local total = 0
        for _, item in ipairs(options) do total = total + item.weight end
        local roll = draw(p, total)
        for _, item in ipairs(options) do
            roll = roll - item.weight
            if roll <= 0 then pick = item; break end
        end
    end
    pick.a.lead = true
    local lines = {pick.a}
    if pick.b then lines[2] = pick.b end
    lines[#lines].combination = pick.name
    return lines
end

local function rank(p, lines)
    local last = lines[#lines]
    return exclusionCost(lines[1], lines[2]), recentTurn(p, age(p.combinations, last.combination))
end

local function compose(record, act, who, exchange, p)
    local first = choices(record, act, who, exchange and "live.ask" or "live.remark", p)
    if not exchange then return match(first, {false}, p) end
    local other = who == act.actor and act.target or act.actor
    local second = choices(record, act, other, "live.reply", p)
    local lines = match(first, second, p)
    if lines and lines[1].recent == 0 and lines[2].recent == 0 then return lines end
    -- Try the same two voices without the scene detail. One side may
    -- already have action choices if they have spoken recently.
    if (not p.spoken[who] and act.moments[who] ~= act.action)
        or (not p.spoken[other] and act.moments[other] ~= act.action) then
        first = choices(record, act, who, "live.ask", p, "action")
        second = choices(record, act, other, "live.reply", p, "action")
        lines = match(first, second, p)
    end
    if lines then return lines end
    -- A neutral substitution still needs a real match. Preserve at
    -- least one speaker's voice and never leave an unanswered opening.
    lines = match(choices(record, act, who, "live.ask", p, "plain"), second, p)
        or match(first, choices(record, act, other, "live.reply", p, "plain"), p)
    if lines then return lines end
    return match(choices(record, act, who, "live.remark", p), {false}, p)
end

function M.choose(record, acts, served, speaker, exchange)
    local best, score, ties
    for _, act in ipairs(acts) do
        if not speaker or speaker == act.actor or speaker == act.target then
            local p = pool(act.pair)
            -- Give the least recently served pair the next opportunity,
            -- then prefer the least recent of its twelve remembered acts.
            local weight = (served and served.session[act.pair] or 0) * 16 + age(p.acts, act.key)
            if not best or weight <= score then
                ties = score == weight and ties + 1 or 1
                if ties == 1 or draw(p, ties) == 1 then best, score = act, weight end
            end
        end
    end
    if not best then return end
    local p = pool(best.pair)
    local turn
    if not speaker then
        turn = nextTurn(p)
        speaker = (turn % 2 == 1) == (best.actor < best.target) and best.actor or best.target
        exchange = turn <= 2
    end
    local lines = compose(record, best, speaker, exchange, p)
    -- A single remark in this voice does not mean the pair has run out.
    -- Try a different format and lead before relaxing either speaker's window.
    if turn then
        local loss, seen = rank(p, lines)
        if loss > 0 or seen > 0 then
            local function consider(act, who, paired)
                if loss == 0 and seen == 0 then return end
                local option = compose(record, act, who, paired, p)
                local cost, recent = rank(p, option)
                if cost < loss or (cost == loss and recent < seen) then
                    lines, loss, seen = option, cost, recent
                end
            end
            local other = speaker == best.actor and best.target or best.actor
            consider(best, speaker, not exchange)
            consider(best, other, exchange)
            consider(best, other, not exchange)
            -- Another verified action can save a sparse pool without taking
            -- a different pair's turn or pairing lines about different acts.
            for _, act in ipairs(acts) do
                if loss == 0 then break end
                if act ~= best and act.pair == best.pair then
                    consider(act, speaker, exchange)
                    consider(act, speaker, not exchange)
                    consider(act, other, exchange)
                    consider(act, other, not exchange)
                end
            end
        end
    end
    lines[1].turn = turn
    return lines
end

function M.delivered(line)
    local p = pool(line.pair)
    local id = line.speaker_id
    p.spoken[id] = true
    -- History follows the speaker across partner changes. Only the first
    -- introduction, shuffle, and complete turns belong to this pair.
    if not speakers[id] then
        if #speakerOrder >= 128 then speakers[table.remove(speakerOrder, 1)] = nil end
        speakers[id] = {}
        speakerOrder[#speakerOrder + 1] = id
    end
    remember(speakers[id], line.id, WINDOW)
    if line.turn and p.turns and p.turns[1] == line.turn then
        p.previous = table.remove(p.turns, 1)
    end
    if line.lead then remember(p.acts, line.action, 12) end
    if line.combination then remember(p.combinations, line.combination, 32) end
end

return M
