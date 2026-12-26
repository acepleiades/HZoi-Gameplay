-- SPDX-License-Identifier: GPL-3.0-only
-- Short-lived scheduling for both native phone channels. No phone action invites anyone, claims
-- a venue, modifies native cooldowns, or retains a character across ticks.
local Initiative = require("NpcInitiative")
local Phone = require("EncounterPhone")
local Style = require("TextPersonality")
local Post = require("PostText")
local History = require("GameplayDiagnostics")
local M = {}
local MINUTE = 600000000
local duration = {yes=360, later=120, no=1440}
local conversations, effects, senderUntil, pairUntil, opportunities
local nextScan, cursor, lastTick, impressions

local function key(a,b)
    return a < b and a.."|"..b or b.."|"..a
end

function M.reset()
    conversations, effects, senderUntil, pairUntil, opportunities = {}, {}, {}, {}, {}
    impressions = {}
    nextScan, cursor, lastTick = 0, 0, nil
end
M.reset()

function M.interest(a,b,now)
    local k = key(a,b)
    local effect = effects[k]
    if effect and effect.untilTick > now then return effect.choice == "yes" and "yes" or "wait" end
    -- Don't interrupt a fresh exchange with a simultaneous in-person offer.
    -- An unanswered phone must not lock the pair out indefinitely.
    local c = conversations[k]
    if c and c.untilQuiet and now < c.untilQuiet then return "wait" end
end

function M.played(a,b,now)
    local k = key(a,b)
    local effect = effects[k]
    if effect and effect.choice == "yes" then
        if now and now < effect.untilTick then
            History.record("text_interest_used", {initiator=a,partner=b})
        end
        effects[k] = nil
    end
    conversations[k] = nil
end

function M.followup(a,b,now,ticket)
    if not ticket or not ticket.post then return end
    local delay = math.random(5,30)
    conversations[key(a,b)] = {from=a,to=b,ticket=ticket,at=now+delay*MINUTE,
        autoUntil=now+360*MINUTE,expires=now+1440*MINUTE}
    History.record("text_followup_pending",{sender=a,recipient=b,template=ticket.id,
        family=ticket.post.family,previous=ticket.post.previous,streak=ticket.post.streak,delay=delay})
end

function M.sent(a,b,now,ticket,auto)
    local k = key(a,b)
    pairUntil[k] = now + 1440*MINUTE
    if auto then senderUntil[a] = now + 480*MINUTE end
    if not ticket then return end
    local delay = math.random(5,30)
    conversations[k] = {from=a,to=b,ticket=ticket,at=now + delay*MINUTE,
        untilQuiet=now + 30*MINUTE,autoUntil=now + 360*MINUTE,expires=now + 1440*MINUTE}
    History.record("text_opener", {sender=a,recipient=b,template=ticket.id,autonomous=auto,delay=delay})
end

local function awake(person)
    if not Initiative.isPresent(person) then return false end
    if Style.getMood(person) == "Sleep" then return false end
    local interaction = person:GetComponent(inzoi.EB2ComponentType.Interaction)
    local bag = interaction and interaction:GetCurrentInteractionBagId()
    return bag ~= nil and not tostring(bag):lower():find("sleep",1,true)
end

local function allowed(a,b)
    local events = require("SocialEvents")
    return not events.check(events.inspect(a), events.inspect(b))
end

local function checkReply(c,now,actor,busy,controlled,voice)
    if now >= c.expires then return "expired" end
    local a,b = actor(c.from),actor(c.to)
    if not a or not b then return end
    local status = Phone.response(a,b,c.ticket)
    if status ~= "pending" then return status end
    if c.attempted or now < c.at or now >= c.autoUntil then return end
    if not controlled or controlled == c.to or not Initiative.canAct(b) then return end
    if busy(c.from) or busy(c.to) or not awake(b) or not awake(a) or not allowed(a,b) then return end
    local choice = c.ticket.post and Post.choose(c.ticket.post,b)
        or Style.reply(voice(b), Style.getMood(b), c.ticket.id)
    -- Mark before the native call. Never retry if it throws after delivery.
    c.attempted = true
    status = Phone.response(a,b,c.ticket,choice)
    History.record("text_auto_reply", {sender=c.to, recipient=c.from, choice=choice, status=status})
    if status == "submitted" then return Phone.response(a,b,c.ticket) end
    return status
end

function M.pending()
    return next(conversations) ~= nil
end

function M.tick(now,actor,busy,controlled,voice)
    for k,c in pairs(conversations) do
        local ok, status = pcall(checkReply,c,now,actor,busy,controlled,voice)
        if not ok then
            History.record("text_reply_error", {sender=c.from,recipient=c.to,reason=History.errorCode(status)})
            conversations[k] = nil
        elseif status and status ~= "pending" then
            conversations[k] = nil
            if c.ticket.post then
                local plan=c.ticket.post
                local feeling,applied
                if plan.results[status] then
                    -- The ticket is gone before any side effect. A later closing,
                    -- reloaded conversation or failed buff cannot pay twice.
                    local a,b=actor(c.from),actor(c.to)
                    if a and b then feeling,applied=Post.apply(plan,status,a,b) end
                    if feeling then
                        local direction=c.from.."|"..c.to
                        impressions[direction]={untilTick=now+4320*MINUTE,feeling=feeling}
                    end
                end
                History.record("text_followup_reply",{sender=c.to,recipient=c.from,template=c.ticket.id,
                    family=plan.family,branch=status,voice=plan.recipient,reactor=plan.sender,
                    autonomous=c.attempted==true,feeling=feeling,applied=applied,
                    closing=plan.variants[status] or "primary",prior_streak=plan.streak,mood=plan.feeling})
            else
                if duration[status] then
                    effects[k] = {choice=status,untilTick=now + duration[status]*MINUTE}
                end
                History.record("text_reply", {sender=c.to,recipient=c.from,status=status,
                    autonomous=c.attempted == true,minutes=duration[status]})
            end
        end
    end
end

local function siteAt(point)
    local manager = inzoi.getB2Manager("FB2SiteManager")
    local site = manager and manager:FindClosestSite(point,false)
    if site and not site:IsFakeSite() and site:IsIn(point) then return site end
end

local function distanceWeight(site,p,q)
    local d2 = (p.X-q.X)^2 + (p.Y-q.Y)^2 + (p.Z-q.Z)^2
    if site and site:IsIn(q) == false then return 3 end
    if d2 < 800^2 then return 0 end
    if site and site:IsSameRoom(p,q) then return 0 end
    return 1
end

-- Only affects whom the original sender would text next. An impression
-- never waives a cooldown, eligibility check, or in-person invitation.
function M.preference(a,b,now)
    local entry=impressions[a.."|"..b]
    if not entry or now>=entry.untilTick then return 2 end
    if entry.feeling=="Stung" or entry.feeling=="SecondGuessing" then return 1 end
    return entry.feeling=="Determined" and 4 or 3
end

local function choose(sender,members,now,canOpen,canText)
    local a = sender.person
    if not canText(a) or not awake(a) then return end
    local phone = a:GetComponent(inzoi.EB2ComponentType.MobileMessage)
    if not phone then return end
    local eligibility = require("InvitationEligibility")
    local site, selected, total = siteAt(sender.location), nil, 0
    for _,candidate in ipairs(members) do
        local b = candidate.person
        local k = key(sender.id,candidate.id)
        if sender.id ~= candidate.id and not candidate.reserved and not conversations[k]
            and not effects[k] and not pairUntil[k] and canOpen(sender.id,candidate.id)
            and phone:HasContact(b:GetEntityId()) then
            local weight = distanceWeight(site,sender.location,candidate.location)
            if weight > 0 and canText(b) and awake(b) and eligibility.canInvite(a,b)
                and eligibility.canSelect(b,a) and allowed(a,b) then
                weight = weight * M.preference(sender.id,candidate.id,now)
                total = total + weight
                if math.random(total) <= weight then selected = candidate end
            end
        end
    end
    return selected
end

local function prune(t,now)
    for k,deadline in pairs(t) do if now >= deadline then t[k] = nil end end
end

-- Piggyback on initiative's spawned roster. Ordinary activities do not
-- reserve participants. Stagger phone work and bound expensive checks.
function M.scan(now,current,members,canOpen,canText,send)
    if lastTick and now < lastTick then M.reset() end
    lastTick = now
    if now < nextScan or #members == 0 then return end
    nextScan = now + 5*MINUTE
    prune(senderUntil,now)
    prune(pairUntil,now)
    for id,entry in pairs(impressions) do if now>=entry.untilTick then impressions[id]=nil end end
    for k,e in pairs(effects) do if e.untilTick <= now then effects[k] = nil end end
    local loaded = {}
    for _,m in ipairs(members) do loaded[m.id] = true end
    for id in pairs(opportunities) do if not loaded[id] then opportunities[id] = nil end end
    local checked = 0
    for _=1,#members do
        cursor = cursor % #members + 1
        local m = members[cursor]
        if not senderUntil[m.id] and not m.reserved then
            local due = opportunities[m.id]
            if not due then
                opportunities[m.id] = now + math.random(5,60)*MINUTE
            elseif now >= due then
                opportunities[m.id] = now + math.random(45,120)*MINUTE
                if Initiative.canAct(m.person,current.autonomy) then
                    checked = checked + 1
                    local other = choose(m,members,now,canOpen,canText)
                    if other then
                        local status,attempted = send(m,other,now)
                        History.record("text_auto_opener",{sender=m.id,recipient=other.id,status=status})
                        if attempted then return m.id,other.id end
                    end
                    if checked >= 4 then break end
                end
            end
        end
    end
end

return M
