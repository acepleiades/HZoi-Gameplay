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
        return memory and memory[1]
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
    assert(Memory.visit(e) == key and Memory.live(e, "1", true)[1].id == lines[1].id)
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
    assert(Memory.phone("before.callback", "Dreamer", m, "1") == "before.callback.handjob.actor.Dreamer")
    assert(Memory.phone("before.callback", "plain", m, "2") == "before.callback.handjob.target.plain")
    assert(not Memory.phone("before.callback", "Artist", m, "3"))
    assert(Memory.phone("after.send", nil, m, "1") == "after.send.sofa_handjob.actor.PerfectImprovisation")
    assert(Memory.phone("after.echo", "Dreamer", m, "2") == "after.echo.handjob.target.Dreamer")
    assert(not Memory.phone("mutual.praise", "Dreamer", m, "2"), "A moodlet alone cannot verify completion")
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

-- A simultaneous second action must neither erase an earlier return
-- nor count as a separate intervening visit. Row order is immaterial.
for _, rows in ipairs({{hand, intercourse}, {intercourse, hand}}) do
    for _, intervening in ipairs({true, false}) do
        local _, visit, finish = session()
        visit("one", {hand}, 12)
        if intervening then visit("two", {intercourse}, 2) end
        visit("together", rows, 4)
        local label = intervening and "return" or "Dreamer"
        assert(finish().logs["2"] == "log.handjob.target." .. label)
    end
end

do
    local e, visit, finish = session()
    visit("one", {hand}, 12, {missed = true, tags = {"eye_contact"}})
    visit("two", {intercourse}, 2)
    visit("one", {hand}, 4, {missed = true, tags = {"eye_contact"}})
    assert(finish(nil, true).logs["2"] == "log.handjob.target.Dreamer")
end

-- A trait can change the moodlet while using the same action-level writing.
-- Both sides must still resolve when the sofa and both gestures are known.
for _, focus in ipairs({"Satisfied", "OutOfSync", "OutOfOrder", "StayClose", "AQuestionOfTiming",
    "MixedFeelings", "ALittleLetDown", "MissingPiece", "StillBuzzing", "GoodEnoughForMe",
    "IGotMine", "WellNowIKnow", "APleasantBuzz"}) do
    local finished = {Satisfied=true, StillBuzzing=true, GoodEnoughForMe=true, IGotMine=true,
        WellNowIKnow=true, APleasantBuzz=true}
    local shared = finished[focus] and "Satisfied" or focus == "OutOfOrder" and "OutOfOrder" or "OutOfSync"
    for who, side in pairs({["1"]="actor", ["2"]="target"}) do
        local e, visit, finish = session()
        visit("one", {hand, hold}, 8, {tags={"eye_contact"}})
        e.voices[who] = "plain"
        e.memoryOutcomes = {[who]={outcome="HZoiGameplay_" .. focus}}
        local m = finish()
        local suffix = "handjob." .. side .. "." .. shared
        assert(m.logs[who] == "log." .. suffix, focus)
        assert(m.after[who] == "after.send." .. suffix and Memory.validPhone(m.after[who]), focus)
        assert(not Memory.validPhone("after.send.sofa_handjob." .. side .. "." .. focus))
        assert(Memory.validPhone("after.send.handjob." .. side .. "." .. focus) == (focus == shared))
    end
end

do
    -- A completion on one visit can be followed by the other Zoi finishing later.
    local e, visit, finish = session()
    visit("one", {hand}, 10, {who="2"})
    visit("two", {intercourse}, 4, {who="1"})
    e.memoryOutcomes = {["1"]={outcome="HZoiGameplay_InSync"}, ["2"]={outcome="HZoiGameplay_InSync"}}
    local m = finish()
    assert(m.logs["1"] == "log.handjob.actor.linked_partner")
    assert(m.after["2"] == "after.send.handjob.target.linked_self")
end

for _, why in ipairs({"witness_sighting", "caught_by_partner", "continuing"}) do
    local e, visit, finish = session()
    visit("one", {hand}, 8)
    if why == "witness_sighting" then
        e.memoryOutcomes = {["1"] = {witness = "HZoiGameplay_NowhereToHide"}}
        local m = finish(why)
        assert(m.logs["1"] == "log.handjob.actor.NowhereToHide" and m.logs["2"] == "log.handjob.target.seen_stop")
        assert(not next(m.after) and not next(m.callback))
        assert(not Memory.phone("before.callback", "Dreamer", m, "1"))
    else
        e.witnessPolicy = {incidents = {{cheater_id = "2"}}}
        local m = finish(why == "caught_by_partner" and why or nil)
        assert(m.logs["2"] == "log.handjob.target.caught_self" and m.logs["1"] == "log.handjob.actor.caught_other")
        assert(not next(m.after) and not next(m.callback))
        assert(not Memory.phone("before.callback", "Dreamer", m, "1"))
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
for _, sheet in ipairs({"before", "after", "mutual"}) do
    for row in io.lines("../../docs/encounter-writing/" .. sheet .. ".csv") do
        local id = row:match("^([^,]+)")
        assert(id == "id" or Memory.validPhone(id), id)
    end
end
local catalog = require("MemoryCatalog")
local function checkExchange(lines)
    local function intent(line, base, scene)
        local moment, focus, suffix = line.id:match("^live%.%w+%.([%w_]+)%.%w+%.([^.]+)%.?(%w*)$")
        local rule = assert(catalog.liveIntents[focus])
        local action = moment == Memory.baseAction(moment)
        if suffix == "" then return assert(rule[action and base or scene]) end
        assert(action and catalog.extraOpenings[focus])
        assert(suffix ~= rule[base] and line.intent == suffix)
        if base == "open" then
            local extra = catalog.extraOpenings[focus]
            assert(suffix == extra[1] or suffix == extra[2])
        end
        return suffix
    end
    assert(lines[1].moment == lines[2].moment)
    assert(lines[1].speaker_id == lines[2].target_id and lines[2].speaker_id == lines[1].target_id)
    local open = intent(lines[1], "open", "sceneOpen")
    local reply = intent(lines[2], "reply", "sceneReply")
    assert(catalog.liveFits[open][reply], lines[1].id .. " / " .. lines[2].id)
end

-- Reproduce the three sofa failures against the actual ledger. Exercise
-- either missing cue, generic fallback, and the two possible speakers.
do
    defs.fellatio = {sexual_activity="non_penetrative"}
    local bad = {
        {"2", "Peacemaker", "Leader"}, -- describe -> bare yes
        {"2", "Observer", "Independent"}, -- continue -> unrelated affirmation
        {"1", "Dreamer", "Intellect"}, -- closeness -> sensation
    }
    for _,row in ipairs(bad) do
        for _,head in ipairs({true,false}) do
            for _,pose in ipairs({true,false}) do
                local e,visit = session()
                local who, other = row[1], row[1]=="1" and "2" or "1"
                e.voices = {[who]=row[2],[other]=row[3]}
                local actions = {{type="fellatio",actor="a",target="b",performer="a"}}
                if head then actions[2]={type="holding_head",actor="b",target="a",performer="b"} end
                visit("sofa",actions,8,{participant_tags=pose and {a={"kneeling"},b={"sitting"}} or nil})
                local m=e.memory.live.acts[1].moments
                assert(m["1"]==(pose and "sofa_kneeling" or "fellatio"))
                assert(m["2"]==(head and "sofa_kneeling" or "fellatio"))
                local lines=assert(Memory.live(e,who,true))
                assert(lines[1].speaker_id==who)
                assert(#lines == 2 and lines[2].speaker_id == other)
                checkExchange(lines)
                assert(lines[1].moment == "fellatio" and not lines[1].id:find(".plain", 1, true))
                assert(not lines[2].id:find(".plain", 1, true))
            end
        end
    end
end

-- Check every first-contact nature pairing with full, partial and absent
-- evidence. A partial cue cannot justify half of a scene exchange.
for _, askScene in ipairs({false,true}) do
    for _, replyScene in ipairs({false,true}) do
        local e,visit=session()
        visit("one",askScene and {hand,hold} or {hand},8,{tags=replyScene and {"eye_contact"}})
        for _,a in ipairs(catalog.voices) do
            for _,b in ipairs(catalog.voices) do
                e.voices["1"], e.voices["2"]=a,b
                local lines=assert(Memory.live(e,"1",true))
                local x,y=catalog.liveIntents[a],catalog.liveIntents[b]
                local scene=askScene and replyScene and catalog.liveFits[x.sceneOpen][y.sceneReply]
                local moment=scene and "sofa_handjob" or "handjob"
                assert(#lines==2 and lines[1].moment==moment)
                checkExchange(lines)
                for i,stem in ipairs({"live.ask."..moment..".actor."..a, "live.reply."..moment..".target."..b}) do
                    local id=lines[i].id
                    assert(id==stem or (not scene and id==stem.."."..lines[i].intent))
                end
            end
        end
    end
end

-- Once reviewed, both scene and action candidates require an explicit edge.
do
    local e,visit=session()
    visit("test",{hand,hold},8,{tags={"eye_contact"}})
    local ask, reply = "live.ask.sofa_handjob.actor.Artist","live.reply.sofa_handjob.target.Dreamer"
    local saved=catalog.liveReviewed
    catalog.liveReviewed={sofa_handjob={},handjob={}}
    local single=Memory.live(e,"1",true)
    assert(#single==1 and single[1].id=="live.remark.sofa_handjob.actor.Artist")
    catalog.liveReviewed.sofa_handjob[ask]={[reply]=true}
    local approved=Memory.live(e,"1",true)
    assert(approved[1].id==ask and approved[2].id==reply)
    assert(#Memory.live(e,"2",true)==1)
    catalog.liveReviewed=saved
end

-- The Leader and Recluse can converse immediately. On later turns both
-- characteristic alternatives can join without replacing either nature.
do
    local e, visit = session()
    e.voices = {["1"]="Leader", ["2"]="Helper"}
    e.characteristics = {["1"]={"Cheerful"}, ["2"]={"Active"}}
    visit("one", {hand}, 8)
    -- Four openings cycle twice. One has two legal replies, so the fifth
    -- combination must wait until that particular opening is eligible again.
    local heard, active, cheerful, recent, distinct = {}, false, false, {}, 0
    for i = 1, 8 do
        local lines = Memory.live(e, "1", true)
        checkExchange(lines)
        for _, line in ipairs(lines) do
            assert(i - (recent[line.id] or -3) > 3, "Reused a protected line " .. line.id)
            recent[line.id] = i
        end
        if not heard[lines[2].combination] then distinct = distinct + 1 end
        heard[lines[2].combination] = true
        assert(not lines[1].id:match("%.plain$") and not lines[2].id:match("%.plain$"))
        if i == 1 then
            assert(not lines[1].characteristic and not lines[2].characteristic)
        end
        if lines[2].characteristic == "Active" then
            active = true
            assert(lines[1].id == "live.ask.handjob.actor.Leader")
        end
        if lines[1].characteristic == "Cheerful" then cheerful = true end
        for _, line in ipairs(lines) do Memory.delivered(line) end
    end
    assert(active and cheerful and distinct == 5)
end

-- Exercise all 1,512 characteristic turns with complementary replies
-- instead of treating the plain voice as a universal answer.
do
    local expected,count={},0
    for row in io.lines("../../docs/encounter-writing/speech.csv") do
        local id=row:match("^([^,]+)")
        if id:find(".characteristic_",1,true) then expected[id]=true end
    end
    local byAsk,byReply={},{}
    for _,t in ipairs(catalog.characteristics) do
        local rule=catalog.liveIntents["characteristic_"..t]
        byAsk[rule.open],byReply[rule.reply]=t,t
    end
    for action in pairs(catalog.contexts) do
        defs[action]={sexual_activity="non_penetrative"}
        local e,visit=session()
        e.voices={["1"]="plain",["2"]="plain"}
        visit("one",{{type=action,actor="a",target="b",performer="a"}},8)
        for _,line in ipairs(Memory.live(e,"1",true)) do Memory.delivered(line) end
        for _,t in ipairs(catalog.characteristics) do
            local rule=catalog.liveIntents["characteristic_"..t]
            local others={}
            for open,allowed in pairs(catalog.liveFits) do
                if allowed[rule.reply] then others[#others+1]=byAsk[open] end
                if open==rule.open then others[#others+1]=byReply[next(allowed)] end
            end
            if others[1]==others[2] then others[2]=nil end
            for _,who in ipairs({"1","2"}) do
                local other=who=="1" and "2" or "1"
                e.characteristics={[who]={t},[other]=others}
                for n=1,18 do
                    local lines=Memory.live(e,n<=8 and other or who,n<=16)
                    if n<=16 then checkExchange(lines) end
                    for _,line in ipairs(lines) do
                        if line.characteristic then
                            assert(not Memory.validPhone(line.id))
                            if expected[line.id] then expected[line.id],count=nil,count+1 end
                        end
                        Memory.delivered(line)
                    end
                end
            end
        end
    end
    assert(count==1512 and not next(expected),count)
    assert(Memory.voice(function(key) return key=="Mean" end)=="plain")
end

do
    local e, visit = session()
    e.characteristics = {["1"]={"Introvert", "Active", "Lazy", "Genius"}}
    visit("one", {hand, hold}, 8)
    local heard = {}
    for i=1,6 do
        local line = Memory.live(e, "1", false)[1]
        assert(not heard[line.id])
        heard[line.id] = true
        Memory.delivered(line)
    end
    visit("two", {intercourse}, 9)
    local act = e.memory.live.acts[1]
    assert(Memory.live(e, "1", false)[1].id:match("^live%.remark%.vaginal_sex%.target%."))
    act.actor, act.pair = "3", "1:3"
    assert(not Memory.live(e, "1", false)[1].characteristic)
    Memory.reset()
    assert(not Memory.live(e, "1", false)[1].characteristic)
end

do
    local e, visit = session()
    e.voices = {["1"]="Helper", ["2"]="Leader"}
    e.characteristics = {["1"]={"Mean", "Needy"}, ["2"]={"Lazy"}}
    visit("one", {hand, hold}, 8, {tags={"eye_contact"}})
    local needy, lazy = false, false
    for i=1,12 do
        local lines = Memory.live(e, "2", true)
        checkExchange(lines)
        assert(not lines[1].characteristic and lines[2].characteristic ~= "Mean")
        if lines[2].characteristic == "Needy" then needy = true end
        for _, line in ipairs(lines) do Memory.delivered(line) end
        local remark = Memory.live(e, "2", false)[1]
        if remark.characteristic == "Lazy" then lazy = true end
        Memory.delivered(remark)
    end
    assert(needy and lazy)
end

-- A supporting gesture cannot replace a primary. Adapt only evidence with
-- the same anatomical direction and avoid double-counting mirrored actions.
for _, rule in ipairs({
    {"anal_licking", "anilingus"}, {"deep_throating", "fellatio"},
    {"tribadism", "tribadism"}, {"penis_to_penis_rubbing", "penis_to_penis_rubbing"},
}) do
    local name, family = rule[1], rule[2]
    defs[name] = {sexual_activity="non_penetrative"}
    local e, visit, finish = session()
    local rows = {{type=name,actor="b",target="a",performer="b"}}
    if name == family then rows[2] = {type=name,actor="a",target="b",performer="a"} end
    visit("same", rows, 3, {who="1"})
    assert(#e.memory.live.acts == 1)
    local v = finish()
    assert(v.action == family and v.logs["1"]:find(".linked_self",1,true))
    assert(v.actor == (name == family and "1" or "2"))
end

do
    local e, visit, finish = session("shower.booth")
    defs.groping_breast = {sexual_activity="non_penetrative"}
    local cue = {type="groping_breast",actor="b",target="a",performer="b"}
    visit("one",{cue,intercourse},5,{who="2",participant_tags={b={"behind_partner"}}})
    assert(#e.memory.live.acts == 1)
    assert(Memory.live(e,"2",false)[1].id:find("shower_rear",1,true))
    assert(finish().logs["2"] == "log.vaginal_sex.actor.linked_self")
end

do
    local e, visit, finish = session()
    defs.unknown = {sexual_activity="non_penetrative"}
    visit("one",{hand,{type="unknown",actor="a",target="b",performer="a"}},5,{who="1"})
    assert(not finish().logs["1"]:find("linked",1,true))
end

do
    local e, visit, finish = session()
    e.voices = {["1"]="Artist", ["2"]="Observer"} -- feeling and sensation
    local inverse = {type="handjob",actor="b",target="a",performer="b"}
    visit("one",{hand,inverse},5,{who="2"})
    local first = Memory.live(e,"1",true)
    for _, line in ipairs(first) do Memory.delivered(line) end
    local second = Memory.live(e,"1",true)
    assert(first[1].action ~= second[1].action)
    assert(first[1].action == first[2].action and second[1].action == second[2].action)
    assert(not finish().logs["2"]:find("linked",1,true))
end

-- An eligible follow-up can revisit another verified act with its own
-- direction. The recipient's three choices stay on the same action.
do
    local actions = {}
    for seed = 1,32 do
        local e, visit, finish = session()
        Memory.reset(seed)
        visit("one", {hand}, 15, {who="1"})
        visit("two", {intercourse}, 4, {who="2"})
        local m = finish()
        assert(m.action == "handjob" and m.actor == "1")
        local f = m.follow or m
        assert(f.bothCompleted and not f.after["1"]:find("linked_both", 1, true))
        actions[f.action] = true
        local partner = f.action == "handjob" and "target" or "actor"
        assert(Memory.baseAction(f.after["1"]:match("^after%.send%.([%w_]+)%.")) == f.action)
        for _, turn in ipairs({"after.echo","after.ask","after.end","mutual.praise","mutual.tease","mutual.challenge"}) do
            assert(Memory.phone(turn, "Dreamer", f, "2") == turn.."."..f.action.."."..partner..".Dreamer")
        end
    end
    assert(actions.handjob and actions.vaginal_sex)
end

-- A distinctive outcome can leave one opening per activity. Even if the
-- random draw lands on the old opening, prefer another verified moment.
for _, who in ipairs({"1", "2"}) do
    for seed = 1, 32 do
        local e, visit, finish = session()
        Memory.reset(seed)
        e.memoryOutcomes = {[who]={outcome="HZoiGameplay_FoundOurPace_Romantic"}}
        local other = who=="1" and "2" or "1"
        local side = who=="1" and "actor" or "target"
        Memory.sent(who, other, "after.send.handjob."..side..".FoundOurPace")
        visit("one", {hand}, 15, {who="1"})
        visit("two", {intercourse}, 4, {who="2"})
        local m = finish()
        assert(m.action == "handjob" and m.actor == "1")
        local f = m.follow or m
        assert(f.action=="vaginal_sex" and f.actor=="2" and f.bothCompleted, "Repeated a recent opener despite a fresh option")
        assert(Memory.phone("mutual.challenge", "Artist", f, other) ==
            "mutual.challenge.vaginal_sex."..side..".Artist")
    end
end

print("Encounter memory evidence, perspective, speech, interruptions and phone IDs passed.")
