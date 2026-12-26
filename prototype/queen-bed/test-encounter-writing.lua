-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise the preview through real ledger snapshots and the memory selector.
-- Only the native boundary, policy queries, diagnostics and transport are stubbed.
local Ledger = require("EncounterLedger")
local minute, now, running, polls = 600000000, 0, true, 0
local sent, writes, bubbles, diagnostics = {}, {}, {}, {}
local eligible, autonomous, phoneBlock, throwSend = true, true
local actors, occupied = {}, {}
local function actor(id) return actors[id] end
local function busy(id) return occupied[id] end
local function person(id, nature, x)
    local p = {id = id, nature = nature, x = x}
    function p:GetGrowthStep() return inzoi.EB1GrowthStep.Adult end
    function p:GetEntityId() return {Value = tonumber(self.id)} end
    function p:GetLocation() return {X = self.x, Y = 0, Z = 0} end
    function p:GetComponent(kind)
        assert(kind == "relationship")
        return {TryAddRelationshipRecordData = function(_, partner, row)
            if p.error then error("Relationship unavailable") end
            writes[#writes + 1] = {owner = p.id, partner = tostring(partner.Value), row = row}
            return true
        end}
    end
    return p
end

inzoi = {
    EB1GrowthStep = {Adult = 1}, EB2ComponentType = {Relationship = "relationship"},
    FB2TimeManager = {StaticGetCurrentTicks = function() return now end},
}
package.loaded.WitnessNative = {
    hasTrait = function(p, trait)
        p.traitCalls = (p.traitCalls or 0) + 1
        return p.nature == trait or p.extra == trait
    end,
    isGhost = function(p) return p.ghost == true end,
}
package.loaded.NpcInitiative = {
    canAct = function() return autonomous end,
    isSimulationRunning = function() polls = polls + 1; return running end,
}
package.loaded.GameplayDiagnostics = {
    record = function(event, detail) diagnostics[event] = detail end,
    errorCode = function() return "native_error" end,
}
package.loaded.EncounterPhone = {
    send = function(sender, recipient, id, choices)
        if throwSend then error("Native send failed") end
        if not eligible then return {attempted = false, code = "relationship"} end
        if phoneBlock then return {attempted = false, code = phoneBlock} end
        sent[#sent + 1] = {sender = sender.id, recipient = recipient.id, id = id, choices = choices}
        return {attempted = true, code = "sent", choices = choices ~= nil}
    end,
}

local Writing = require("EncounterWriting")
local function reset()
    Writing.reset(3) -- Exercise partial delivery with actor 1 opening an exchange.
    actors = {["1"] = person("1", "Artist", 0), ["2"] = person("2", "Dreamer", 400)}
    sent, writes, diagnostics, bubbles, occupied = {}, {}, {}, {}, {}
    now, running, eligible, autonomous, phoneBlock, throwSend = 0, true, true, true, nil, false
end
local function tick(minutes)
    now = minute * minutes
    Writing.tick(1, actor, busy)
end
local function manual(sender, recipient)
    return Writing.manual(sender or "1", recipient or "2", actor, busy)
end
local function request(_, _, operation, args)
    assert(operation == "queue_speech" and args.priority == 10 and args.expires_in == 4)
    assert(not args.background and not args.hold_tasks and not args.handoff_seconds)
    bubbles[#bubbles + 1] = args
end

local hand = {type = "handjob", actor = "a", target = "b", performer = "a"}
local hold = {type = "holding_waist", actor = "b", target = "a", performer = "b"}
local function session(counts, simple)
    local actions = simple and {hand} or {hand, hold}
    local attempt = {initiator = "1", partner = "2", kind = "sofa.pair", sessionSpeech = true,
        actionDefinitions = {handjob = {sexual_activity = "non_penetrative"}}}
    local record = Ledger.new("req", "client", attempt, {"1", "2"})
    attempt.encounter = record
    local facts = {playing_seconds = 0, visited_scenes = {}, played_scenes = {},
        stop_reason = "ok", stop_origin = {source = "framework"}, cleanup_complete = true}
    local seq, scene = 0, "activity"
    local function observe(mode, focus, scale)
        seq = seq + 1
        if mode == "visit" then
            facts.playing_seconds = facts.playing_seconds + 8
            facts.visited_scenes[#facts.visited_scenes + 1] = {node_id = scene, revision = seq, playing_seconds = 8}
            facts.played_scenes[1] = {node_id = scene, actions = actions}
        end
        local s = {id = "sid", request_id = "req", addon_client_id = "client", addon_id = "hzoi.gameplay",
            event_index = seq, revision = seq, node_id = scene, phase = mode == "end" and "ended" or "playing",
            participants = {{role = "a", id = "1"}, {role = "b", id = "2"}},
            actions = actions, result_facts = facts, tags = simple and {} or {"eye_contact"}, focused = focus ~= false,
            task_state = {{participant_id = "1", task_id = "excitement", completions = counts and counts[1] or 1},
                {participant_id = "2", task_id = "excitement", completions = counts and counts[2] or 1}}, game_scale = scale or 1}
        local accepted, complete = Ledger.observe(record, s, function() end)
        assert(accepted and complete)
        Writing.observe(attempt, s, actor)
        return s
    end
    local function speak(seconds)
        for _ = 1, seconds do Writing.speak(attempt, 1, request) end
    end
    local function finish(cleanup)
        facts.cleanup_complete = cleanup ~= false
        local s = observe("end")
        local result = Ledger.finish(record, s, true)
        if record.memoryOutcomes and not counts then
            record.memoryOutcomes["1"] = {outcome = "HZoiGameplay_PerfectImprovisation"}
            record.memoryOutcomes["2"] = {outcome = "HZoiGameplay_TheWorldWentQuiet"}
        end
        Writing.finish(attempt, s, result, actor)
        Writing.finish(attempt, s, result, actor)
    end
    observe("visit")
    return attempt, observe, speak, finish
end

local function nextTurn(speak)
    local n = #bubbles
    for delay = 1, 24 do
        speak(1)
        if #bubbles > n then
            assert(#bubbles == n + 1 and delay >= 16)
            return bubbles[#bubbles], delay
        end
    end
    error("No speech after 24 seconds of playback")
end

reset()
do
    local attempt, observe, speak, finish = session()
    speak(2)
    running = false
    speak(5)
    running = true
    observe("refresh", true, 0)
    speak(10)
    assert(#bubbles == 0)
    observe("refresh")
    speak(1)
    local first = assert(bubbles[1])
    assert(first.revision == 3 and #first.lines == 2)
    assert(first.lines[1].speaker_id == "1" and first.lines[1].row == "HZoiGameplay_live_ask_sofa_handjob_actor_Artist")
    assert(first.lines[2].speaker_id == "2" and first.lines[2].row == "HZoiGameplay_live_reply_sofa_handjob_target_Dreamer")
    Writing.speechEvent({attempt}, {key = first.key, session_id = "other", line_index = 1})
    assert(not diagnostics.ambient_status)
    Writing.speechEvent({attempt}, {key = first.key, session_id = "sid", line_index = 2})
    assert(diagnostics.ambient_status.delivered == 2)
    observe("visit")
    nextTurn(speak)
    assert(#bubbles == 2 and bubbles[2].revision == 4)
    observe("visit")
    nextTurn(speak)
    assert(#bubbles == 3 and bubbles[3].revision == 5)
    finish()
    speak(30)
    assert(#bubbles == 3)
    assert(#writes == 2 and writes[1].owner == "1" and writes[1].partner == "2")
    assert(writes[1].row == "HZoiGameplay_log_sofa_handjob_actor_PerfectImprovisation")
    assert(writes[2].owner == "2" and writes[2].partner == "1")
    assert(writes[2].row == "HZoiGameplay_log_sofa_handjob_target_TheWorldWentQuiet")
    assert(manual("2", "1") == "sent" and sent[1].id == "after.send.sofa_handjob.target.TheWorldWentQuiet")
    assert(sent[1].choices.positive == "mutual.praise.handjob.actor.Artist")
    assert(sent[1].choices.normal == "mutual.tease.handjob.actor.Artist")
    assert(sent[1].choices.negative == "mutual.challenge.handjob.actor.Artist")
    assert(sent[1].choices.ack == "mutual.ack_praise.free.sender.Dreamer")
    tick(95)
    assert(#sent == 1, "Manual follow-up consumed the pending draft")
    -- A changed or temporarily unavailable trait must not invalidate the
    -- phone's sender acknowledgement or get stuck on the same failed turn.
    actors["1"].nature = "Dreamer"
    assert(manual() == "sent" and sent[2].id == "before.callback.handjob.actor.Dreamer")
    assert(sent[2].choices.ack == "before.ack.free.sender.Dreamer")
    actors["1"].nature = "Artist"
    local remaining = {hint=true, play=true, suggest=true, close=true}
    for _ = 1,4 do
        assert(manual() == "sent")
        local name = sent[#sent].id:match("^before%.(%w+)%.free%.sender%.Artist$")
        assert(remaining[name], "Use all four styles before repeating")
        remaining[name] = nil
        assert(manual() == "sent" and sent[#sent].id == "before.callback.handjob.actor.Artist")
    end
end

-- An opener without a moodlet can cover several outcomes. Choose replies
-- from the two ledger entries and the partners' voices at dispatch.
for _, counts in ipairs({{0,0}, {1,0}, {0,1}, {1,1}}) do
    reset()
    local _, _, _, finish = session(counts)
    finish()
    actors["1"].nature, actors["2"].nature = "Helper", nil
    assert(manual() == "sent" and sent[1].id == "after.send.sofa_handjob.actor.Artist")
    local choices = sent[1].choices
    if counts[1] == 1 and counts[2] == 1 then
        assert(choices.positive == "mutual.praise.handjob.target.plain")
        assert(choices.normal == "mutual.tease.handjob.target.plain")
        assert(choices.negative == "mutual.challenge.handjob.target.plain")
        assert(choices.ack == "mutual.ack_praise.free.sender.Helper")
    else
        assert(choices.positive == "after.echo.handjob.target.plain")
        assert(choices.normal == "after.ask.handjob.target.plain")
        assert(choices.negative == "after.end.handjob.target.plain")
        assert(choices.ack == "after.ack_echo.free.sender.Helper")
    end
end

-- Both completed, but the sender is talking about being seen or feeling
-- unclean. Keep those specific messages and their original branches.
for _, topic in ipairs({"NowhereToHide", "PlayedItCool", "CouldUseAShower"}) do
    reset()
    local attempt, _, _, finish = session({1,1})
    local field = topic == "CouldUseAShower" and "outcome" or "witness"
    attempt.encounter.memoryOutcomes["1"] = {[field] = "HZoiGameplay_" .. topic}
    finish()
    assert(manual() == "sent" and sent[1].id:match("%." .. topic .. "$"))
    assert(sent[1].choices.positive == "after.echo.handjob.target.Dreamer")
    assert(sent[1].choices.ack == "after.ack_echo.free.sender.Artist")
end

reset()
do
    local attempt, observe, speak = session()
    observe("refresh", false)
    speak(2)
    observe("refresh", true)
    speak(1)
    assert(#bubbles == 1 and bubbles[1].revision == 3)
    observe("refresh", false)
    nextTurn(speak)
    assert(#bubbles == 2 and bubbles[2].revision == 4)
    -- A dropped status cannot keep an old key alive forever.
    Writing.speechEvent({attempt}, {key=bubbles[1].key, id="sid", ticket="old", line_index=1})
    assert(not diagnostics.ambient_status)
    for _, state in ipairs({"expired", "cancelled", "failed", "finished"}) do
        local turn = bubbles[#bubbles]
        Writing.speechEvent({attempt}, {key=turn.key, id="sid", ticket=turn.key,
            state=state, line_index=state == "finished" and #turn.lines or 0})
        assert(diagnostics.ambient_status.status == state and not attempt.encounter.preview.pending)
        nextTurn(speak)
    end
end

for _, reason in ipairs({"speech_off", "witness_stop", "missing"}) do
    reset()
    if reason == "missing" then actors["2"] = nil end
    local attempt, _, speak, finish = session()
    if reason == "speech_off" then attempt.sessionSpeech = false end
    if reason == "witness_stop" then attempt.encounter.witnessPolicy = {stopRequested = true} end
    speak(30)
    assert(#bubbles == 0, "Unexpected speech for " .. reason)
    if reason == "missing" or reason == "speech_off" then
        finish()
        assert(#writes == (reason == "missing" and 0 or 2))
    end
end

-- A lost send has no status callback. Wait a normal interval before the
-- next request and keep the unheard turn available under a fresh key.
reset()
do
    local attempt, _, speak = session()
    speak(2)
    local lost
    local ok = pcall(Writing.speak, attempt, 1, function(_, _, _, args)
        lost = args
        error("Carrier unloaded")
    end)
    assert(not ok and lost.key == "ambient.1")
    local turn = nextTurn(speak)
    assert(turn.key == "ambient.2" and #turn.lines == #lost.lines)
    for i, line in ipairs(lost.lines) do assert(turn.lines[i].row == line.row) end
end

reset()
assert(manual() == "sent")
assert(sent[1].id:match("^before%.%w+%.free%.sender%.Artist$"))
assert(sent[1].choices.positive == "before.yes.free.recipient.Dreamer")
assert(sent[1].choices.normal == "before.later.free.recipient.Dreamer")
assert(sent[1].choices.negative == "before.no.free.recipient.Dreamer")
assert(sent[1].choices.ack == "before.ack.free.sender.Artist")
phoneBlock = "contact_blocked"
assert(manual() == phoneBlock and #sent == 1)
occupied["2"] = true
assert(manual() == "unavailable" and #sent == 1)

local function schedule()
    local _, _, _, finish = session()
    finish()
    local minutes = assert(diagnostics.text_scheduled.delay)
    assert(minutes >= 30 and minutes <= 90)
    return minutes
end

reset()
do
    local due = schedule()
    tick(due - 1)
    assert(#sent == 0)
    running = false
    tick(due)
    assert(#sent == 0)
    running = true
    autonomous = false
    tick(due)
    autonomous = true
    local absent = actors["1"]
    actors["1"] = nil
    tick(due)
    actors["1"] = absent
    occupied["2"] = true
    tick(due)
    occupied["2"] = nil
    actors["2"].x = 299
    tick(due)
    assert(#sent == 0)
    actors["2"].x = 300
    tick(due)
    tick(due + 1)
    assert(#sent == 1 and sent[1].sender == "2" and sent[1].recipient == "1")
    assert(sent[1].id == "after.send.sofa_handjob.target.TheWorldWentQuiet")
    assert(sent[1].choices.ack == "mutual.ack_praise.free.sender.Dreamer")
    diagnostics.text_scheduled = nil
    local _, _, _, finish = session()
    finish()
    assert(not diagnostics.text_scheduled, "Do not queue a second follow-up on cooldown")
end

for _, reason in ipairs({"expired", "newer", "rewind", "reset", "relationship", "exception", "phone"}) do
    reset()
    local due = schedule()
    if reason == "newer" then session()
    elseif reason == "rewind" then tick(5); tick(2)
    elseif reason == "reset" then Writing.reset()
    elseif reason == "expired" then tick(360)
    elseif reason == "relationship" then eligible = false
    elseif reason == "exception" then throwSend = true
    elseif reason == "phone" then phoneBlock = "contact_blocked" end
    if reason ~= "expired" then tick(due) end
    eligible, autonomous, throwSend, phoneBlock = true, true, false, nil
    tick(reason == "expired" and 361 or due + 1)
    assert(#sent == 0, "Draft survived " .. reason)
end

for _, reason in ipairs({"cannot_send", "cannot_receive"}) do
    reset()
    local scheduled = schedule()
    phoneBlock = reason
    tick(scheduled)
    phoneBlock = nil
    tick(scheduled + 14)
    assert(#sent == 0)
    tick(scheduled + 15)
    tick(scheduled + 31)
    assert(#sent == 1, "Retry an unavailable phone only before a send attempt")
end

reset()
schedule()
phoneBlock = "pending"
assert(manual() == "pending")
phoneBlock = nil
assert(manual() == "sent" and sent[1].id:match("^after%.send%."))

reset()
actors["1"].error = true
schedule()
assert(#writes == 1 and writes[1].owner == "2", "One failed relationship write must leave the other intact")
reset()
local _, _, _, failed = session()
failed(false)
assert(#writes == 0 and not diagnostics.text_scheduled)

reset()
do
    -- A request canceled before dispatch must leave the first turn intact.
    local a, _, speak, finish = session()
    speak(3)
    local first = bubbles[1]
    Writing.speechEvent({a}, {key=first.key, id="sid", ticket="canceled", line_index=0})
    finish()
    local _, _, talk, done = session()
    talk(3)
    assert(#first.lines == 2 and #bubbles[2].lines == 2)
    for i, line in ipairs(first.lines) do assert(line.row == bubbles[2].lines[i].row) end
    done()
end

reset()
do
    actors["1"].extra = "Mean"
    actors["2"].extra = "Needy"
    local a, observe, speak, finish = session()
    local calls = actors["1"].traitCalls
    speak(3)
    local first = bubbles[1]
    local function status(attempt, key, ticket, index)
        Writing.speechEvent({attempt}, {key=key, ticket=ticket, id="sid", line_index=index})
    end
    status(a, first.key, "one", 0)
    status(a, first.key, "one", 1)
    status(a, first.key, "one", 1)
    status(a, first.key, "wrong", 2)
    observe("visit")
    speak(24)
    assert(actors["1"].traitCalls == calls, "Never rescan traits during playback")
    assert(not bubbles[2].lines[1].row:find("characteristic_"), "An undelivered reply cannot advance the recipient")
    status(a, bubbles[2].key, "two", 1)
    finish()
    local second, again, talk, done = session()
    actors["1"].extra = nil
    talk(3)
    local nextLines = bubbles[3].lines
    assert(#nextLines ~= 2 or nextLines[1].speaker_id ~= "1", "Opening dispatch consumed the turn")
    for _, line in ipairs(nextLines) do
        local name = line.row:match("characteristic_(%w+)$")
        if name then assert(name == (line.speaker_id == "1" and "Mean" or "Needy")) end
    end
    status(second, bubbles[3].key, "three", #nextLines)
    status(second, bubbles[3].key, "three", 1)
    again("visit")
    talk(24)
    assert(bubbles[4].lines[1].row ~= nextLines[1].row)
    done()
    -- Recency still varies the memory while preserving its outcome and perspective.
    assert(writes[1].row == "HZoiGameplay_log_sofa_handjob_actor_PerfectImprovisation")
    assert(writes[3].row == "HZoiGameplay_log_handjob_actor_PerfectImprovisation")
    assert(manual() == "sent" and sent[1].choices.positive == "mutual.praise.handjob.target.Dreamer")
end

-- Exercise the running selector through real ledger snapshots and delivery
-- events. The same pair gets four exchanges and six remarks per ten starts.
local function repeated(seed)
    reset()
    Writing.reset(seed)
    actors["1"].extra, actors["2"].extra = "Cheerful", "Introvert"
    local seq, seen, individual, turns = {}, {}, {}, {}
    local history = {["1"]={}, ["2"]={}}
    for i=1,40 do
        local a, _, speak, finish = session()
        speak(3)
        local request = assert(bubbles[i])
        local call = request.lines[1].speaker_id .. ":" .. #request.lines
        assert(call ~= seq.previous)
        turns[call] = (turns[call] or 0) + 1
        seq.previous = call
        if i % 10 == 0 then
            assert(turns["1:2"] == 2 and turns["2:2"] == 2)
            assert(turns["1:1"] == 3 and turns["2:1"] == 3)
            turns = {}
        end
        local ids = {}
        for _, line in ipairs(request.lines) do
            local heard = history[line.speaker_id]
            for _, row in ipairs(heard) do assert(row ~= line.row, "Repeated across sessions: " .. row) end
            heard[#heard+1] = line.row
            if #heard > 3 then table.remove(heard, 1) end
            ids[#ids+1], individual[line.row] = line.row, true
        end
        seq[i] = table.concat(ids, "/")
        seen[seq[i]] = true
        Writing.speechEvent({a}, {key=request.key,id="sid",ticket="r"..i,line_index=#request.lines})
        finish()
    end
    local function count(t)
        local n = 0
        for _ in pairs(t) do n = n + 1 end
        return n
    end
    -- Six remarks, two detailed exchanges and nine action exchanges
    -- (five led by Artist, four by Dreamer). Allow a fourth shuffle
    -- because a new pairing must wait until both lines clear the window.
    assert(count(seen)==17 and count(individual)==25)
    return table.concat(seq, "|")
end
local original = math.random
math.random = function() error("Ambient dialogue must never draw gameplay randomness") end
local sequence = repeated(1)
assert(repeated(1) == sequence and repeated(2) ~= sequence)
for seed=3,12 do repeated(seed) end

-- Two hours on a single action with neither Zoi controlled. A neutral
-- pair has just four possible turns. Never repeat any of the last three.
for _, plain in ipairs({false, true}) do
    reset()
    if plain then actors["1"].nature, actors["2"].nature = nil, nil end
    local attempt, observe, speak, finish = session(nil, true)
    observe("refresh", false)
    local checks, last, delays, leads = actors["1"].traitCalls, {}, {}, {}
    local elapsed = 3
    speak(elapsed)
    for i = 1, 400 do
        if i > 1 then
            local _, delay = nextTurn(speak)
            delays[delay], elapsed = true, elapsed + delay
        end
        local turn = bubbles[i]
        assert(turn.key == "ambient." .. i and turn.revision == 2)
        local a, b = turn.lines[1], turn.lines[2]
        assert(a.seconds == 4.5 and a.speaker_id ~= a.target_id)
        if b then
            assert(#turn.lines == 2 and a.row:find("_live_ask_") and b.row:find("_live_reply_"))
            assert(a.speaker_id == b.target_id and a.target_id == b.speaker_id and b.seconds == 4.5)
            leads[a.speaker_id] = true
        else
            assert(a.row:find("_live_remark_"))
        end
        local pair = a.row .. "/" .. (b and b.row or "")
        assert(not last[pair] or i - last[pair] > 3, "Reused a recent turn at " .. i)
        last[pair] = i
        Writing.speechEvent({attempt}, {key=turn.key, id="sid", ticket="t"..i,
            state="finished", line_index=#turn.lines})
        assert(not attempt.encounter.preview.pending)
    end
    assert(elapsed > 7200 and delays[16] and delays[24] and leads["1"] and leads["2"])
    assert(actors["1"].traitCalls == checks)
    finish()
end

reset()
do
    local attempt, observe, speak = session()
    speak(2)
    observe("visit", false)
    -- A large frame after a pause counts for at most one second.
    Writing.speak(attempt, 180, request)
    polls = 0
    for i=1,127 do Writing.speak(attempt, 1/64, request) end
    assert(#bubbles == 0)
    Writing.speak(attempt, 1/64, request)
    assert(#bubbles == 1 and bubbles[1].revision == 2 and polls <= 8)
end
math.random = original

-- An unconfirmed delivery consumes the pending thread but cannot count as
-- heard. The next delivered draft gets the best detail, then a fresh one.
reset()
do
    local phone = require("EncounterPhone")
    local send = phone.send
    phone.send = function() return {attempted=true, code="unconfirmed"} end
    schedule()
    assert(manual() == "unconfirmed")
    phone.send = send
    tick(1441)
    schedule()
    assert(manual() == "sent" and sent[1].id == "after.send.sofa_handjob.actor.PerfectImprovisation")
    tick(2882)
    schedule()
    assert(manual() == "sent" and sent[2].id == "after.send.handjob.actor.PerfectImprovisation")
end

print("Encounter writing timing, viewpoints, manual and automatic phone dispatch, cancellation and expiry passed.")
