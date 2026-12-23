-- SPDX-License-Identifier: GPL-3.0-only
-- Exercise the scheduler without a native clock or live phone.
local minute = 600000000
local traces = {}
local busy, duty, pending = {}, false, false
local function person(id)
    local p = {id=id, enabled=true, present=true, contact=true, mood="Normal", bag="Eat"}
    function p:GetEntityId() return {Value=tonumber(self.id)} end
    function p:GetComponent() return self end
    function p:GetCurrentInteractionBagId() return self.bag end
    function p:HasContact() return self.contact end
    return p
end
local a,b,c = person("1"),person("2"),person("3")
local people = {["1"]=a, ["2"]=b, ["3"]=c}
local native, answers = "pending",0
package.loaded.GameplayDiagnostics = {record=function(name,data) traces[name] = data end,errorCode=tostring}
package.loaded.NpcInitiative = {canAct=function(z) return z.enabled end,isPresent=function(z) return z.present end}
package.loaded.EncounterPhone = {response=function(s,r,t,choice)
    assert(t.id=="before.play.free.sender.Artist" and s==a and r==b)
    if choice then
        assert(choice=="yes")
        answers=answers+1
        return "submitted"
    end
    return native
end}
package.loaded.TextPersonality = {getMood=function(p) return p.mood end,reply=function() return "yes" end}
package.loaded.SocialEvents = {inspect=function(p) return p end,check=function() return duty end}
package.loaded.InvitationEligibility = {canSelect=function() return true end,canInvite=function() return true end}
local sameRoom,remote = false,false
local site = {IsFakeSite=function() return false end,IsIn=function(_,p) return not remote or p.X==0 end,
    IsSameRoom=function() return sameRoom end}
inzoi = {EB2ComponentType={Interaction=1,MobileMessage=2},
    getB2Manager=function() return {FindClosestSite=function() return site end} end}
local T = require("TextAutonomy")
local function tick(m,controlled)
    T.tick(m*minute,function(id) return people[id] end,function(id) return busy[id] end,
        controlled or "3",function() return "Artist" end)
end
local function interest(m,src,dst)
    return T.interest(src or "1", dst or "2", m*minute)
end
local ticket = {id="before.play.free.sender.Artist"}
local function sent()
    T.reset()
    native="pending"
    T.sent("1","2",0,ticket,true)
    assert(traces.text_opener.delay>=5 and traces.text_opener.delay<=30)
end
sent()
tick(4)
tick(31,"2") -- controlled recipient
b.enabled=false
tick(32)
b.enabled=true
b.bag="Sleep_Bed"
tick(33)
b.bag="Eat"
a.mood="Sleep"
tick(34)
a.mood="Calm"
busy["1"]=true
tick(35)
busy["1"]=nil
duty=true
tick(36)
duty=false
assert(answers==0 and T.pending() and not interest(36))
tick(37)
tick(38)
assert(answers==1 and not interest(38), "Dispatch alone is not a confirmed reply")
native="yes"
tick(39)
assert(not T.pending() and interest(39)=="yes" and interest(39,"2","1")=="yes")
assert(not interest(39,"1","3") and not interest(39,"2","3"))
assert(interest(398)=="yes" and not interest(399))
T.played("2","3",40*minute)
assert(interest(42)=="yes")
T.played("2","1",43*minute)
assert(not interest(43) and traces.text_interest_used and not interest(44,"2","1"))
for _,case in ipairs({{"later",120},{"no",1440},{"yes",360}}) do
    sent()
    native=case[1]
    tick(2,"2") -- player-selected reply
    assert(interest(case[2]+1,"2","1")== (case[1]=="yes" and "yes" or "wait"))
    assert(not interest(case[2]+2))
end
sent()
tick(390)
assert(answers==1 and T.pending(),"Don't answer stale texts autonomously")
tick(1440)
assert(not T.pending() and not interest(1440))
sent()
T.played("1","2",minute)
native="yes"
tick(20)
assert(not T.pending() and not interest(20))
sent()
T.reset()
assert(not interest(1) and not T.pending())

local function member(p,x)
    return {person=p,id=p.id,location={X=x,Y=0,Z=0},available=false}
end
local roster={member(a,0),member(b,800)}
b.enabled,c.enabled=false,false
local count=0
local function scan(m)
    return T.scan(m*minute,{},roster,function()return not pending end,function()return true end,
        function(x,y,now)
            count=count+1
            T.sent(x.id,y.id,now,ticket,true)
            return "sent",true
        end)
end
local function fresh()
    T.reset()
    count=0
    scan(0)
    return scan(61)
end
assert(fresh()=="1" and count==1,"An ordinary task must not prevent texting")
native="yes"
tick(62)
roster[2]=member(c,900)
scan(480)
assert(count==1,"8 hours per sender")
scan(542)
assert(count==2)
roster[2]=member(b,800)
roster[1].reserved=true
assert(not fresh())
roster[1].reserved=false
sameRoom=true
assert(not fresh())
sameRoom=false
roster[2].location.X=799
assert(not fresh())
remote=true
assert(fresh()=="1")
pending=true
assert(not fresh(),"Scheduled follow-up takes priority")
pending=false
duty=true
assert(not fresh())
duty=false
a.contact=false
assert(not fresh())
a.contact=true
a.enabled=false
assert(not fresh())
a.enabled=true
assert(fresh()=="1")
native="stale"
tick(62)
scan(1499)
assert(count==1)
scan(1620)
assert(count==2)
print("Autonomous text timing, room and event gates, sender and pair cooldowns, control, delivery and one-time consumption passed.")
