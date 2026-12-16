-- SPDX-License-Identifier: GPL-3.0-only
-- Retail's GetCurrentSiteEvent returns a base event. The scenario toggle
-- comes from the native predicate, and the role is in a native map.
local M = require("SocialEvents")
local data, people, reads = {}, {}, {}
local manager = {GetCurrentSiteEvent = function(_, id)
    reads[id.Value] = (reads[id.Value] or 0) + 1
    return data[id.Value]
end}
inzoi = {
    FB1ZoiGroupId=function() return {Value=-1} end,
    EB2ComponentType={Interaction=1, Posture=2}, EB1InteractionPlayReason={SocialEventAction=33},
    EB1SiteEventState={Playing=3, Closing=4}, EB1ScriptReason={Coop=2}, EB1ConditionType={IsPlayingSocialEventScenario=240},
    EB1BaseObject={Self=1}, EB1CompareType={Equal=1},
    getB2Manager=function(key) assert(key=="FB2SiteEventManager"); return manager end,
    FB2ScriptContext=function(owner) return owner.Value end, FB1Condition=function() return {} end,
    B2Script_SiteEvent={Condition_IsPlayingSocialEventScenario=function(id, condition)
        assert(condition.Command==240 and condition.BaseObject==1 and condition.CompareType==1)
        return data[id].playlist or false
    end}
}
for i=1,3 do
    local actor = {id=i, group=-1, InteractionQueue={}}
    function actor:GetEntityId() return {Value=self.id} end
    function actor:GetZoiGroupId() return {Value=self.group} end
    function actor:GetComponent() return self end
    function actor:IsHoldingHand() return self.hold end
    function actor:IsPlayingInteraction() return self.active end
    function actor:GetCurrentInteractionPlayReason() return 33 end
    function actor:GetCurrentInteractionBagId() return "Co_Date_Waited_Talk" end
    function actor:GetCurrentInteractionQueueId() return 12 end
    people[i]=actor
end
local function join(i, dt, role, playlist)
    local e = {CurrentState=3, EventType=1, SiteEventId={CityId="City", Value=51}, EventDtId=dt,
        MemberRoleInfos={Find=function(_, member) assert(member.Value==i); return role end},
        CustomEventName="Never log this", playlist=playlist}
    data[i]=e
    return e
end
local function result()
    return M.check(M.inspect(people[1]), M.inspect(people[2]))
end
local busy, group, script = "social_event_busy", "social_event_group", "social_event_scripted"
join(3,"CompanyEvent_JobInterview")
assert(not result(), "A bystander on the property must not lock the pair")
for _,dt in ipairs({"CompanyEvent_JobInterview","CompanyEvent_JobPromotion","SocialEvent_ArtistAudition",
    "SocialEvent_Film_Shooting","SocialEvent_IdolRomanceInterview","SocialEvent_IdolDebutParty",
    "SocialEvent_Funeral","SocialEvent_Trial_Stealing","RandomVisitor_Robber","RandomEvent_Housewarming",
    "SocialEvent_Awards","SocialEvent_Awards_After_01","SocialEvent_Cahaya_DinnerShow_Jazz",
    "HighSchool_Test01","HighSchool_Test02","SchoolEvent_StudentInterview_Misconduct",
    "SchoolEvent_StudentInterview_Assault",
    "FireEvent","NewUnreviewedEvent"}) do
    local e=join(2,dt)
    assert(result()==busy,dt)
    e.CurrentState=4; assert(result()==busy)
    for _,s in ipairs({1,2,5}) do e.CurrentState=s; assert(not result()) end
end
for _,dt in ipairs({"SocialEvent_Graduation","SocialEvent_School_Prom","HighSchool_HouseParty",
    "HighSchool_Date_Home","HighSchool_CheerLeadingGroup_Cahaya","HighSchool_GymGroup_Blissbay",
    "HighSchool_Event_ArtGallery","SocialEvent_Prom_After_01","SocialEvent_Prom_After_02",
    "SocialEvent_Prom_After_03","RandomEvent_StudyGroup","RandomEvent_StudyGroup_Play",
    "GroupContext_Visit_HighTeen_ExLover"}) do
    local e = join(2, dt, nil, true)
    people[2].InteractionQueue = {{InteractionBagId="Dance", PlayReason=33}}
    assert(not result(), dt)
    e.CurrentState = 4
    assert(not result(), dt .. " closing")
    for _, bag in ipairs({"Bag_AutoFind_Chair_Sit_TakeExam_OnSeat", "Go_School_HighCounselling_Dowon"}) do
        people[2].InteractionQueue = {{InteractionBagId=bag}}
        assert(result()==busy, bag)
    end
    people[2].InteractionQueue = {}
end
local function shared()
    return M.sharedDateKey(M.inspect(people[1]), M.inspect(people[2]))
end
for _,k in ipairs({"Date","GroupContext_NightDate","RandomEvent_RomanceMeeting","RandomEvent_RomanceMeeting_Cahaya",
    "SocialEvent_Cahaya_NightMarketDate"}) do
    local a,b=join(1,k,"DateCouple"),join(2,k,"DateCouple")
    assert(not result())
    local notice = k == "Date" and script or busy
    a.playlist=true;assert(result()==notice)
    local function playback() return M.playingDateKey(people[1]:GetEntityId(), people[2]:GetEntityId()) end
    people[1].group,people[2].group=42,47
    assert(playback()=="City:"..k..":51", "A manual start still counts for the date even with separate groups")
    people[1].group,people[2].group=-1,-1
    b.CurrentState=4;assert(not playback());b.CurrentState=3
    a.playlist=false;people[1].hold=true;assert(result()==busy);people[1].hold=false
    assert(shared() == "City:" .. k .. ":51")
    b.SiteEventId.CityId="Other";assert(not result() and not shared() and not playback())
    b.SiteEventId.CityId="City";b.SiteEventId.Value=2;assert(not result() and not shared())
    b.SiteEventId=nil;assert(not result() and not shared() and not playback())
    data[2]=nil
    assert(not result() and not shared() and select(3,result())=="none")
    data[1]=nil
    join(2,k,"DateCouple")
    assert(not result() and not shared(), "A date is not exclusive in either direction")
end
-- The invited Zoi may belong to a group without having any calendar event.
data[1],data[2]=nil,nil
join(1,"Date","DateCouple")
people[2].group=60; assert(result()==group)
people[2].group=nil; assert(result()==group, "Unreadable membership must never imply ungrouped")
people[1].group,people[2].group=60,-1;assert(result()==group)
people[2].group=61; assert(result()==group)
people[2].group=60
assert(not result() and select(3,result())=="60" and not shared(), "An autonomous invitation can preserve a shared group")
join(2,"Date","DateCouple")
assert(not result() and shared())
assert(M.check(M.inspect(people[1]), M.inspect(people[2]), "none")==group)
assert(M.check(M.inspect(people[1]), M.inspect(people[2]), "61")==group)
people[1].group,people[2].group=-1,-1
data[1]=nil
for _,case in ipairs({
    {"SocialEvent_Cahaya_PoolParty","PartyGuest","DJ"},
    {"SocialEvent_Cahaya_BBQ","SocialEvent_Cahaya_BBQ_Applicant","SocialEvent_Cahaya_BBQ_Cook"},
    {"SocialEvent_Cahaya_BeachDining","SocialEvent_Cahaya_BeachDining_Guest","SocialEvent_Cahaya_BeachDining_Waiter"},
    {"SocialEvent_Cahaya_PrivateSpa","SocialEvent_Cahaya_PrivateSpa_Applicant","SocialEvent_Cahaya_PrivateSpa_Therapist"},
    {"SocialEvent_Awards_After_02","Velvet_Party_Guest","Velvet_Party_Bartender"},
    {"Wedding","WeddingGuest","WeddingSermon",true},
    {"Business_Event_Retirement","Retirement_Guest","Retirement_Main",true}
}) do
    join(2,case[1],case[2])
    assert((result()==busy)==(case[4]==true),case[1])
    join(2,case[1],case[3]);assert(result()==busy)
    join(2,case[1],nil);assert(result()==busy,"Missing role cannot release staff")
end
join(2,"SocialEvent_Cahaya_PoolParty","PartyGuest",true)
assert(not result(),"No ordered playlist at this event")
local event=join(2,"Party","PartyGuest",true)
assert(result()==script)
event.playlist=false;assert(not result())
people[2].active=true
local code,who=result()
assert(code==busy and who.status=="current" and who.queue_id==12)
people[2].active=false
people[2].InteractionQueue={{InteractionBagId="UserAction"},{InteractionBagId="Meeting",PlayReason="SocialEventAction",InteractionQueueId=14}}
code,who=result()
assert(code==busy and who.status=="queued" and who.queue_id==14 and who.bag=="Meeting")
assert(#people[2].InteractionQueue==2)
data[2]=nil
assert(result()==busy, "Queued event action still takes precedence")
people[2].InteractionQueue={}
assert(not result())
manager.GetCurrentSiteEvent=function() error("released userdata") end
inzoi.FB2SiteEventManager={StaticIsPlayingSiteEvent=function(member) return member.Value==2 end}
assert(not M.inspect(people[1]).block and M.inspect(people[2]).block=="event_data_unavailable")
print("Native event roles, date instances, phases, staff, queues and bystanders passed.")
