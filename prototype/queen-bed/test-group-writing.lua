-- SPDX-License-Identifier: GPL-3.0-only
-- A roster is not evidence of contact. Exercise the actual ledger, writing
-- selector and speech acknowledgments with fake native records and phones.
local Ledger = require("EncounterLedger")
local writes, sent, bubbles, actors, now
local function actor(id) return actors[id] end
local function busy() return false end

inzoi = {
    EB1GrowthStep = {Adult = 1},
    EB2ComponentType = {Relationship = "relationship"},
    FB2TimeManager = {StaticGetCurrentTicks = function() return now end},
}
package.loaded.WitnessNative = {
    hasTrait = function(p, trait) return p.nature == trait end,
    isGhost = function() return false end,
}
package.loaded.NpcInitiative = {
    canAct = function() return true end,
    isSimulationRunning = function() return true end,
}
package.loaded.GameplayDiagnostics = {
    record = function() end,
    errorCode = function() return "native_error" end,
}
package.loaded.EncounterPhone = {
    send = function(from, to, id, choices)
        sent[#sent + 1] = {from=from.id, to=to.id, id=id, choices=choices}
        return {attempted=true, code="sent"}
    end,
}

local Writing = require("EncounterWriting")
local Memory = require("EncounterMemory")
local function person(id, nature)
    local p = {id=id, nature=nature}
    function p:GetGrowthStep() return inzoi.EB1GrowthStep.Adult end
    function p:GetEntityId() return {Value=tonumber(self.id)} end
    function p:GetLocation() return {X=tonumber(self.id)*500, Y=0, Z=0} end
    function p:GetComponent(kind)
        assert(kind == "relationship")
        return {TryAddRelationshipRecordData = function(_, partner, row)
            local edge = id .. ">" .. tostring(partner.Value)
            writes[#writes + 1] = {edge=edge, row=row}
            return true
        end}
    end
    return p
end

local function action(name, source, target, performer)
    return {type=name, actor=source, target=target, performer=performer or source}
end

local function session(count, actions, completed, poses)
    now = 1000000000
    Writing.reset(2) -- Pair 1/3 opens an exchange, 1/2 gets a remark.
    writes, sent, bubbles, actors = {}, {}, {}, {}
    local attempt = {initiator="1", partner="2", kind="sofa.pair", sessionSpeech=true,
        actionDefinitions={
            vaginal_sex={sexual_activity="coital"},
            vaginal_fingering={sexual_activity="penetrative_non_coital"},
            handjob={sexual_activity="non_penetrative"},
            unknown={sexual_activity="non_penetrative"},
        }}
    local ids, people, tasks = {}, {}, {}
    for i, nature in ipairs({"Artist", "Dreamer", "Perfectionist", "Leader"}) do
        if i > count then break end
        local id = tostring(i)
        actors[id], ids[i] = person(id, nature), id
        -- Snapshot order differs from the ledger order.
        people[count + 1 - i] = {role=string.char(96+i), id=id}
        tasks[i] = {participant_id=id, task_id="excitement", completions=0}
    end
    local record = Ledger.new("req", "client", attempt, ids)
    attempt.encounter = record
    local facts = {playing_seconds=30, stop_reason="ok", stop_origin={source="framework"}, cleanup_complete=true,
        played_scenes={{node_id="group", actions=actions}},
        visited_scenes={{node_id="group", revision=1, playing_seconds=30}}}
    local seq = 0
    local function observe(phase, who)
        seq = seq + 1
        local s = {id="session", request_id="req", addon_id="hzoi.gameplay", addon_client_id="client",
            phase=phase, revision=1, event_index=seq, node_id="group",
            participants=people, actions=actions, task_state=tasks, result_facts=facts,
            tags={"eye_contact"}, participant_tags=poses, focused=true, game_scale=1}
        if who then
            tasks[tonumber(who)].completions = 1
            s.name, s.participant_id = "task_completed", who
            s.task = {id="excitement", completion_index=1}
        end
        local accepted, complete = Ledger.observe(record, s, function() end)
        assert(accepted and complete)
        Writing.observe(attempt, s, actor)
        return s, complete
    end
    local function request(_, _, op, args)
        assert(op == "queue_speech" and args.session_id == "session")
        bubbles[#bubbles + 1] = args
        Writing.speechEvent({attempt}, {id="session", key=args.key, ticket="t"..#bubbles, line_index=#args.lines})
    end
    local function speak(seconds)
        for _ = 1, seconds do Writing.speak(attempt, 1, request) end
    end
    local function finish(reason)
        if reason == "interrupted" then
            facts.stop_reason = "addon_requested"
            facts.stop_origin = {addon_id="hzoi.gameplay", client_id="client", reason="witness_sighting"}
        elseif reason == "incomplete" then
            facts.cleanup_complete = false
        end
        local s, complete = observe("ended")
        local result = Ledger.finish(record, s, complete)
        assert(result.apply_outcome == (reason ~= "incomplete"))
        Writing.finish(attempt, s, result, actor)
        Writing.finish(attempt, s, result, actor)
    end
    observe("playing", completed)
    return speak, finish, function(who) observe("playing", who) end
end

local function checkLogs(expected, linked)
    local seen = {}
    for _, w in ipairs(writes) do
        local edge = assert(expected[w.edge], "Invented relationship "..w.edge)
        assert(not seen[w.edge], "Duplicate relationship log "..w.edge)
        assert(w.row:find("HZoiGameplay_log_"..edge.."_", 1, true) == 1, w.edge.." "..w.row)
        assert(w.row:match("_linked_(%w+)$") == (linked or {})[w.edge], "Incorrect completion attribution "..w.row)
        seen[w.edge] = true
    end
    for edge in pairs(expected) do assert(seen[edge], "Missing relationship log "..edge) end
end

local function manual(from, to)
    local n = #sent
    assert(Writing.manual(from, to, actor, busy) == "sent" and #sent == n + 1)
    local msg = sent[#sent]
    assert(msg.from == from and msg.to == to and Memory.validPhone(msg.id))
    return msg
end

local function followup(from, to, act, side)
    local msg = manual(from, to)
    assert(msg.id:find("after.send."..act.."."..side..".", 1, true) == 1, msg.id)
    local opposite = side == "actor" and "target" or "actor"
    local suffix = "."..act.."."..opposite.."."..actors[to].nature
    assert(msg.choices.positive == "after.echo"..suffix)
    assert(msg.choices.normal == "after.ask"..suffix)
    assert(msg.choices.negative == "after.end"..suffix)
    assert(msg.choices.ack == "after.ack_echo.free.sender."..actors[from].nature)
end

local function noMemory(from, to)
    local msg = manual(from, to)
    assert(msg.id:match("^before%.%w+%.free%.sender%."), "Unexpected memory "..msg.id)
end

local main = {
    action("vaginal_sex", "a", "b"), action("vaginal_sex", "a", "b", "b"),
    action("vaginal_fingering", "a", "c"),
}
local expected = {
    ["1>2"]="vaginal_sex_actor", ["2>1"]="vaginal_sex_target",
    ["1>3"]="vaginal_fingering_actor", ["3>1"]="vaginal_fingering_target",
}

do
    local speak, finish = session(3, main, "1") -- Two simultaneous actions leave 1's completion ambiguous.
    speak(2)
    assert(#bubbles == 0)
    speak(1)
    assert(#bubbles == 1)
    speak(15)
    assert(#bubbles == 1)
    speak(9)
    assert(#bubbles == 2 and bubbles[1].key ~= bubbles[2].key)
    -- Both retain their natures on their own side of this action.
    local turns = bubbles[1].lines
    assert(#turns == 2)
    local replies = {
        [""] = "steady", _feeling = "sensation", _reaction = "yes",
    }
    local variant = turns[1].row:match("^HZoiGameplay_live_ask_vaginal_fingering_target_Perfectionist(.*)$")
    assert(turns[2].row == "HZoiGameplay_live_reply_vaginal_fingering_actor_Artist_" .. assert(replies[variant]))
    assert(bubbles[2].lines[1].row == "HZoiGameplay_live_remark_vaginal_sex_target_Dreamer")
    local heard = {}
    for _, request in ipairs(bubbles) do
        local lines = request.lines
        assert(#lines == 1 or #lines == 2)
        local first = lines[1]
        local partner = first.speaker_id == "1" and first.target_id or first.speaker_id
        assert(not heard[partner], "The second pair never spoke")
        heard[partner] = true
        for index, line in ipairs(lines) do
            local suffix = assert(expected[line.speaker_id..">"..line.target_id])
            local turn = #lines == 1 and "remark" or index == 1 and "ask" or "reply"
            assert(line.row:find("HZoiGameplay_live_"..turn.."_"..suffix.."_", 1, true) == 1, line.row)
            if index == 2 then
                assert(line.speaker_id == first.target_id and line.target_id == first.speaker_id)
            end
        end
    end
    assert(heard["2"] and heard["3"])
    speak(300)
    assert(#bubbles >= 14)
    local last
    for _, turn in ipairs(bubbles) do
        local line = turn.lines[1]
        local partner = line.speaker_id == "1" and line.target_id or line.speaker_id
        assert(heard[partner] and partner ~= last, "Rotate only pairs sharing an action")
        last = partner
    end
    finish()
    checkLogs(expected)
    followup("1", "2", "vaginal_sex", "actor")
    followup("3", "1", "vaginal_fingering", "target")
    noMemory("2", "3")
end

do
    -- Only 2 has an unambiguous completion. Both invited partners can
    -- follow up independently, including without a manual phone request.
    local _, finish = session(3, main, "2")
    finish()
    checkLogs(expected, {["1>2"]="partner", ["2>1"]="self"})
    now = now + 90*600000000
    Writing.tick(1, actor, busy)
    Writing.tick(1, actor, busy)
    assert(#sent == 2)
    local remaining = {["2"]="vaginal_sex.target.linked_self", ["3"]="vaginal_fingering.target.Perfectionist"}
    for _, msg in ipairs(sent) do
        assert(msg.to == "1" and msg.id == "after.send."..assert(remaining[msg.from]), msg.id)
        assert(msg.choices.ack == "after.ack_echo.free.sender."..actors[msg.from].nature)
        remaining[msg.from] = nil
    end
    assert(not next(remaining))
end

do
    -- Everyone completed, but 1's simultaneous acts prevent assigning
    -- their completion to either private exchange.
    local _, finish, complete = session(3, main, "1")
    complete("2")
    complete("3")
    finish()
    followup("2", "1", "vaginal_sex", "target")
    followup("1", "3", "vaginal_fingering", "actor")
end

do
    -- Both completions on 1/2 are unambiguous. The separate 3/4
    -- conversation keeps the original choices even in the same visit.
    local _, finish, complete = session(4, {main[1], action("handjob", "c", "d")}, "1")
    complete("2")
    complete("3")
    finish()
    local msg = manual("1", "2")
    assert(msg.id == "after.send.vaginal_sex.actor.linked_both")
    assert(msg.choices.positive == "mutual.praise.vaginal_sex.target.Dreamer")
    assert(msg.choices.ack == "mutual.ack_praise.free.sender.Artist")
    followup("4", "3", "handjob", "target")
end

do
    -- No contact with 4. A performer, missing role or unsupported act
    -- cannot establish another relationship or make 4's completion shared.
    local _, finish = session(4, {main[1], main[3], action("vaginal_fingering", "a", "c", "d"),
        action("unknown", "b", "d"), action("handjob", "b", "missing"), action("handjob", "d", "d")}, "4")
    finish()
    checkLogs(expected)
    noMemory("4", "1")
    noMemory("2", "4")
    followup("2", "1", "vaginal_sex", "target")
    followup("1", "3", "vaginal_fingering", "actor")
end

do
    -- The initiator is not on this edge. Scene-wide eye contact and a
    -- different pair's waist hold cannot justify a sofa-specific line.
    local _, finish = session(3, {action("handjob", "b", "c"), action("holding_waist", "a", "b")})
    finish()
    checkLogs({["2>3"]="handjob_actor", ["3>2"]="handjob_target"})
    followup("2", "3", "handjob", "actor")
    noMemory("1", "2")
end

do
    -- A pose relative to "the partner" names nobody in a larger group.
    -- The explicit hand-to-hand gesture is genuine, but insufficient.
    local _, finish = session(3, {main[1], main[3], action("holding_hand", "b", "a")},
        nil, {b={"hand_over_partner_hand","lap","facing_away"}})
    finish()
    checkLogs(expected)
end

do
    local _, finish = session(3, main)
    finish("interrupted")
    checkLogs(expected)
    noMemory("1", "2")
    noMemory("3", "1")
end

do
    local _, finish = session(3, main)
    finish("incomplete")
    assert(#writes == 0)
    noMemory("1", "2")
    noMemory("1", "3")
end

print("Group speech, pair-specific relationship logs, phone replies, evidence and interruptions passed.")
