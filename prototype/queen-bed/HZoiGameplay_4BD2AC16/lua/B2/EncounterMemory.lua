-- SPDX-License-Identifier: GPL-3.0-only
-- One small evidence cache per ledger record. No entity handles, random draws,
-- native writes, polling or session control. All responses contain catalog IDs.
local Client = require("SceneZOIAddon.Client")
local Catalog = require("MemoryCatalog")
local M = {}

local voices = {}
for _, trait in ipairs(Catalog.voices) do voices[trait] = true end

function M.voice(hasTrait)
    for _, trait in ipairs(Catalog.voices) do
        if hasTrait(trait) then return trait end
    end
    return "plain"
end

local function tone(voice)
    return voices[voice] and voice or "plain"
end

local function viewpoint(act, who)
    if who == act.actor then return "actor" end
    if who == act.target then return "target" end
end

local function venue(record)
    if record.kind == "bed.single" or record.kind == "bed.queen" then return "bed" end
    return record.kind or (not record.furniture and "ground")
end

local function matches(facts, required)
    for _, token in ipairs(required) do
        if not facts[token] then return false end
    end
    return true
end

-- Actor and target are the direction of the action. A performer, inviter,
-- speaker or controlled participant need not occupy either particular role.
local function moments(act, node, kind)
    local ids = {[act.actor] = act.action, [act.target] = act.action}
    local contexts = Catalog.contexts[act.action][kind]
    if not contexts then return ids end
    local facts, sides = {}, {[act.actor] = "A", [act.target] = "T"}
    for _, tag in ipairs(node.tags or {}) do facts["scene:" .. tag] = true end
    for role, tags in pairs(node.participant_tags or {}) do
        local side = sides[node.roles[role]]
        if side then
            for _, tag in ipairs(tags) do facts[side .. ":" .. tag] = true end
        end
    end
    for _, row in ipairs(node.actions) do
        local a, b = sides[row.actor], sides[row.target]
        if a and b and a ~= b then facts[a .. ">" .. b .. ":" .. row.type] = true end
    end
    -- Each column has independent evidence. If a cue is missing only that
    -- side falls back. Prefer one context matching both sides if possible.
    local best = 0
    for _, context in ipairs(contexts) do
        local a, b = matches(facts, context[2]), matches(facts, context[3])
        local score = (a and 1 or 0) + (b and 1 or 0)
        if score > best then
            ids[act.actor] = a and context[1] or act.action
            ids[act.target] = b and context[1] or act.action
            best = score
        end
    end
    return ids
end

local activities = {coital = true, penetrative_non_coital = true, non_penetrative = true}
local function describe(record, snapshot, definitions)
    local node = {
        roles = Client.roles(snapshot), actions = Client.actions(snapshot),
        tags = snapshot.tags, participant_tags = snapshot.participant_tags,
    }
    local acts, distinct = {}, {}
    for _, row in ipairs(node.actions) do
        local def = definitions[row.type]
        if Catalog.contexts[row.type] and def and activities[def.sexual_activity]
            and row.actor ~= row.target and record.completions[row.actor] and record.completions[row.target] then
            local key = row.type .. ":" .. row.actor .. ":" .. row.target
            if not distinct[key] then
                local act = {action = row.type, actor = row.actor, target = row.target, key = key}
                act.moments = moments(act, node, venue(record))
                acts[#acts + 1], distinct[key] = act, true
            end
        end
    end
    if #acts > 1 then table.sort(acts, function(a, b) return a.key < b.key end) end
    return acts
end

local function visitKey(snapshot)
    local visits = snapshot.result_facts and snapshot.result_facts.visited_scenes
    local current = visits and visits[#visits]
    -- The initial session_started event can arrive just before Control.enter.
    -- Appearance rebinds change snapshot.revision, never the visit revision.
    local revision = current and current.node_id == snapshot.node_id and current.revision or snapshot.revision
    return revision and tostring(revision)
end

-- Called only after EncounterLedger has checked session ownership and roster.
function M.observe(record, snapshot, definitions)
    if #record.participants ~= 2 or type(definitions) ~= "table"
        or record.session_id ~= (snapshot.session_id or snapshot.id) then return end
    local state = record.memory
    if not state then
        state = {definitions = definitions, visits = {}, order = {}}
        record.memory = state
    end
    if (snapshot.event_index or 0) < (state.index or 0) or state.finished then return end
    state.index, state.live = snapshot.event_index or 0, nil
    if snapshot.phase ~= "playing" or not snapshot.node_id then return end
    local key = visitKey(snapshot)
    if not key then return end
    local v = state.visits[key]
    if not v then
        v = {node = snapshot.node_id, key = key, acts = describe(record, snapshot, definitions), completed = {}}
        state.visits[key] = v
        state.order[#state.order + 1] = key
        if #state.order > 128 then state.visits[table.remove(state.order, 1)] = nil end
    end
    if v.node ~= snapshot.node_id or #v.acts == 0 then return end
    state.live, state.speak = v, snapshot.focused ~= false and snapshot.game_scale ~= 0
    if #v.acts == 1 and snapshot.name == "task_completed" and snapshot.task
        and snapshot.task.id == "excitement" and record.completions[snapshot.participant_id] then
        v.completed[snapshot.participant_id] = true
    end
end

function M.visit(record)
    local state = record.memory
    return state and state.live and state.live.key
end

-- Keep the last three choices for a bounded number of speaker/partner pools.
local recent, pools = {}, {}
function M.reset()
    recent, pools = {}, {}
end

local function pick(channel, who, other, choices)
    local key = channel .. ":" .. who .. ":" .. other
    local last = recent[key]
    if not last then
        last = {}
        recent[key], pools[#pools + 1] = last, key
        if #pools > 96 then recent[table.remove(pools, 1)] = nil end
    end
    local chosen, oldest = choices[1], 4
    for _, candidate in ipairs(choices) do
        local age = 0
        for i, value in ipairs(last) do if value == candidate then age = i end end
        if age < oldest then chosen, oldest = candidate, age end
        if age == 0 then break end
    end
    if chosen then
        last[#last + 1] = chosen
        if #last > 3 then table.remove(last, 1) end
    end
    return chosen
end

local function lineId(turn, moment, side, focus)
    return turn .. "." .. moment .. "." .. side .. "." .. focus
end

local function liveLine(record, act, who, other, turn)
    local side, moment = viewpoint(act, who), act.moments[who]
    local voice = tone(record.voices and record.voices[who])
    local choices = {lineId(turn, moment, side, voice)}
    if moment ~= act.action then choices[2] = lineId(turn, act.action, side, voice) end
    return {speaker_id = who, target_id = other, id = pick("live", who, other, choices)}
end

function M.live(record, speaker, exchange)
    local state = record.memory
    if not state or not state.live or not state.speak or record.ended then return end
    local act = state.live.acts[1]
    if not viewpoint(act, speaker) then return end
    local other = speaker == act.actor and act.target or act.actor
    local lines = {liveLine(record, act, speaker, other, exchange and "live.ask" or "live.remark")}
    if exchange then lines[2] = liveLine(record, act, other, speaker, "live.reply") end
    return lines
end

local function stronger(a, b)
    if not b then return true end
    if a.linked ~= b.linked then return a.linked end
    if a.seconds ~= b.seconds then return a.seconds > b.seconds end
    if a.index ~= b.index then return a.index > b.index end
    return a.act.key < b.act.key
end

-- Join by node for authored actions and by visit revision for timing and cues.
-- A recovered final result can still identify an action, but cannot reconstruct
-- tags, visit-linked completions or gestures from a different visit.
local function selectVisit(record, snapshot)
    local state = record.memory
    local facts = snapshot.result_facts or {}
    local played, totals, previous = {}, {}, {}
    for _, scene in ipairs(facts.played_scenes or {}) do
        played[scene.node_id] = scene
    end
    for index, visit in ipairs(facts.visited_scenes or {}) do
        local scene, seconds = played[visit.node_id], visit.playing_seconds or 0
        if scene and seconds > 0 then
            local v = state.visits[tostring(visit.revision)]
            if v and v.node ~= visit.node_id then v = nil end
            local acts = describe(record, {actions = scene.actions, participants = snapshot.participants},
                state.definitions)
            local completed = v and #acts == 1 and #v.acts == 1 and acts[1].key == v.acts[1].key
                and v.completed or {}
            local linked = next(completed) ~= nil
            if linked or seconds >= 2 then
                for _, act in ipairs(acts) do
                    local resolved = act
                    if v then
                        for _, observed in ipairs(v.acts) do
                            if observed.key == act.key then resolved = observed; break end
                        end
                    end
                    local total = totals[act.key] or {seconds = 0}
                    totals[act.key] = total
                    total.seconds = total.seconds + math.min(seconds, 30)
                    if not total.linked or linked then
                        total.act, total.completed = resolved, completed
                        total.linked, total.index = linked, index
                        total.returned = not facts.history_truncated and total.last
                            and total.last < (previous[act.action] or 0)
                    end
                    total.last = index
                end
                for _, act in ipairs(acts) do
                    for key in pairs(Catalog.contexts) do
                        if key ~= act.action then previous[key] = index end
                    end
                end
            end
        end
    end
    local best
    for _, total in pairs(totals) do if stronger(total, best) then best = total end end
    return best
end

local function moodlet(buff)
    if type(buff) ~= "string" then return end
    local key = buff:gsub("^HZoiGameplay_", ""):gsub("_Romantic$", "")
    if Catalog.moodlets[key] then return key end
end

local function special(moment, result)
    for _, id in ipairs(Catalog.special[moment] or {}) do
        if id == result then return true end
    end
    return false
end

local blocked = {ordinary_stop = true, ordinary_stop_none = true, own_partner = true}
local events = {linked_self = true, linked_partner = true, linked_both = true, ["return"] = true}

local function retrospect(turn, record, best, who, other, interruption)
    local act = best.act
    local side, moment = viewpoint(act, who), act.moments[who]
    local chosen = record.memoryOutcomes and record.memoryOutcomes[who] or {}
    local witness, outcome = moodlet(chosen.witness), moodlet(chosen.outcome)
    local choices = {}
    local function add(focus, detail)
        if detail and moment ~= act.action then
            choices[#choices + 1] = lineId(turn, moment, side, focus)
        end
        choices[#choices + 1] = lineId(turn, act.action, side, focus)
    end
    if interruption then
        -- A witness-specific effect takes precedence. Only mention a third
        -- party's relationship if the corresponding incident was confirmed.
        local focus = witness or (outcome == "AwkwardTiming" and outcome) or interruption
        add(focus, special(moment, focus))
    else
        local result = witness or outcome
        if result and blocked[Catalog.moodlets[result]] then result = nil end
        local ordinary = result == "InSync" or result == "Satisfied" or result == "OutOfSync"
            or result == "UnfinishedMoment"
        if result and not ordinary then
            add(result, special(moment, result))
        else
            if best.linked then
                local mine, theirs = best.completed[who], best.completed[other]
                add(mine and (theirs and "linked_both" or "linked_self") or "linked_partner")
            end
            if best.returned then add("return") end
            local voice = tone(record.voices and record.voices[who])
            if voice ~= "plain" then add(voice, true) end
            if result then add(result, special(moment, result)) end
            if voice == "plain" then add(voice, true) end
        end
    end
    return pick(turn, who, other, choices)
end

function M.finish(record, snapshot, result)
    local state = record.memory
    if not state or not result.apply_outcome or record.session_id ~= (snapshot.session_id or snapshot.id) then return end
    if state.finished then return state.selection end
    state.live, state.finished = nil, true
    local best = selectVisit(record, snapshot)
    if not best then return end
    local act = best.act
    local memory = {action = act.action, actor = act.actor, target = act.target,
        moments = act.moments, logs = {}, after = {}, callback = {}}
    local reason = (result.stop_origin or {}).reason
    local incidents = record.witnessPolicy and record.witnessPolicy.incidents or {}
    local interrupted = reason == "witness_sighting" or reason == "caught_by_partner" or #incidents > 0
    for _, who in ipairs(record.participants) do
        local other = who == act.actor and act.target or act.actor
        local interruption = reason == "witness_sighting" and "seen_stop" or nil
        for _, incident in ipairs(incidents) do
            if incident.cheater_id == who then interruption = "caught_self"; break end
            if incident.cheater_id == other then interruption = "caught_other" end
        end
        memory.logs[who] = retrospect("log", record, best, who, other, interruption)
        if not interrupted then
            memory.after[who] = retrospect("after.send", record, best, who, other)
            memory.callback[who] = lineId("before.callback", act.action, viewpoint(act, who),
                tone(record.voices and record.voices[who]))
        end
    end
    state.selection = memory
    return memory
end

local free = {
    ["before.hint"] = "sender", ["before.suggest"] = "sender", ["before.play"] = "sender",
    ["before.close"] = "sender", ["before.ack"] = "sender", ["before.yes"] = "recipient",
    ["before.later"] = "recipient", ["before.no"] = "recipient",
}
local replies = {["after.echo"] = true, ["after.ask"] = true, ["after.end"] = true}
local base = {}
for action, venues in pairs(Catalog.contexts) do
    base[action] = action
    for _, contexts in pairs(venues) do
        for _, context in ipairs(contexts) do base[context[1]] = action end
    end
end

function M.baseAction(moment)
    return base[moment]
end

function M.validPhone(id)
    if type(id) ~= "string" then return false end
    local turn, moment, side, focus = id:match("^([a-z]+%.[a-z]+)%.([%w_]+)%.([a-z]+)%.([%w_%-]+)$")
    local voice = voices[focus] or focus == "plain"
    if free[turn] then return moment == "free" and side == free[turn] and voice end
    if side ~= "actor" and side ~= "target" then return false end
    if turn == "before.callback" or replies[turn] then return Catalog.contexts[moment] ~= nil and voice end
    if turn ~= "after.send" or not base[moment] then return false end
    if voice then return true end
    if base[moment] ~= moment then return special(moment, focus) end
    return events[focus] == true or Catalog.moodlets[focus] ~= nil and not blocked[Catalog.moodlets[focus]]
end

function M.phone(turn, voice, memory, sender)
    if free[turn] then return lineId(turn, "free", free[turn], tone(voice)) end
    if not memory or not viewpoint(memory, sender) then return end
    if turn == "before.callback" then return memory.callback[sender] end
    if turn == "after.send" then return memory.after[sender] end
    if replies[turn] and memory.after[sender] then
        return lineId(turn, memory.action, viewpoint(memory, sender), tone(voice))
    end
end

return M
