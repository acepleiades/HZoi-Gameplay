-- SPDX-License-Identifier: GPL-3.0-only
-- Writing-only randomness and recently delivered speech. Never draw from
-- the simulation's RNG, including when a preview request gets interrupted.
local Catalog = require("MemoryCatalog")
local M = {}
local world, pools, order
local modulus = 2147483647

function M.reset(seed)
    world, pools, order = seed or os.time(), {}, {}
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
    local p = {seed = math.max(1, seed), voices = {}, combinations = {}, acts = {}}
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

-- Shuffle six initial requests. Each partner leads two exchanges and one
-- standalone remark. Peek here and consume only on the first delivery.
local function nextTurn(p)
    if not p.turns or #p.turns == 0 then
        local turns = {1, 2, 3, 4, 1, 2}
        for attempt = 1, 12 do
            for i = #turns, 2, -1 do
                local j = draw(p, i)
                turns[i], turns[j] = turns[j], turns[i]
            end
            local ok = turns[1] ~= p.previous
            for i = 2, #turns do if turns[i] == turns[i-1] then ok = false end end
            if ok then break end
            if attempt == 12 then
                turns = p.previous == 1 and {2, 1, 4, 3, 2, 1} or {1, 2, 3, 4, 1, 2}
            end
        end
        p.turns = turns
    end
    return p.turns[1]
end

local function choices(record, act, who, turn, p)
    local other = act.actor == who and act.target or act.actor
    local side = act.actor == who and "actor" or "target"
    local last = p.voices[who] or {}
    local nature = record.voices and record.voices[who] or "plain"
    local choices = {}
    local function add(moment, trait)
        local focus = trait and Catalog.characteristicPrefix .. trait or nature
        local id = table.concat({turn, moment, side, focus}, ".")
        choices[#choices + 1] = {
            id = id, characteristic = trait, speaker_id = who, target_id = other,
            pair = act.pair, action = act.key, recent = age(last, id),
        }
    end
    add(act.moments[who])
    -- Introduce the speaker through their nature on first contact.
    if #last == 0 then return choices end
    if act.moments[who] ~= act.action then add(act.action) end
    local conflicts = Catalog.liveConflicts[nature] or {}
    for _, trait in ipairs(record.characteristics and record.characteristics[who] or {}) do
        if age(conflicts[trait] or {}, turn) == 0 then add(act.action, trait) end
    end
    return choices
end

-- Pick a whole exchange. A new combination beats a familiar one, then
-- prefer individual lines that have not appeared in the last three turns.
local function compose(record, act, who, exchange, p)
    local first = choices(record, act, who, exchange and "live.ask" or "live.remark", p)
    local other = who == act.actor and act.target or act.actor
    local second = exchange and choices(record, act, other, "live.reply", p) or {false}
    local left, right, key, best, ties
    for _, a in ipairs(first) do
        for _, b in ipairs(second) do
            local name = b and (a.id .. "/" .. b.id) or a.id
            local score = age(p.combinations, name) * 8 + a.recent + (b and b.recent or 0)
            if not best or score <= best then
                ties = score == best and ties + 1 or 1
                if ties == 1 or draw(p, ties) == 1 then
                    left, right, key, best = a, b, name, score
                end
            end
        end
    end
    left.lead = true
    local lines = {left}
    if right then lines[2] = right end
    lines[#lines].combination = key
    return lines
end

function M.choose(record, acts, served, speaker, exchange)
    local best, score, ties
    for _, act in ipairs(acts) do
        if (not speaker or speaker == act.actor or speaker == act.target)
            and not (served and served.visit[act.pair]) then
            local p = pool(act.pair)
            local weight = age(p.acts, act.key)
            if served and served.session[act.pair] then weight = weight + 16 end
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
        local previous = served and served.session[best.pair]
        if previous then
            speaker = previous == best.actor and best.target or best.actor
            exchange = false
        else
            turn = nextTurn(p)
            speaker = (turn % 2 == 1) == (best.actor < best.target) and best.actor or best.target
            exchange = turn <= 2
        end
    end
    local lines = compose(record, best, speaker, exchange, p)
    lines[1].turn = turn
    return lines
end

function M.delivered(line)
    local p = pool(line.pair)
    local recent = p.voices[line.speaker_id] or {}
    p.voices[line.speaker_id] = recent
    remember(recent, line.id, 3)
    if line.turn and p.turns and p.turns[1] == line.turn then
        p.previous = table.remove(p.turns, 1)
    end
    if line.lead then remember(p.acts, line.action, 12) end
    if line.combination then remember(p.combinations, line.combination, 32) end
end

return M
