local minute = 600000000
local ticks, wallTime, speed, globalAutonomy, building = minute, 1000, 1, true, false
local scans = 0

local function candidate(id, x)
    local person = {id = id, x = x, spawned = true, dead = false, busy = false,
        rabbitHole = false, localAutonomy = true}
    function person:GetEntityId() return {Value = self.id} end
    function person:GetZoiGroupId() return {Value = self.group or -1} end
    function person:GetLocation() return {X = self.x, Y = 0, Z = 0} end
    function person:IsSpawned() return self.spawned end
    function person:IsDeath() return self.dead end
    function person:IsInRabbitHole() return self.rabbitHole end
    function person:GetComponent(name)
        assert(name == "Interaction")
        return {
            IsQueueEmpty = function() return not self.queued end,
            IsPlayingInteraction = function() return self.busy end,
            IsInteractionEnabled = function() return not self.blocked end,
            IsPendingCoop = function() return self.pendingCoop end,
            IsCurrentInteractionCoop = function() return self.currentCoop end,
            GetCurrentInteractionPlayReason = function() return self.reason end,
            GetCurrentInteractionBagId = function() return "RoutineTask" end,
            IsCurrentInteractionInfinite = function() return false end,
            IsCurrentInteractionAlmostFinished = function() return self.finishing end,
        }
    end
    return person
end

local people = {candidate(1, 0), candidate(2, 200), candidate(3, 400), candidate(4, 12000)}
local reserved = {}
local managers = {
    FB2TimeManager = {GetTimeScaleValue = function(_, ignorePause) assert(not ignorePause); return speed end},
    FB2AutonomyOptionManager = {
        GetGlobalOption = function() return {AutonomyEnable = {Value = globalAutonomy}} end,
        ResolveToggleOption = function(_, person, toggle) assert(toggle == "AutonomyEnable"); return person.localAutonomy end,
    },
    FB2EntityManager = {
        FindCharacter = function(_, id) return people[id.Value] end,
        GetAllEntities = function(_, kind) assert(kind == "Character"); scans = scans + 1; return people end,
    },
}
inzoi = {
    FB1ZoiGroupId = function() return {Value=-1} end,
    FB2TimeManager = {StaticGetCurrentTicks = function() return ticks end},
    FB2ControllerSystem = {GetPossessEntityId = function() return {Value = 1} end,
        IsBuildMode = function() return building end},
    getB2Manager = function(name) return managers[name] end,
    EB2ComponentType = {Interaction = "Interaction"},
    EB2EntityType = {Character = "Character"},
    EB1InteractionPlayReason = {Autonomy = "Autonomy", User = "User"},
    EB1AutonomyOptionType = {AutonomyEnable = "AutonomyEnable"},
}

local calls, mayStart, allowed = {}, true, {}
local function allow(first, second)
    allowed[first .. "|" .. second] = true
end
local rewinds = 0
local function scheduler(interest, textOpportunity)
    return require("NpcInitiative").new(function(first, second, started)
        assert(type(started) == "function")
        calls[#calls + 1] = {first, second, started = started}
        return mayStart, mayStart and "npc-test" or "busy"
    end, function(first, second)
        return allowed[first.id .. "|" .. second.id] == true
    end, function(id)
        return reserved[id] == true
    end, function() rewinds = rewinds + 1 end, interest, textOpportunity)
end

local realRandom, realTime, expected, seen = math.random, os.time, {}, {}
os.time = function() return wallTime end
math.random = function(limit)
    seen[#seen + 1] = limit
    return expected[#seen] and expected[#seen][2] or limit
end
local start = scheduler()
local function scan(realSeconds, gameMinutes, ...)
    wallTime = wallTime + realSeconds
    ticks = ticks + gameMinutes * minute
    expected, seen = {...}, {}
    local ok, reason = start()
    assert(#seen == #expected, ("Unexpected number of random draws: %d, expected %d"):format(#seen, #expected))
    for i, roll in ipairs(expected) do assert(seen[i] == roll[1], "Unexpected range for random draw " .. i) end
    return ok, reason
end

local function observeStart(call, firstRoll, secondRoll)
    expected, seen = {{481, firstRoll}, {481, secondRoll}}, {}
    local cooldown = assert(call.started())
    assert(#seen == 2 and seen[1] == 481 and seen[2] == 481, "Use two uniform half-range draws")
    assert(cooldown.started_tick == ticks)
    assert(cooldown.until_tick == ticks + cooldown.duration_minutes * minute)
    return cooldown
end

allow(2, 3)
allow(3, 4)
globalAutonomy = false
scan(0, 0); assert(scans == 0)
globalAutonomy, speed = true, 0
scan(5, 0); assert(scans == 0, "The live clock can be paused while wall time advances")
speed, building = 1, true
scan(5, 5); assert(scans == 0)
building, people[3].busy = false, true
scan(5, 5); assert(scans == 1 and #calls == 0)
people[3].busy, people[3].queued = false, true
scan(5, 5); assert(scans == 2 and #calls == 0)
people[3].queued, people[3].spawned = false, false
scan(5, 5); assert(scans == 3 and #calls == 0)
people[3].spawned, people[3].x = true, people[4].x
people[4].busy = true
scan(5, 5); assert(scans == 4 and #calls == 0)
people[3].x, reserved["3"] = 400, true
scan(5, 5); assert(scans == 5 and #calls == 0)
reserved["3"], people[4].busy = nil, false
scan(4, 20); assert(scans == 5, "Advancing the game clock cannot trigger an early opportunity")
scan(1, 1 / 60, {12, 2})
assert(scans == 6 and #calls == 0, "A regular eligible pair must pass the one-in-12 draw")

mayStart = false
local ok, reason = scan(5, 5 / 60, {12, 1})
assert(ok == false and reason == "busy" and #calls == 1)
scan(5, 5 / 60)
scan(5, 5 / 60)
mayStart = true
ok, reason = scan(5, 15, {12, 1})
assert(ok and reason == "npc-test" and #calls == 2, "Retry the same pair after a temporary failure")
scan(5, 5)
scan(5, 5)
scan(5, 5, {12, 1})
assert(#calls == 3, "Starting asynchronous venue setup does not consume the long cooldown")

scan(3, 3)
local cooldown = observeStart(calls[3], 241, 241)
assert(cooldown.duration_minutes == 40 * 60, "The two central draws give a 40-hour sender cooldown")
assert(calls[3].started() == nil and #seen == 2, "Duplicate start observations do not extend or reroll")
allow(3, 2)
scan(5, 11)
assert(#calls == 3, "The brief unordered retry still blocks reversing the same pending pair")
scan(5, 1, {12, 1})
assert(#calls == 4 and calls[4][1] == "3" and calls[4][2] == "2",
    "The invited partner is free to initiate and the cooled sender can receive")
allowed["3|2"], allowed["3|4"] = nil, nil
people[4].x = 650
allow(2, 4)
local scansBeforeClockJump = scans
scan(-100, 0)
assert(scans == scansBeforeClockJump + 1 and #calls == 4, "A backward wall-clock adjustment keeps game cooldowns")
ticks = cooldown.until_tick - minute
scan(5, 0)
assert(#calls == 4, "A cooled sender cannot start with any partner")
scan(5, 1, {12, 12}, {12, 1})
assert(#calls == 5 and calls[5][1] == "2" and calls[5][2] == "4",
    "At the deadline the sender can start with a different partner")

assert(rewinds == 0, "Wall-clock changes leave venue history alone")
local obsolete = calls[5].started
scan(1, 10)
ticks = ticks - 5 * minute
assert(obsolete() == nil and #seen == 0, "Reject an old-world start arriving before the rewind poll")
scan(1, 0, {12, 12}, {12, 1})
assert(rewinds == 1, "A game-clock rewind resets venue history even between scans")
assert(#calls == 6 and calls[6][2] == "4", "Read game-clock rewinds even between real-time scans")
ticks = ticks + 1000 * minute
assert(obsolete() == nil)
local beforeForwardJump = scans
scan(300, 0, {12, 1}, {12, 12})
assert(scans == beforeForwardJump + 1 and #calls == 7 and calls[7][2] == "3",
    "A forward wall-clock jump samples once, and an obsolete start callback cannot affect the new world")

for _, boundary in ipairs({{1, 32}, {481, 48}}) do
    start = scheduler()
    calls, allowed = {}, {}
    allow(2, 3)
    scan(5, 0, {12, 1})
    local sampled = observeStart(calls[1], boundary[1], boundary[1])
    assert(sampled.duration_minutes == boundary[2] * 60, "The cooldown includes both 32- and 48-hour endpoints")
end

start = scheduler()
calls, allowed = {}, {}
allow(2, 3)
allow(3, 2)
allow(4, 3)
allow(3, 4)
scan(5, 5, {12, 1}, {12, 1}, {2, 2}, {2, 2})
assert(#calls == 1 and calls[1][1] == "4" and calls[1][2] == "3",
    "Choose a random passing pair, then a random eligible direction. A bidirectional pair gets only one opportunity")
start = scheduler()
calls, allowed = {}, {}
allow(1, 2)
allow(2, 1)
people[2].localAutonomy = false
people[2].x = 8500
people[2].busy, people[2].reason, people[2].finishing = true, "User", true
scan(5, 5)
assert(#calls == 0, "A finishing player action should be preserved")
people[2].reason, people[2].pendingCoop = "Autonomy", true
scan(5, 5)
assert(#calls == 0, "Someone already in a cooperative action is unavailable")
people[2].pendingCoop = false
scan(5, 5, {12, 1})
assert(#calls == 1 and calls[1][1] == "1" and calls[1][2] == "2",
    "The controlled Zoi can initiate for an available autonomy-off partner finishing a routine task")

start = scheduler()
calls, allowed = {}, {}
people[2].busy, people[2].localAutonomy = false, true
people[1].localAutonomy = false
allow(1, 2)
allow(2, 1)
scan(5, 5, {12, 1})
assert(#calls == 1 and calls[1][1] == "2" and calls[1][2] == "1",
    "The controlled Zoi can be the invited partner with autonomy off")

start = scheduler()
calls, allowed = {}, {}
people[2].x, people[3].x = 11000, 15000
allow(2, 3)
scan(5, 5, {12, 1})
assert(#calls == 1 and calls[1][1] == "2" and calls[1][2] == "3",
    "A local pair can start well away from the controlled Zoi")

-- Two eligible pairs share one participant with a duty. No random draws
-- or pair retry deadlines should be consumed while the event is active.
do
    start = scheduler()
    calls, allowed = {}, {}
    people[4].x = 15500
    allow(2, 3)
    allow(3, 4)
    local reads = {}
    local duty = {CurrentState = 3, EventDtId = "SocialEvent_Film_Shooting"}
    inzoi.EB1SiteEventState = {Playing = 3, Closing = 4}
    managers.FB2SiteEventManager = {GetCurrentSiteEvent = function(_, member)
        local id = member.Value
        reads[id] = (reads[id] or 0) + 1
        if id == 3 then return duty end
    end}
    scan(5, 0)
    assert(#calls == 0 and reads[2] == 1 and reads[3] == 1 and reads[4] == 1,
        "Check each eligible participant once per scan, regardless of invitation direction")
    duty = nil
    scan(5, 0, {12, 1}, {12, 12})
    assert(#calls == 1 and calls[1][1] == "2" and calls[1][2] == "3" and reads[3] == 2,
        "Once the duty ends, the very next scan can roll without waiting 15 game minutes")
    managers.FB2SiteEventManager = nil
end

-- A player-directed encounter also consumes this date's opportunity. Other
-- dates in the same city and invitations after the date remain eligible.
do
    local rememberDate
    start, rememberDate = scheduler()
    calls, allowed = {}, {}
    allow(2, 3)
    inzoi.EB2ComponentType.Posture = "Posture"
    inzoi.EB1ScriptReason, inzoi.EB1ConditionType = {}, {}
    inzoi.EB1BaseObject, inzoi.EB1CompareType = {}, {}
    inzoi.FB2ScriptContext, inzoi.FB1Condition = function() return {} end, function() return {} end
    inzoi.B2Script_SiteEvent = {Condition_IsPlayingSocialEventScenario=function() return false end}
    local date = {EventDtId="Date", CurrentState=3, SiteEventId={CityId="Dowon", Value=5}}
    local together = true
    managers.FB2SiteEventManager = {GetCurrentSiteEvent=function(_, member)
        if together or member.Value==2 then return date end
    end}
    for _, who in ipairs({people[2], people[3]}) do
        local get = who.GetComponent
        function who:GetComponent(name)
            if name == "Posture" then return {IsHoldingHand=function() return false end} end
            return get(self, name)
        end
        who.group = 60
    end
    rememberDate("3", "2", "Dowon:Date:5")
    scan(5, 20)
    assert(#calls == 0, "The opposite direction must not immediately invite again on this date")
    date.SiteEventId.Value = 6
    scan(5, 0, {12, 1})
    assert(#calls == 1, "A new date has a new opportunity")
    rememberDate("2", "3", "Dowon:Date:6")
    together, people[2].group = false, nil
    scan(5, 16)
    assert(#calls == 1, "An outsider's native group must be protected before rolling")
    people[3].group = nil
    scan(5, 0, {12, 1})
    assert(#calls == 2, "One Zoi still on the date cannot impose the shared-date limit on another")
    date = nil
    scan(5, 16, {12, 1})
    assert(#calls == 3, "After the date only ordinary cooldowns apply")
end

-- A player can issue a manual invitation during a ceremony. A controlled
-- Zoi choosing for themselves still follows the autonomous event policy.
do
    start = scheduler()
    calls, allowed = {}, {}
    people[1].localAutonomy = true
    people[2].x, people[2].group = 200, nil
    allow(1, 2)
    local wedding = {CurrentState = 3, EventDtId = "Wedding", MemberRoleInfos = {[1]="WeddingGuest"}}
    managers.FB2SiteEventManager = {GetCurrentSiteEvent = function(_, member)
        if member.Value == 1 then return wedding end
    end}
    scan(5, 0)
    assert(#calls == 0, "Never select the controlled Zoi autonomously during a wedding")
    wedding = nil
    scan(5, 0, {12, 1})
    assert(#calls == 1 and calls[1][1] == "1", "A blocked scan spends neither a roll nor a retry")
    managers.FB2SiteEventManager = nil
end

-- A positive reply only changes the opportunity roll and sender cooldown
-- for the chosen pair. All the normal eligibility checks stay active.
do
    local response
    local function interest(a, b, now)
        if a == "1" and b == "2" and now == ticks then return response end
    end
    local rememberDate
    start, rememberDate = scheduler(interest)
    calls, allowed = {}, {}
    people[3].x = 400
    allow(1, 2)
    scan(5, 0, {12, 1})
    local original = observeStart(calls[1], 481, 481)
    allow(1, 3)
    response = "yes"
    scan(5, 14) -- short retry survives a positive reply
    people[1].localAutonomy = false
    scan(5, 1)
    people[1].localAutonomy, people[2].queued = true, true
    scan(5, 0)
    people[2].queued, allowed["1|2"] = false, nil
    scan(5, 0)
    allow(1, 2)
    local duty = {CurrentState = 3, EventDtId = "SocialEvent_Film_Shooting"}
    managers.FB2SiteEventManager = {GetCurrentSiteEvent = function() return duty end}
    scan(5, 0)
    duty = {EventDtId="Date", CurrentState=3, SiteEventId={CityId="Dowon", Value=7}}
    people[1].group, people[2].group = 62, 62
    local get = people[1].GetComponent
    people[1].GetComponent = function(self, name)
        if name == "Posture" then return {IsHoldingHand=function() return false end} end
        return get(self, name)
    end
    rememberDate("2", "1", "Dowon:Date:7")
    scan(5, 0)
    people[1].GetComponent = get
    managers.FB2SiteEventManager, people[1].group, people[2].group = nil, nil, nil
    assert(#calls == 1, "Interest never bypasses other eligibility checks or the date limit")
    scan(5, 0, {4, 2})
    mayStart = false
    scan(5, 0, {4, 1})
    mayStart = true
    scan(5, 14)
    scan(5, 1, {4, 1})
    assert(#calls == 3 and calls[3][1] == "1" and calls[3][2] == "2",
        "A failed approach retains this pair's boost without inviting unrelated partners")
    local renewed = observeStart(calls[3], 1, 1)
    assert(renewed.until_tick == original.until_tick, "A short draw cannot shorten an older cooldown")
    response = nil -- EncounterWriting consumes interest at playback
    scan(5, 15)
    allow(2, 1)
    response = "wait"
    scan(5, 0)
    response = nil
    scan(5, 0, {12, 1})
    assert(#calls == 4 and calls[4][1] == "2", "After deferral, only the uncooled Zoi may initiate")
    observeStart(calls[4], 1, 1)
    response = "yes"
    allow(2, 3)
    scan(5, 15, {4, 1}, {2, 2})
    assert(#calls == 5 and calls[5][1] == "2" and calls[5][2] == "1",
        "Both directions can use the same pair opportunity when both senders are on cooldown")
end

-- The phone sees the full roster, even if ordinary activities temporarily
-- prevent invitations. Sending a text does not roll that same pair this scan.
do
    calls, allowed = {}, {}
    local roster, context, checked, count = nil, nil, nil, 0
    start = scheduler(nil, function(now, current, members)
        checked, context, roster, count = now, current, members, count + 1
        if count == 1 then return "2", "1" end
    end)
    people[3].busy, reserved["4"] = true, true
    allow(1, 2)
    allow(2, 1)
    local previous = scans
    scan(5, 0)
    assert(checked == ticks and context.playerId == "1" and context.autonomy == managers.FB2AutonomyOptionManager)
    assert(#roster == 4 and roster[3].person == people[3] and not roster[3].reserved
        and not roster[3].available and roster[4].reserved and not roster[4].available)
    scan(4, 0)
    assert(scans == previous + 1 and count == 1 and #calls == 0)
    scan(1, 0, {12, 1}, {2, 1})
    assert(#calls == 1 and count == 2, "A text alone does not use a pair retry or playback cooldown")
    people[3].busy, reserved["4"] = false, nil
    start = scheduler(function(a, b) if a == "1" and b == "2" then error("bad interest") end end,
        function() error("bad opener") end)
    allow(2, 3)
    scan(5, 0, {12, 1})
    assert(#calls == 2 and calls[2][2] == "3", "A failed phone hook must leave other pairs playable")
end

math.random, os.time = realRandom, realTime

print("NPC initiative passed: eligibility, cadence, directed fairness, sender-only playback cooldown, pair retry and world rewind.")
