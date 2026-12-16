-- SPDX-License-Identifier: GPL-3.0-only
-- Per-member policy for autonomous invitations. A party on a lot says nothing about its other residents.
-- See docs/social-events.md for the native templates and their obligations.
local M = {}
local leisure, date, optional = {}, {date = true}, {noPlaylist = true}
-- Hidden story events have no panel where a player can pause the sequence.
local calendarPanel = {Date=true, Party=true, BirthdayParty=true, BirthdayParty_2=true,
    SocialEvent_GenderReveal=true}
local rules = {
    Date = date, GroupContext_NightDate = date,
    SocialEvent_Cahaya_NightMarketDate = date,
    RandomEvent_RomanceMeeting = date, RandomEvent_RomanceMeeting_Cahaya = date,

    Party = leisure, BirthdayParty = leisure, BirthdayParty_2 = leisure,
    SocialEvent_GenderReveal = leisure, RandomParty_Birthday = leisure,
    RandomParty_Reading = leisure, RandomParty_Swimming = leisure,
    RandomEvent_ClubDanceParty = leisure, RandomEvent_GirlsNight = leisure,
    RandomEvent_SocialMeetup = leisure, RandomEvent_SocialMeetup_Normal = leisure,
    RandomEvent_SocialMeetup_v01 = leisure, RandomEvent_SocialMeetup_v02 = leisure,

    SocialEvent_Cahaya_SandArt = optional,
    SocialEvent_Festival_Sea_Cahaya = optional, SocialEvent_Festival_FullHaul_Cahaya = optional,
    SocialEvent_Festival_Luck_Cahaya = leisure,
    SocialEvent_Cahaya_PoolParty = {noPlaylist = true, roles = {PartyMain=true, PartyGuest=true}},
    SocialEvent_Cahaya_BBQ = {roles = {SocialEvent_Cahaya_BBQ_Applicant=true, SocialEvent_Cahaya_BBQ_Guest=true}},
    SocialEvent_Cahaya_BeachDining = {noPlaylist = true,
        roles = {SocialEvent_Cahaya_BeachDining_Applicant=true, SocialEvent_Cahaya_BeachDining_Guest=true}},
    SocialEvent_Cahaya_PrivateSpa = {noPlaylist = true,
        roles = {SocialEvent_Cahaya_PrivateSpa_Applicant=true, SocialEvent_Cahaya_PrivateSpa_Guest=true}},
    -- A separate invitation to the after-party isn't the award ceremony.
    SocialEvent_Awards_After_02 = {roles = {Velvet_Party_Host=true, Velvet_Party_Guest=true, Velvet_Party_Attendee=true}},
    -- Wedding and retirement ceremonies reserve everyone for autonomy.
}
local schoolDuties = {
    HighSchool_Test01 = true,
    HighSchool_Test02 = true,
    SchoolEvent_StudentInterview_Misconduct = true,
    SchoolEvent_StudentInterview_Assault = true,
}
local freeSchoolEvents = {
    SocialEvent_School_Prom = true,
    SocialEvent_Graduation = true,
    GroupContext_Visit_HighTeen_ExLover = true,
    RandomEvent_StudyGroup = true,
    RandomEvent_StudyGroup_Play = true,
}
local function isFreeSchoolEvent(id)
    return not schoolDuties[id] and (freeSchoolEvents[id]
        or id:match("^HighSchool_") ~= nil or id:match("^SocialEvent_Prom_After_") ~= nil)
end

-- The written exam also runs through the school timetable.
local examActions = {
    Bag_AutoFind_Chair_Sit_TakeExam = true,
    Bag_AutoFind_Chair_Sit_TakeExam_OnSeat = true,
    Next_Bag_TakeExam_OnSeat_SpawnPaper = true,
    Bag_School_Sit_FocusExam = true,
    Bag_School_Sit_FocusExam_OnSeat = true,
    Next_Bag_FocusExam_OnSeat_SpawnPaper = true,
    Bag_School_Sit_Cheat = true,
    Bag_School_Sit_ExamSleep = true,
}
local function isSchoolDutyAction(bag)
    return examActions[bag] or bag:match("^Go_School_[A-Za-z]+Counselling_") ~= nil
end

local function getCurrent(manager, member)
    return manager:GetCurrentSiteEvent(member)
end

local function playing(member)
    return inzoi.FB2SiteEventManager.StaticIsPlayingSiteEvent(member)
end

function M.current(member)
    local manager = inzoi.getB2Manager("FB2SiteEventManager")
    local ok, event = pcall(getCurrent, manager, member)
    if ok then return event end
    -- The bound static function is a manager method in retail.
    if manager and manager.StaticGetCurrentSiteEvent then return manager:StaticGetCurrentSiteEvent(member) end
    return inzoi.FB2SiteEventManager.StaticGetCurrentSiteEvent(member)
end

local function roleFor(members, member)
    if not members then return end
    if members.Find then return members:Find(member) end
    return members[member.Value]
end

-- This is the game's Play/Pause switch, distinct from a Zoi's autonomy option.
-- FB2SiteEventBase doesn't expose the derived social event's scenario flag.
local function scripted(member)
    local context = inzoi.FB2ScriptContext(member, member, inzoi.EB1ScriptReason.Coop)
    local cond = inzoi.FB1Condition()
    cond.Command = inzoi.EB1ConditionType.IsPlayingSocialEventScenario
    cond.BaseObject, cond.CompareType = inzoi.EB1BaseObject.Self, inzoi.EB1CompareType.Equal
    cond.S1, cond.S2, cond.F1, cond.F2 = "None", "None", 0, 0
    return inzoi.B2Script_SiteEvent.Condition_IsPlayingSocialEventScenario(context, cond)
end

function M.isAction(reason)
    return reason ~= nil and (tostring(reason) == "SocialEventAction"
        or reason == inzoi.EB1InteractionPlayReason.SocialEventAction)
end

local function checkActions(person, info)
    local actions = person:GetComponent(inzoi.EB2ComponentType.Interaction)
    local function blocks(bag, reason)
        return isSchoolDutyAction(bag) or (not info.free_school_event and M.isAction(reason))
    end
    if actions:IsPlayingInteraction() then
        local bag = tostring(actions:GetCurrentInteractionBagId())
        if blocks(bag, actions:GetCurrentInteractionPlayReason()) then
            info.status, info.bag = "current", bag
            info.queue_id = actions:GetCurrentInteractionQueueId()
            return true
        end
    end
    for _, row in ipairs(actions.InteractionQueue or {}) do
        local bag = tostring(row.InteractionBagId)
        if blocks(bag, row.PlayReason) then
            info.status, info.bag = "queued", bag
            info.queue_id = row.InteractionQueueId
            return true
        end
    end
end

local function groupId(person)
    local id = person:GetZoiGroupId().Value
    if id == inzoi.FB1ZoiGroupId().Value and id ~= nil then return end
    assert(id > 0, "Invalid native group ID")
    return tostring(id)
end

local function inspectEvent(person, member, event, info)
    local dt, state = tostring(event.EventDtId), event.CurrentState
    info.site_event_dt, info.site_event_state, info.site_event_type = dt, state, event.EventType
    local id = event.SiteEventId
    if id then info.site_event_id, info.site_event_city = id.Value, tostring(id.CityId) end
    if isFreeSchoolEvent(dt) then
        info.free_school_event = true
        return
    end
    if state ~= inzoi.EB1SiteEventState.Playing then
        if state == inzoi.EB1SiteEventState.Closing then info.block = "closing" end
        return
    end
    local rule = rules[dt]
    local role = roleFor(event.MemberRoleInfos, member)
    if role then info.role = tostring(role) end
    if schoolDuties[dt] or not rule then info.block = "reserved_event"; return end
    if rule.roles and not rule.roles[info.role] then info.block = "event_duty"; return end
    info.date = rule.date
    -- Dates also protect an initially ungrouped pair. Another participant
    -- can belong to a native group without having an event of their own.
    info.protect_group = rule.date or info.group ~= nil
    if info.group_unavailable then info.block = "group_unavailable"; return end
    if rule.date then
        local posture = person:GetComponent(inzoi.EB2ComponentType.Posture)
        if posture and posture:IsHoldingHand() then info.block = "holding_hands"; return end
    end
    if not rule.noPlaylist then
        info.scripted = scripted(member)
        if info.scripted ~= false then info.block = "playlist" end
    end
end

-- Plain snapshots only. Never retain native event objects across a tick.
function M.inspect(person)
    local member = person:GetEntityId()
    local info = {participant = tostring(member.Value)}
    local readable, group = pcall(groupId, person)
    if readable then info.group = group else info.group_unavailable = true end
    local ok, event = pcall(M.current, member)
    if ok and event then
        local read = pcall(inspectEvent, person, member, event, info)
        if not read then info.block = "event_data_unavailable" end
    elseif not ok then
        info.site_event_lookup = "unavailable"
        -- A stale event object must not free someone the game still considers busy.
        local found, active = pcall(playing, member)
        if found and active then info.block = "event_data_unavailable" end
    end
    if checkActions(person, info) then info.block = "event_action" end
    return info
end

function M.denial(info)
    if info.block == "playlist" and info.scripted and calendarPanel[info.site_event_dt] then
        return "social_event_scripted"
    end
    if info.block then return "social_event_busy" end
end

-- Manual playback needs only date identity for autonomous repeat pacing.
-- Never inspect group, posture, script state or queues for this lookup.
local function playingDate(member)
    local event = M.current(member)
    if not event or event.CurrentState ~= inzoi.EB1SiteEventState.Playing then return end
    local dt = tostring(event.EventDtId)
    if rules[dt] ~= date then return end
    local id = event.SiteEventId
    if id then
        return {date=true, site_event_dt=dt, site_event_id=id.Value, site_event_city=tostring(id.CityId)}
    end
end

function M.playingDateKey(first, second)
    local a = playingDate(first)
    if a then return M.sharedDateKey(a, playingDate(second)) end
end

function M.sharedDateKey(a, b)
    if a.date and b and b.date and a.site_event_id and a.site_event_id == b.site_event_id
        and a.site_event_city == b.site_event_city and a.site_event_dt == b.site_event_dt then
        return a.site_event_city .. ":" .. a.site_event_dt .. ":" .. tostring(a.site_event_id)
    end
end

-- Return a start precondition for the pair. Keep it through the walk even
-- if the event ends before SceneZOI receives the request.
function M.check(a, b, expected)
    if a.block then return M.denial(a), a end
    if b and b.block then return M.denial(b), b end
    if not (expected or a.protect_group or (b and b.protect_group)) then return end
    if a.group_unavailable or (b and b.group_unavailable) then
        return "social_event_group", a.group_unavailable and a or b
    end
    local group = a.group or "none"
    if expected and group ~= expected then return "social_event_group", a end
    if b and a.group ~= b.group then
        return "social_event_group", (expected or not a.group) and b or a
    end
    return nil, nil, group
end

return M
