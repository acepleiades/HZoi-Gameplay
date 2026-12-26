-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise production compatibility rules and both sides of each delivered turn.
local Selection = require("DialogueSelection")
local Catalog = require("MemoryCatalog")
local function act(a, b, action, cue)
    return {actor=a, target=b, action=action, pair=Selection.key(a,b),
        key=action..":"..a..":"..b, moments={[a]=cue or action, [b]=cue or action}}
end

local totals = {contexts=0, turns=0, lines=0}
local function run(action, cue)
    totals.contexts = totals.contexts + 1
    local acts = {act("1","2",action,cue)}
    for i, a in ipairs(Catalog.voices) do
        for j, b in ipairs(Catalog.voices) do
            local record = {voices={["1"]=a, ["2"]=b}}
            local history = {["1"]={}, ["2"]={}}
            Selection.reset(i*100+j)
            for _=1,12 do
                local lines = Selection.choose(record, acts)
                totals.turns = totals.turns + 1
                local first, reply = lines[1], lines[2]
                if reply then
                    assert(first.speaker_id == reply.target_id and first.target_id == reply.speaker_id)
                    assert(first.moment == reply.moment and Catalog.liveFits[first.intent][reply.intent])
                    local reviewed = Catalog.liveReviewed[first.moment]
                    if reviewed then assert(reviewed[first.id][reply.id]) end
                else
                    assert(first.id:match("^live%.remark%."))
                end
                for _, line in ipairs(lines) do
                    local recent = history[line.speaker_id]
                    for _, id in ipairs(recent) do
                        assert(line.id ~= id, "Repeated " .. id .. " with " .. a .. " / " .. b)
                    end
                    Selection.delivered(line)
                    recent[#recent + 1] = line.id
                    if #recent > 3 then table.remove(recent, 1) end
                    totals.lines = totals.lines + 1
                end
            end
        end
    end
end

for action, venues in pairs(Catalog.contexts) do
    run(action)
    for _, details in pairs(venues) do
        for _, detail in ipairs(details) do run(action,detail[1]) end
    end
end
assert(totals.contexts == 35 and totals.turns == 35 * 324 * 12)

-- A small fixed pool shortens the window one line at a time. A requested
-- remark cannot change speaker or become a question to escape the test.
for size=1,4 do
    Selection.reset(10)
    local record = {voices={["1"]="Artist"}, characteristics={["1"]={}}}
    local extras = {"Active","Cheerful","Genius"}
    for i=1,size-1 do record.characteristics["1"][i]=extras[i] end
    local last, ids = {}, {}
    for i=1,32 do
        local line = Selection.choose(record, {act("1","2","handjob")}, nil, "1", false)[1]
        if last[line.id] then assert(i-last[line.id]==size) end
        last[line.id], ids[i] = i, line.id
        Selection.delivered(line)
    end
    for i=size+1,32 do assert(ids[i]==ids[i-size]) end
end

-- An abandoned draft is unheard. Only the opening of an interrupted
-- exchange counts. Changing partners must not clear the speaker's history.
do
    Selection.reset(7)
    local rec = {voices={["1"]="Artist",["2"]="Dreamer",["3"]="Dreamer",["4"]="Artist"}}
    local function ask(a,b)
        return Selection.choose(rec,{act(a,b,"fellatio","sofa_kneeling")},nil,a,true)
    end
    local first = ask("1","2")
    assert(first[1].moment == "sofa_kneeling")
    assert(ask("1","2")[1].id == first[1].id)
    Selection.delivered(first[1])
    assert(ask("1","3")[1].id ~= first[1].id)
    local nextPair = ask("4","2")
    assert(nextPair[2].id == first[2].id)
    Selection.delivered(nextPair[1])
    Selection.delivered(nextPair[2])
    assert(ask("1","2")[2].id ~= first[2].id)
    Selection.reset(7)
    assert(ask("1","2")[1].id == first[1].id)
end
-- Only one reply fits these three approved openings. Reusing the reply
-- must not release the other speaker's most recent opening too.
do
    local approved = Catalog.liveReviewed.handjob
    local one = "live.ask.handjob.actor.Artist.tease"
    local two = "live.ask.handjob.actor.characteristic_Cheerful"
    local three = "live.ask.handjob.actor.characteristic_Flirt"
    local answer = "live.reply.handjob.target.Dreamer.play"
    Catalog.liveReviewed.handjob = {[one]={[answer]=true}, [two]={[answer]=true}, [three]={[answer]=true}}
    local rec = {voices={["1"]="Artist", ["2"]="Dreamer"}, characteristics={["1"]={"Cheerful","Flirt"}}}
    local acts = {act("1","2","handjob")}
    for seed=1,24 do
        Selection.reset(seed)
        local previous = {}
        for i=1,12 do
            local lines = Selection.choose(rec, acts, nil, "1", true)
            assert(lines[2].id == answer and i - (previous[lines[1].id] or -2) >= 3)
            Selection.delivered(lines[1])
            Selection.delivered(lines[2])
            previous[lines[1].id] = i
        end
    end
    Catalog.liveReviewed.handjob = approved
end

print(("Strict speech history passed: %d contexts, %d turns, %d lines."):format(totals.contexts, totals.turns, totals.lines))
