-- SPDX-License-Identifier: GPL-3.0-only
local Memory = require("EncounterMemory")
local Ledger = require("EncounterLedger")
local defs = {
    handjob = {sexual_activity = "non_penetrative"},
    vaginal_sex = {sexual_activity = "coital"},
}
local hand = {type = "handjob", actor = "a", target = "b", performer = "a"}
local hold = {type = "holding_waist", actor = "b", target = "a", performer = "b"}
local intercourse = {type = "vaginal_sex", actor = "b", target = "a", performer = "a"}
local otherPerformer = {type = "vaginal_sex", actor = "b", target = "a", performer = "b"}

local function session(kind)
    Memory.reset()
    local e = Ledger.new("req", "client", {kind = kind or "sofa.pair", initiator = "2", partner = "1"}, {"2", "1"})
    e.voices = {["1"] = "Artist", ["2"] = "Dreamer"}
    local visits, played, seen = {}, {}, {}
    local facts = {visited_scenes = visits, played_scenes = played, cleanup_complete = true,
        stop_origin = {source = "framework"}, stop_reason = "ok", playing_seconds = 0}
    local tick = 0
    local function observe(snapshot)
        assert(Ledger.observe(e, snapshot, function() end))
        Memory.observe(e, snapshot, defs)
    end
    local function visit(node, rows, dt, opts)
        opts = opts or {}
        tick = tick + 1
        if not opts.refresh then
            visits[#visits + 1] = {node_id = node, revision = tick, playing_seconds = dt}
            facts.playing_seconds = facts.playing_seconds + dt
            if dt > 0 and not seen[node] then
                played[#played + 1] = {node_id = node, actions = rows}
                seen[node] = true
            end
        end
        local snapshot = {id = "session", request_id = "req", addon_client_id = "client", addon_id = "hzoi.gameplay",
            event_index = tick, revision = tick, node_id = node, phase = opts.ended and "ended" or "playing",
            participants = {{role = "b", id = "2"}, {role = "a", id = "1"}}, tags = opts.tags,
            participant_tags = opts.participant_tags, actions = rows, result_facts = facts,
            game_scale = opts.scale or 1, focused = opts.focused}
        if opts.who then
            snapshot.participant_id, snapshot.name = opts.who, "task_completed"
            snapshot.task = {id = "excitement", completion_index = 1}
        end
        if not opts.missed then observe(snapshot) end
        return snapshot
    end
    local function finish(reason, truncated)
        facts.history_truncated = truncated
        if reason then
            facts.stop_reason = "addon_requested"
            facts.stop_origin = {addon_id = "hzoi.gameplay", client_id = "client", reason = reason}
        end
        local final = visit("idle", {}, 0, {ended = true})
        local result = Ledger.finish(e, final, true)
        local memory = Memory.finish(e, final, result)
        assert(Memory.finish(e, final, result) == memory, "Repeated terminal snapshots must be stable")
        assert(not Memory.visit(e) and not Memory.live(e, "1", true))
        return memory
    end
    return e, visit, finish
end

do
    local e, visit, finish = session()
    local first = visit("pack.one", {hand, hold}, 8, {tags = {"eye_contact"}})
    local key = assert(Memory.visit(e))
    local lines = Memory.live(e, "1", true)
    assert(#lines == 2 and lines[1].id == "live.ask.sofa_handjob.actor.Artist")
    assert(lines[2].id == "live.reply.sofa_handjob.target.Dreamer")
    assert(lines[1].speaker_id == "1" and lines[2].speaker_id == "2" and lines[2].target_id == "1")
    visit("pack.one", {hand, hold}, 0, {refresh = true, scale = 0})
    assert(Memory.visit(e) == key and not Memory.live(e, "1", false))
    visit("pack.one", {hand, hold}, 0, {refresh = true, focused = false})
    assert(Memory.visit(e) == key and not Memory.live(e, "1", true))
    visit("pack.two", {intercourse, otherPerformer}, .5)
    assert(Memory.visit(e) ~= key)
    Memory.observe(e, first, defs)
    assert(Memory.live(e, "2", false)[1].id == "live.remark.vaginal_sex.actor.Dreamer")
    e.memoryOutcomes = {["1"] = {outcome = "HZoiGameplay_PerfectImprovisation"},
        ["2"] = {outcome = "HZoiGameplay_TheWorldWentQuiet"}}
    local m = finish()
    assert(m.actor == "1" and m.target == "2" and m.action == "handjob")
    assert(m.logs["1"] == "log.sofa_handjob.actor.PerfectImprovisation")
    assert(m.logs["2"] == "log.sofa_handjob.target.TheWorldWentQuiet")
    assert(Memory.phone("before.callback", "Artist", m, "1") == "before.callback.handjob.actor.Artist")
    assert(Memory.phone("after.send", nil, m, "1") == "after.send.sofa_handjob.actor.PerfectImprovisation")
    assert(Memory.phone("after.echo", "Dreamer", m, "2") == "after.echo.handjob.target.Dreamer")
    assert(not Memory.phone("after.echo", nil, m, "3"))
end

do
    local e, visit, finish = session()
    visit("pack.one", {hand, {type = "holding_waist", actor = "a", target = "a"}}, 4, {tags = {"eye_contact"}})
    local m = finish()
    assert(m.moments["1"] == "handjob" and m.moments["2"] == "sofa_handjob")
end

do
    local e, visit, finish = session("bed.single")
    visit("pack.one", {hand, hold}, 40)
    visit("pack.two", {intercourse, otherPerformer, {type = "kiss", actor = "a", target = "b"}}, .5,
        {participant_tags = {a = {"on_top"}}, who = "1"})
    visit("pack.two", {intercourse, otherPerformer}, 0, {refresh = true, who = "2"})
    local m = finish()
    assert(m.actor == "2" and m.target == "1" and m.moments["2"] == "bed_mounted")
    assert(m.logs["1"] == "log.vaginal_sex.target.linked_both")
end

do
    local e, visit, finish = session()
    visit("one", {hand}, 12)
    visit("two", {intercourse}, 2)
    visit("one", {hand}, 4)
    assert(finish().logs["2"] == "log.handjob.target.return")
end

do
    local e, visit, finish = session()
    visit("one", {hand}, 12, {missed = true, tags = {"eye_contact"}})
    visit("two", {intercourse}, 2)
    visit("one", {hand}, 4, {missed = true, tags = {"eye_contact"}})
    assert(finish(nil, true).logs["2"] == "log.handjob.target.Dreamer")
end

for _, why in ipairs({"witness_sighting", "caught_by_partner", "continuing"}) do
    local e, visit, finish = session()
    visit("one", {hand}, 8)
    if why == "witness_sighting" then
        e.memoryOutcomes = {["1"] = {witness = "HZoiGameplay_NowhereToHide"}}
        local m = finish(why)
        assert(m.logs["1"] == "log.handjob.actor.NowhereToHide" and m.logs["2"] == "log.handjob.target.seen_stop")
        assert(not next(m.after) and not next(m.callback))
    else
        e.witnessPolicy = {incidents = {{cheater_id = "2"}}}
        local m = finish(why == "caught_by_partner" and why or nil)
        assert(m.logs["2"] == "log.handjob.target.caught_self" and m.logs["1"] == "log.handjob.actor.caught_other")
        assert(not next(m.after) and not next(m.callback))
    end
end

do
    local e, visit, finish = session()
    visit("one", {hold}, 40)
    assert(not Memory.visit(e))
    visit("two", {hand}, .5)
    assert(not finish())
end

do
    local e, visit, finish = session()
    visit("one", {hand}, 5)
    assert(not finish("unverified"))
end

assert(Memory.phone("before.hint", "Romantic") == "before.hint.free.sender.Romantic")
assert(Memory.phone("before.no", "unrecognized") == "before.no.free.recipient.plain")
assert(Memory.voice(function(id) return id == "Helper" end) == "Helper")
assert(Memory.baseAction("sofa_rear") == "vaginal_sex" and not Memory.baseAction("unknown"))
for _, id in ipairs({"after.send.handjob.actor.own_partner", "before.no.free.sender.plain",
    "after.echo.sofa_handjob.actor.Helper", "after.send.handjob.target.KeptItTogether",
    "after.send.handjob.actor.caught_self", "before.callback.free.recipient.Artist", "live.ask.handjob.actor.Artist"}) do
    assert(not Memory.validPhone(id), id)
end
for _, sheet in ipairs({"before", "after"}) do
    for row in io.lines("../../docs/encounter-writing/" .. sheet .. ".csv") do
        local id = row:match("^([^,]+)")
        assert(id == "id" or Memory.validPhone(id), id)
    end
end
print("Encounter memory evidence, perspective, speech, interruptions and phone IDs passed.")
