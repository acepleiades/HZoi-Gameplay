-- SPDX-License-Identifier: GPL-3.0-only
-- One small evidence cache per ledger record. No entity handles, gameplay rolls,
-- native writes, polling or session control. All responses contain catalog IDs.
local Client = require("SceneZOIAddon.Client")
local Catalog = require("MemoryCatalog")
local Selection = require("DialogueSelection")
local M = {}

local voices = {}
for _, trait in ipairs(Catalog.voices) do voices[trait] = true end

function M.voice(hasTrait)
    for _, trait in ipairs(Catalog.voices) do
        if hasTrait(trait) then return trait end
    end
    return "plain"
end

-- Capture once per participant. Phone and retrospective voices stay nature-only.
function M.characteristics(hasTrait)
    local traits = {}
    for _, key in ipairs(Catalog.characteristics) do
        if hasTrait(key) then traits[#traits + 1] = key end
    end
    return traits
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

-- These poses point at an unspecified partner. In a larger roster the
-- speaker can be facing one person while sharing an action with another.
local relativePose = {
    behind_partner=true, facing_partner=true, facing_away=true, lap=true, on_top=true,
    hand_over_partner_hand=true, leg_over_partner_leg=true, straddling_partner=true,
}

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
            for _, tag in ipairs(tags) do
                if not node.group or not relativePose[tag] then facts[side .. ":" .. tag] = true end
            end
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
local aliases = {deep_throating = "fellatio", anal_licking = "anilingus"}
local cues = {groping_breast = true, groping_butt = true, groping_testicles = true,
    sucking_nipple = true, licking_nipple = true}
local function describe(record, snapshot, definitions)
    local node = {
        roles = Client.roles(snapshot), actions = Client.actions(snapshot),
        tags = snapshot.tags, participant_tags = snapshot.participant_tags,
        group = #record.participants > 2,
    }
    local acts, distinct, involved = {}, {}, {}
    -- Scene-wide cues like eye contact do not identify a pair in a group.
    if node.group then node.tags = nil end
    for _, row in ipairs(node.actions) do
        local def = definitions[row.type]
        local a, b = row.actor, row.target
        if def and activities[def.sexual_activity] and a ~= b
            and record.completions[a] and record.completions[b] then
            local action = aliases[row.type] or row.type
            if Catalog.mutual[action] and b < a then a, b = b, a end
            local key = action .. ":" .. a .. ":" .. b
            if not distinct[key] and not cues[action] then
                distinct[key] = true
                -- Even an unsupported primary act can make credit ambiguous.
                involved[a], involved[b] = (involved[a] or 0) + 1, (involved[b] or 0) + 1
                if Catalog.contexts[action] then
                    local act = {action = action, actor = a, target = b, key = key, pair = Selection.key(a,b)}
                    act.moments = moments(act, node, venue(record))
                    acts[#acts + 1] = act
                end
            end
        end
    end
    for _, act in ipairs(acts) do
        act.unique = {[act.actor] = involved[act.actor] == 1, [act.target] = involved[act.target] == 1}
    end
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
    if #record.participants < 2 or type(definitions) ~= "table"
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
    state.live, state.speak = v, snapshot.game_scale ~= 0
    if snapshot.name == "task_completed" and snapshot.task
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
function M.reset(seed)
    Selection.reset(seed)
    recent, pools = {}, {}
end

local function history(channel, who, other)
    local key = channel .. ":" .. who .. ":" .. other
    local last = recent[key]
    if not last then
        last = {}
        recent[key], pools[#pools + 1] = last, key
        if #pools > 96 then recent[table.remove(pools, 1)] = nil end
    end
    return last
end

local function ageIn(last, id)
    for i, value in ipairs(last) do if value == id then return i end end
end

local function selectId(last, choices)
    local chosen, oldest = choices[1], 4
    for _, candidate in ipairs(choices) do
        local age = ageIn(last, candidate) or 0
        if age < oldest then chosen, oldest = candidate, age end
        if age == 0 then break end
    end
    return chosen
end

local function rememberId(last, id)
    last[#last + 1] = id
    if #last > 3 then table.remove(last, 1) end
end

local function pick(channel, who, other, choices)
    local last = history(channel, who, other)
    local chosen = selectId(last, choices)
    if chosen then rememberId(last, chosen) end
    return chosen
end

local function lineId(turn, moment, side, focus)
    return turn .. "." .. moment .. "." .. side .. "." .. focus
end

function M.live(record, speaker, exchange, served)
    local state = record.memory
    if not state or not state.live or not state.speak or record.ended then return end
    return Selection.choose(record, state.live.acts, served, speaker, exchange)
end

M.delivered = Selection.delivered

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
local function selectVisits(record, snapshot)
    local state = record.memory
    local facts = snapshot.result_facts or {}
    local played, groups, ordered = {}, {}, {}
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
            local active = {}
            for _, act in ipairs(acts) do
                local resolved, completed = act, {}
                if v then
                    for _, observed in ipairs(v.acts) do
                        if observed.key == act.key then
                            resolved = observed
                            for id in pairs(v.completed) do
                                if act.unique[id] and observed.unique[id] then completed[id] = true end
                            end
                            break
                        end
                    end
                end
                local linked = next(completed) ~= nil
                if linked or seconds >= 2 then
                    local group = groups[act.pair]
                    if not group then
                        group = {totals = {}, options = {}, completed = {}}
                        groups[act.pair], ordered[#ordered + 1] = group, group
                    end
                    -- Preserve pair evidence across visits without changing
                    -- which completions are linked to the remembered act.
                    for id in pairs(completed) do group.completed[id] = true end
                    local total = group.totals[act.key]
                    if not total then
                        total = {seconds = 0}
                        group.totals[act.key], group.options[#group.options + 1] = total, total
                    end
                    total.seconds = total.seconds + math.min(seconds, 30)
                    if not total.linked or linked then
                        total.act, total.completed = resolved, completed
                        total.linked, total.index = linked, index
                        total.returned = not facts.history_truncated and total.last and total.changed
                            and total.last < total.changed and total.changed < index
                    end
                    total.last = index
                    active[group] = active[group] or {}
                    active[group][act.action] = true
                end
            end
            -- Finish reading the whole visit before marking an intervening
            -- activity. Simultaneous actions may arrive in either order.
            for group, names in pairs(active) do
                local first = next(names)
                local multiple = next(names, first) ~= nil
                for _, prev in ipairs(group.options) do
                    if prev.last ~= index and (multiple or first ~= prev.act.action) then
                        prev.changed = index
                    end
                end
            end
        end
    end
    for _, group in ipairs(ordered) do
        for _, value in ipairs(group.options) do
            if stronger(value, group.best) then group.best = value end
        end
    end
    return ordered
end

local function moodlet(buff)
    if type(buff) ~= "string" then return end
    local key = buff:gsub("^HZoiGameplay_", ""):gsub("_Romantic$", "")
    if Catalog.moodlets[key] or Catalog.shared[key] then return key end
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
    -- Gameplay moodlets summarize the entire roster. Never project a third
    -- participant's outcome onto a private conversation.
    local chosen = #record.participants == 2 and record.memoryOutcomes and record.memoryOutcomes[who] or {}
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
        if result and Catalog.shared[result] then
            -- Preserve the winning trait's priority while sharing its writing.
            add(Catalog.shared[result])
        elseif result and not ordinary then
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
    if turn == "after.send" then
        -- Drafts can expire or never leave the phone. Commit recency only on send.
        local last = history(turn, who, other)
        if #last == 0 then return choices[1] end
        local available = {}
        for _, id in ipairs(choices) do
            if not ageIn(last, id) then available[#available + 1] = id end
        end
        if #available > 0 then return available[Selection.draw(act.pair, #available)] end
        return selectId(last, choices)
    end
    return pick(turn, who, other, choices)
end

local function memoryFor(record, best, reason, incidents)
    local act = best.act
    local memory = {action = act.action, actor = act.actor, target = act.target,
        moments = act.moments, logs = {}, after = {}, callback = {}}
    local interrupted = reason == "witness_sighting" or reason == "caught_by_partner" or #incidents > 0
    for _, who in ipairs({act.actor, act.target}) do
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
    return memory
end

-- A phone thread can remember another real moment, but its three replies
-- must all refer to the same action as the sender, from the opposite side.
local function otherMoment(record, group, memory)
    local count = #group.options
    if count < 2 then return end
    local first = Selection.draw(group.best.act.pair, count)
    local best, least
    -- Either partner can text first. Keep the original random pick unless
    -- one of its openers was sent recently. Never change the log selection.
    for offset = 0, count - 1 do
        local choice = group.options[(first - 1 + offset) % count + 1]
        local act = choice.act
        local a, b = act.actor, act.target
        local thread = memory
        if choice ~= group.best then
            thread = {action = act.action, actor = a, target = b, after = {}}
            thread.after[a] = retrospect("after.send", record, choice, a, b)
            thread.after[b] = retrospect("after.send", record, choice, b, a)
        end
        local age = (ageIn(history("after.send", a, b), thread.after[a]) or 0)
                  + (ageIn(history("after.send", b, a), thread.after[b]) or 0)
        if not least or age < least then best, least = thread, age end
        if least == 0 then break end
    end
    if best ~= memory then return best end
end

local function bothCompleted(record, group)
    local act = group.best.act
    for _, id in ipairs({act.actor, act.target}) do
        if (record.completions[id].excitement or 0) == 0 then return false end
        -- In a larger roster, a ledger count alone cannot tell us who
        -- shared that completion. Require a verified link for each Zoi.
        if #record.participants > 2 and not group.completed[id] then return false end
    end
    return true
end

function M.finish(record, snapshot, result)
    local state = record.memory
    if not state or not result.apply_outcome or record.session_id ~= (snapshot.session_id or snapshot.id) then return end
    if state.finished then return state.selection end
    state.live, state.finished = nil, true
    local reason = (result.stop_origin or {}).reason
    local incidents = record.witnessPolicy and record.witnessPolicy.incidents or {}
    local memories = {}
    for _, group in ipairs(selectVisits(record, snapshot)) do
        local memory = memoryFor(record, group.best, reason, incidents)
        if next(memory.after) then
            memory.follow = otherMoment(record, group, memory)
            local thread = memory.follow or memory
            thread.bothCompleted = bothCompleted(record, group)
        end
        memories[#memories + 1] = memory
    end
    if #memories > 0 then state.selection = memories end
    return state.selection
end

function M.sent(who, other, id)
    rememberId(history("after.send", who, other), id)
end

local free = {
    ["before.hint"] = "sender", ["before.suggest"] = "sender", ["before.play"] = "sender",
    ["before.close"] = "sender", ["before.ack"] = "sender",
    ["before.ack_later"] = "sender", ["before.ack_no"] = "sender", ["before.yes"] = "recipient",
    ["before.later"] = "recipient", ["before.no"] = "recipient",
    ["after.ack_echo"] = "sender", ["after.ack_ask"] = "sender", ["after.ack_end"] = "sender",
    ["mutual.ack_praise"] = "sender", ["mutual.ack_tease"] = "sender", ["mutual.ack_challenge"] = "sender",
}
M.followupTurns = {
    after = {positive="after.echo", normal="after.ask", negative="after.end", ack="after.ack_echo"},
    mutual = {positive="mutual.praise", normal="mutual.tease", negative="mutual.challenge", ack="mutual.ack_praise"},
}

-- An ordinary sighting or low hygiene can still be the subject of one
-- sender's text after both finished. Keep the original replies for those.
local positiveOutcomes = {all_completed=true, all_furniture=true, self_completed=true}
function M.mutualTopic(id)
    local focus = id and id:match("%.([%w_%-]+)$")
    return voices[focus] or focus == "plain" or events[focus] or positiveOutcomes[Catalog.moodlets[focus]]
end

local replies = {}
for family, turns in pairs(M.followupTurns) do
    replies[turns.positive], replies[turns.normal], replies[turns.negative] = family, family, family
end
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
    local turn, moment, side, focus = id:match("^([a-z]+%.[a-z_]+)%.([%w_]+)%.([a-z]+)%.([%w_%-]+)$")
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
    -- Keep the remembered act and perspective, but speak in the current
    -- sender's voice so the native reply acknowledgement matches the opener.
    if turn == "before.callback" then
        if not (memory.callback and memory.callback[sender]) then return end
        return lineId(turn, memory.action, viewpoint(memory, sender), tone(voice))
    end
    if turn == "after.send" then return memory.after[sender] end
    if replies[turn] and memory.after[sender] and (replies[turn] ~= "mutual" or memory.bothCompleted) then
        return lineId(turn, memory.action, viewpoint(memory, sender), tone(voice))
    end
end

return M
