-- SPDX-License-Identifier: GPL-3.0-only
local minute=600000000
local trace,calls,awards={},0,0
local a,b={name="a"},{name="b"}
function a:GetComponent() return self end
function a:FindRelationshipData() return {} end
function a:FindRelationshipStatData() return {Value=self.score} end
function b:GetEntityId() return 2 end
inzoi={EB2ComponentType={Relationship=1,Interaction=2}}
function b:GetComponent() return self end
function a:GetCurrentInteractionBagId() return "Walk" end
function b:GetCurrentInteractionBagId() return "Eat" end
local status,submitted
package.loaded.GameplayDiagnostics={record=function(event,row) trace[event]=row end,errorCode=tostring}
package.loaded.NpcInitiative={isPresent=function()return true end,canAct=function(p) return p.disabled~=true end}
package.loaded.EncounterPhone={response=function(s,r,t,choice)
    assert(s==a and r==b and t.post)
    if choice then calls=calls+1;submitted=choice;return "submitted" end
    return status
end}
package.loaded.WitnessNative={
    hasTrait=function(p,k) return p[k] end,
    addMoodlet=function(who,id,source)
        assert(who==a and source==b and id:find("^HZoiGameplay_Text"))
        awards=awards+1
        return true
    end,
}
package.loaded.SocialEvents={inspect=function()end,check=function()end}
local Style=require("TextPersonality")
Style.getMood=function(p) return p.mood or "Normal" end
local Post=require("PostText")
local Texts=require("TextAutonomy")
local voices={"plain",table.unpack(require("MemoryCatalog").voices)}
local function fixed(n) return math.min(n,50) end
local reactions={}
for _,sender in ipairs(voices) do
    for _,recipient in ipairs(voices) do
        for family,slots in pairs(Post.slots) do
            for _,feeling in ipairs({"Normal","Irritated","Excited"}) do
                a.mood,b.mood=feeling,feeling
                local plan=Post.plan(a,b,sender,recipient,family,{},fixed)
                local found={}
                for roll=1,200 do
                    local choice=Post.choose(plan,b,function(total)return math.min(total,roll) end)
                    assert(plan.results[choice])
                    found[choice]=true
                end
                for _,k in ipairs(slots) do
                    assert(found[k])
                    reactions[plan.results[k]]=true
                end
            end
        end
    end
end
for _,f in ipairs({"Cherished","Thrilled","Determined","SecondGuessing","Stung","Amused"}) do assert(reactions[f],f) end
a.mood,b.mood="Normal","Normal"
local function plan(voice,prior)
    return Post.plan(a,b,voice,"Artist","mutual",prior or {},fixed)
end
assert(plan("Adventurer").results.challenge=="Determined")
assert(plan("Arrogant").results.challenge=="Stung")
assert(plan("Helper").results.challenge=="SecondGuessing")
assert(plan("Adventurer",{previous="challenge",streak=3}).results.challenge=="Stung")
a.score=99
assert(plan("Romantic").results.challenge=="Determined")
a.score=32
assert(plan("Romantic").results.challenge=="SecondGuessing")
a.score=nil
local function start(voice)
    status,submitted="pending",nil
    Texts.followup("1","2",0,{id="after.send.x",post=plan(voice)})
end
local function tick(m,controlled)
    Texts.tick(m*minute,function(id)return id=="1" and a or b end,function()return false end,controlled)
end
start("Adventurer")
tick(31,"2")
assert(awards==0 and calls==0 and not Texts.interest("1","2",0))
status="challenge"
tick(32,"2");tick(33,"2")
assert(awards==1 and calls==0 and not Texts.pending())
local r=trace.text_followup_reply
assert(not r.autonomous and r.applied and r.branch=="challenge" and r.feeling=="Determined")
assert(Texts.preference("1","2",33*minute)==4 and Texts.preference("2","1",33*minute)==2)
assert(Texts.preference("1","2",4352*minute)==2)
assert(not Texts.interest("1","2",33*minute))
start("Arrogant")
b.disabled=true;tick(31,"3");assert(calls==0)
b.disabled=false;tick(32,"3");tick(33,"3")
assert(calls==1 and submitted and awards==1)
status="challenge";tick(34,"3")
assert(awards==2 and trace.text_followup_reply.autonomous)
assert(Texts.preference("1","2",35*minute)==1)
for _,x in ipairs({"blocked","stale","pending"}) do
    start("Helper");status=x;tick(363,"3");tick(1440,"3")
    assert(awards==2 and calls==1 and not Texts.pending())
end
start("Helper");Texts.reset();status="praise";tick(61,"3")
assert(awards==2 and Texts.preference("1","2",61*minute)==2)
print("Post texts passed for 324 nature pairs plus fallbacks, both families, private feelings, repetition, control, expiry and one-shot effects.")
