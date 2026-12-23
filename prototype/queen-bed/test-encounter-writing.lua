-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise the preview through real ledger snapshots and the memory selector.
-- Only the native boundary, policy queries, diagnostics and transport are stubbed.
local Ledger = require("EncounterLedger")
local minute, now, running = 600000000, 0, true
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
    hasTrait = function(p, trait) return p.nature == trait end,
    isGhost = function(p) return p.ghost == true end,
}
package.loaded.NpcInitiative = {
    canAct = function() return autonomous end,
    isSimulationRunning = function() return running end,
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
    Writing.reset()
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
    bubbles[#bubbles + 1] = args
end

local hand = {type = "handjob", actor = "a", target = "b", performer = "a"}
local hold = {type = "holding_waist", actor = "b", target = "a", performer = "b"}
local function session()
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
            facts.played_scenes[1] = {node_id = scene, actions = {hand, hold}}
        end
        local s = {id = "sid", request_id = "req", addon_client_id = "client", addon_id = "hzoi.gameplay",
            event_index = seq, revision = seq, node_id = scene, phase = mode == "end" and "ended" or "playing",
            participants = {{role = "a", id = "1"}, {role = "b", id = "2"}},
            actions = {hand, hold}, result_facts = facts, tags = {"eye_contact"}, focused = focus ~= false,
            task_state = {{participant_id = "1", task_id = "excitement", completions = 1},
                {participant_id = "2", task_id = "excitement", completions = 1}}, game_scale = scale or 1}
        local accepted, complete = Ledger.observe(record, s, function() end)
        assert(accepted and complete)
        Writing.observe(attempt, s, actor)
        return s
    end
    local function speak(seconds, control)
        for _ = 1, seconds do Writing.speak(attempt, 1, control or "1", request) end
    end
    local function finish(cleanup)
        facts.cleanup_complete = cleanup ~= false
        local s = observe("end")
        local result = Ledger.finish(record, s, true)
        if record.memoryOutcomes then
            record.memoryOutcomes["1"] = {outcome = "HZoiGameplay_PerfectImprovisation"}
            record.memoryOutcomes["2"] = {outcome = "HZoiGameplay_TheWorldWentQuiet"}
        end
        Writing.finish(attempt, s, result, actor)
        Writing.finish(attempt, s, result, actor)
    end
    observe("visit")
    return attempt, observe, speak, finish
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
    speak(19)
    assert(#bubbles == 1)
    speak(1)
    assert(#bubbles == 2 and #bubbles[2].lines == 1 and bubbles[2].lines[1].speaker_id == "2")
    observe("visit")
    speak(30)
    assert(#bubbles == 2)
    finish()
    assert(#writes == 2 and writes[1].owner == "1" and writes[1].partner == "2")
    assert(writes[1].row == "HZoiGameplay_log_sofa_handjob_actor_PerfectImprovisation")
    assert(writes[2].owner == "2" and writes[2].partner == "1")
    assert(writes[2].row == "HZoiGameplay_log_sofa_handjob_target_TheWorldWentQuiet")
    assert(manual("2", "1") == "sent" and sent[1].id == "after.send.sofa_handjob.target.TheWorldWentQuiet")
    assert(sent[1].choices.positive == "after.echo.handjob.actor.Artist")
    assert(sent[1].choices.normal == "after.ask.handjob.actor.Artist")
    assert(sent[1].choices.negative == "after.end.handjob.actor.Artist")
    tick(95)
    assert(#sent == 1, "Manual follow-up consumed the pending draft")
    assert(manual() == "sent" and sent[2].id == "before.callback.handjob.actor.Artist")
    for _, opening in ipairs({"hint", "play", "suggest", "close"}) do
        assert(manual() == "sent" and sent[#sent].id == "before." .. opening .. ".free.sender.Artist")
        assert(manual() == "sent" and sent[#sent].id == "before.callback.handjob.actor.Artist")
    end
end

reset()
do
    local _, observe, speak = session()
    observe("refresh", false)
    speak(5)
    observe("refresh", true)
    speak(5)
    assert(#bubbles == 0, "Do not replay an offscreen exchange")
    observe("visit")
    speak(3)
    assert(#bubbles == 1)
end

for _, reason in ipairs({"unrelated_control", "speech_off", "witness_stop", "ghost"}) do
    reset()
    if reason == "ghost" then actors["2"].ghost = true end
    local attempt, _, speak, finish = session()
    if reason == "speech_off" then attempt.sessionSpeech = false end
    if reason == "witness_stop" then attempt.encounter.witnessPolicy = {stopRequested = true} end
    speak(4, reason == "unrelated_control" and "3" or "1")
    assert(#bubbles == 0, "Unexpected speech for " .. reason)
    if reason == "ghost" or reason == "speech_off" then
        finish()
        assert(#writes == (reason == "ghost" and 0 or 2))
    end
end

reset()
assert(manual() == "sent")
assert(sent[1].id == "before.hint.free.sender.Artist")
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

print("Encounter writing timing, viewpoints, manual and automatic phone dispatch, cancellation and expiry passed.")
