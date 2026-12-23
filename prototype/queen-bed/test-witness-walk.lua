local Native = require("WitnessNative")

local queued, speech = {}, {}
local busy, occupiedFloor = false, false
local bodyAge
local function vector(x, y, z) return {X = x, Y = y, Z = z} end
UE = {FVector = vector}
local nativeWalk = {
    IsQueueEmpty = function() return not busy end,
    IsPlayingInteraction = function() return busy end,
    AddInteractionQueueByParam = function(_, actor, point, bag, reason)
        assert(actor.Value == -1 and bag == "HZoiGameplay_WitnessWalk" and reason == "reaction")
        queued[#queued + 1] = point
        return 37
    end,
}
local possessed = {Value = 10}
local witnessId = {Value = 20}
local nearId = {Value = 30}
local witness = {
    GetEntityId = function() return witnessId end,
    GetBodyAgeType = function() return bodyAge end,
    GetComponent = function() return nativeWalk end,
    GetLocation = function() return vector(250, 0, 15) end,
}
local near = {
    GetEntityId = function() return nearId end,
    GetLocation = function() return vector(0, 0, 15) end,
}
local grid = {IsOnWalkableGrid = function(_, spot) return not occupiedFloor and spot.X > 250 and spot.Z == 15 end}
local site = {
    GetSiteId = function() return "some-site" end,
    CheckReachablePoint = function() return true end,
    IsExistInternalPath = function(_, _, point, params)
        assert(point.Z == 15 and params.EntityId == witnessId and not params.bIgnorePermission)
        return true
    end,
}
inzoi = {
    EB1BodyAgeType = {Baby = 4, Youth = 3, Adult = 2},
    EB1ScriptReason = {Howling = "howling"},
    EB1BaseObject = {Self = "self"},
    EB1ExecuteType = {AddSpeechBubble = "speech"},
    EB2ComponentType = {Interaction = "interaction"},
    EB1InteractionPlayReason = {Reaction = "reaction"},
    FB2ControllerSystem = {GetPossessEntityId = function() return possessed end},
    FB1Execute = function() return {} end,
    FB2ScriptContext = function(speaker, target) return {speaker = speaker, target = target} end,
    FB2Script_SpeechBubble = {Execute_AddSpeechBubble = function(ctx, command)
        assert(ctx.speaker == witnessId and ctx.target == nearId and command.Command == "speech")
        speech[#speech + 1] = command.S1
    end},
    FB1NavigationQueryParams = function() return {} end,
    FB1EntityId = function() return {Value = -1} end,
    getB2Manager = function() return {
        FindClosestSite = function() return site end,
        IsLocatedInSite = function() return true end,
    } end,
    getB2Subsystem = function() return grid end,
}
local ages = inzoi.EB1BodyAgeType
for _, age in ipairs({ages.Baby, ages.Youth, ages.Adult}) do
    bodyAge = age
    local bubble = Native.sayAsWitness(witness, near, "Uncomfortable")
    assert((bubble ~= nil) == (age == ages.Adult))
    assert(Native.walkAway(witness, near) == 37)
end
assert(#speech == 1 and #queued == 3, "Speech age and ability to walk are independent")
busy = true
assert(not Native.walkAway(witness, near))
busy, occupiedFloor = false, true
assert(not Native.walkAway(witness, near))
occupiedFloor, possessed = false, witnessId
assert(Native.walkAway(witness, near) == 37 and #queued == 4, "Possession permits a reaction")

local Reaction = require("WitnessReaction")
local who, target = "20", "30"
local ghost, seated, claimed, refuse, synchronous, paused, protected, coop, refuseCancel
local flinches, serial = 0, 100
local active, canceled, notes = nil, {}, {}
local enqueueWalk = nativeWalk.AddInteractionQueueByParam
require("GameplayDiagnostics").record = function(event, data)
    notes[#notes + 1] = {event, data.status, data.reason}
end
local function actor(id)
    if id == who or id == "21" then return witness end
    if id == target then return near end
end
local function unavailable() return claimed end
local function begin(session, id)
    Reaction.begin(id or who, target, session or "session", actor, unavailable)
end
local function event(kind, key, seen, bag)
    Reaction.event(kind, who, seen or target, {interaction_queue_id = key or serial,
        interaction_bag_id = bag or Reaction.bag})
end
local function tick(seconds)
    for _ = 1, seconds or 1 do
        Reaction.tick(seconds and 1 or .05, actor, unavailable, function() return not paused end)
    end
end
inzoi.EB2ComponentType.Posture = "posture"
inzoi.EB1AddInteractionQueueResult = {Success = 37}
inzoi.EB1InteractionCancelReason = {Reaction = 100, User = 1}
inzoi.EB1InteractionPlayReason = {Reaction = "reaction", Autonomy = 8, User = 3, UserActiveInteraction = 47}
function witness:CheckGhostInteractionReason() return ghost end
function nativeWalk:IsStanding() return not seated end
function nativeWalk:IsQueueEmpty() return #self.InteractionQueue == 0 end
function nativeWalk:IsPlayingInteraction() return active ~= nil end
function nativeWalk:IsCurrentInteractionCoop() return coop end
function nativeWalk:IsCurrentInteractionNeverInterrupt() return false end
function nativeWalk:CanCancelCurrentInteraction(reason, ignore)
    assert(ignore == -1, "Retail requires the ignored queue ID")
    return not protected and reason == 100
end
function nativeWalk:IsCurrentInteractionUserPlayReason() return active.PlayReason == 3 end
function nativeWalk:GetCurrentInteractionQueueId() return active and active.InteractionQueueId or -1 end
function nativeWalk:GetCurrentInteractionBagId() return active and active.InteractionBagId or "None" end
function nativeWalk:GetCurrentInteractionPlayReason() return active.PlayReason end
local function order(key, reason)
    return {InteractionQueueId = key, PlayReason = reason or 3, InteractionBagId = "Sleep_Bed02"}
end
function nativeWalk:TryCancelInteraction(key, reason)
    if reason == 100 then
        assert(active and key == active.InteractionQueueId and self.InteractionQueue[1].InteractionBagId == Reaction.bag)
        if refuseCancel then return false end
    end
    canceled[#canceled + 1] = key
    if active and key == active.InteractionQueueId then
        active = nil
    else
        for idx, row in ipairs(self.InteractionQueue) do
            if row.InteractionQueueId == key then table.remove(self.InteractionQueue, idx) break end
        end
    end
    return true
end
local function promote()
    active = table.remove(nativeWalk.InteractionQueue, 1)
    event("started", active.InteractionQueueId, nil, active.InteractionBagId)
end
local function finish()
    event("finished", active.InteractionQueueId, nil, active.InteractionBagId)
    active = nil
end
function nativeWalk:AddInteractionQueueByParam(person, spot, bag, reason, front, ...)
    if bag == Reaction.walk then
        enqueueWalk(self, person, spot, bag, reason, front, ...)
    else
        assert(person.Value == nearId.Value and bag == "HZoiGameplay_WitnessStartled")
        assert(reason == "reaction" and front)
        if refuse then return 1 end
        flinches = flinches + 1
    end
    serial = serial + 1
    table.insert(self.InteractionQueue, 1, {InteractionBagId = bag, InteractionQueueId = serial, PlayReason = reason})
    if synchronous then promote() end
    return 37
end
local function clear()
    Reaction.reset()
    nativeWalk.InteractionQueue, active, queued, canceled, flinches = {}, nil, {}, {}, 0
    seated, ghost, claimed, refuse, synchronous, protected, coop, refuseCancel = false, false, false, false, false, false, false, false
end
clear()
begin()
begin("other")
assert(flinches == 1 and #queued == 0)
promote()
event("finished", serial - 1)
event("finished", serial, "99")
event("finished", serial, nil, Reaction.walk)
tick()
assert(#queued == 0, "Stale events must not release the walk")
finish()
assert(#queued == 0, "Wait until the next tick before walking")
tick()
promote()
finish()
tick()
assert(#queued == 1)
Reaction.unload(who)
paused = true
tick(90)
paused = false
tick(59)
begin("second")
assert(flinches == 1 and notes[#notes][3] == "cooldown")
tick(1)
begin("third")
assert(flinches == 2, "Cooldown expires in simulation time")

for _, reason in ipairs({3, 8, 47, "User", "Autonomy"}) do
    clear()
    active = order(52, reason)
    begin()
    assert(canceled[1] == 52 and flinches == 1 and not active)
    promote()
    finish()
    tick()
    assert(#queued == 1 and #canceled == 1)
    promote()
    finish()
    begin("another")
    assert(flinches == 1)
    begin("another", "21")
    assert(flinches == 2, "Each witness gets an independent cooldown")
end

clear()
active = order(64)
begin()
active = order(65) -- A new order has already become current before tick.
tick()
assert(canceled[2] == serial and active.InteractionQueueId == 65 and nativeWalk:IsQueueEmpty())

for _, phase in ipairs({"queued", "started", "finished", "walking"}) do
    clear()
    active = order(55)
    begin()
    if phase ~= "queued" then promote() end
    if phase == "finished" or phase == "walking" then finish() end
    if phase == "walking" then tick() promote() end
    table.insert(nativeWalk.InteractionQueue, order(57))
    tick()
    assert(canceled[1] == 55 and (#canceled == 1 and phase == "finished" or canceled[2] == serial))
    assert(nativeWalk.InteractionQueue[1].InteractionQueueId == 57 and #nativeWalk.InteractionQueue == 1)
    event("finished")
    tick()
    begin("again")
    assert(flinches == 1 and #queued == (phase == "walking" and 1 or 0))
end

clear()
active = order(52)
nativeWalk.InteractionQueue = {order(53)}
begin()
promote()
tick()
assert(active and #canceled == 1, "The previous queue is preserved")
finish()
tick()
assert(#queued == 0 and nativeWalk.InteractionQueue[1].InteractionQueueId == 53)

for _, reason in ipairs({"canceled", "unload", "target_unload", "reset", "busy", "claimed", "ghost", "timeout"}) do
    clear()
    synchronous = true
    begin()
    assert(flinches == 1)
    if reason == "canceled" then event("canceled")
    elseif reason == "unload" then Reaction.unload(who)
    elseif reason == "target_unload" then Reaction.unload(target)
    elseif reason == "reset" then Reaction.reset()
    elseif reason == "claimed" then claimed = true
    elseif reason == "ghost" then ghost = true
    elseif reason == "timeout" then tick(16) end
    event("finished")
    active = reason == "busy" and order(97) or nil
    tick()
    assert(#queued == 0, reason .. " must prevent a delayed walk")
end

for _, reason in ipairs({"protected", "coop", "ghost", "claimed", "refuse", "cancel_refused", "native"}) do
    clear()
    active = order(60, reason == "native" and 33 or 3)
    protected, coop, ghost, claimed = reason == "protected", reason == "coop", reason == "ghost", reason == "claimed"
    refuse, refuseCancel = reason == "refuse", reason == "cancel_refused"
    begin()
    assert(active and active.InteractionQueueId == 60 and #queued == 0 and #nativeWalk.InteractionQueue == 0)
    assert(not canceled[1] or (reason == "cancel_refused" and canceled[1] == serial))
end

for _, reason in ipairs({"seated", "refused"}) do
    clear()
    seated, refuse = reason == "seated", reason == "refused"
    begin()
    assert(#queued == 1 and flinches == 0, "Idle fallback keeps the original walk")
end
print("Witness reaction, active orders, controlled witnesses, cooldown, reissue and fallback passed.")
