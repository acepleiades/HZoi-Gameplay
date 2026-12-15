-- Run from prototype/queen-bed with the SceneZOI SDK on the Lua module search path.
package.path = "HZoiGameplay_4BD2AC16/lua/B1/?.lua;HZoiGameplay_4BD2AC16/lua/B2/?.lua;" .. package.path
local Json = require("SceneZOIAddon.Json")
local Walls = require("WitnessWalls")
package.loaded.Localization = {culture = function() return "fr-fr" end}
local TraceBridge = require("WitnessTraceBridge")

local function vec(x, y, z) return {X = x, Y = y or 0, Z = z or 0} end
local function actor(id, x, participant)
    local mesh = {
        GetBoneIndex = function() return 1 end,
        GetSocketTransform = function() return {Translation = vec(x)} end,
    }
    local head = {
        GetName = function() return "Head" end,
        GetBoneIndex = function() return 1 end,
        GetSocketTransform = function() return {Translation = vec(x)} end,
    }
    return {
        id = id,
        Mesh = participant and mesh or nil,
        K2_GetActorLocation = function() return vec(x) end,
        K2_GetComponentsByClass = function() return {head} end,
    }
end
local characters = {
    [1] = actor("1", 0, true), [2] = actor("2", 30, true), [3] = actor("3", 2000, true),
    [4] = actor("4", 2020), [5] = actor("5", 3000),
}
local traced, replies, participantCount, replySize = {}, {}, 3, 0
local staticObstruction = {}
local doorTargets = {}
local simpleOnlyWalls = {[108] = 0, [111] = 7}
local door
local fartherWall = setmetatable({}, {
    __index = function() error("The wall does not expose door components") end,
})
local function primitive(name, blocks, queryEnabled, simpleOnly)
    return {
        GetName = function() return name end,
        K2_IsQueryCollisionEnabled = function() return queryEnabled ~= false end,
        GetCollisionResponseToChannel = function(_, channel) assert(channel == 7); return 2 end,
        K2_LineTraceComponent = function(_, _, target, complex, draw, persistent)
            assert(type(complex) == "boolean" and not draw and not persistent)
            return blocks[target.X] == true or (not complex and simpleOnly and simpleOnly[target.X] == true) or false
        end,
    }
end
local proxy = primitive("InvisiblePlayerBlockingWall", {[101] = true, [102] = true, [103] = true,
    [104] = true, [105] = true, [106] = true, [107] = true})
local firstLeaf = primitive("DoorMesh", {[101] = true, [105] = true}, true, {[109] = true, [112] = true})
local secondLeaf = primitive("SecondDoorMesh", {[102] = true})
local frame = primitive("DoorFrame", {[107] = true})
local trigger = primitive("DoorAccessCheckBox", {[103] = true}, false)
door = {
    InvisibleBlockingWallComponent = proxy,
    DoorMeshComponent = firstLeaf,
    SecondDoorMeshComponent = secondLeaf,
    K2_GetComponentsByClass = function(_, class)
        assert(class == "primitive")
        return {proxy, firstLeaf, secondLeaf, frame, trigger}
    end,
}
UE = {
    FVector = vec, FHitResult = function() return {} end,
    USkeletalMeshComponent = {StaticClass = function() return true end},
    UPrimitiveComponent = {StaticClass = function() return "primitive" end},
    ECollisionChannel = {ECC_Visibility = 7, ECC_WorldStatic = 0},
    ECollisionResponse = {ECR_Block = 2},
    UGameplayStatics = {BreakHitResult = function(hit)
        return true, false, 0, 0, nil, nil, nil, nil, nil, hit.actor, hit.component
    end},
}
inzoi = {
    EB1ManagerType = {Entity = "entity"},
    UB1System = {Get = function()
        return {ManagerMap = {Find = function()
            return {CharacterMap = {ToTable = function() return characters end}}
        end}}
    end},
    UB1FunctionLibrary = {B1LineTraceSingle = function(hit, witness, _, target, complex, ignored, channel)
        assert(witness == ignored[1])
        local skippingDoor = ignored[participantCount + 2] == door
        assert(#ignored == participantCount + (skippingDoor and 2 or 1))
        assert(channel == 7 or channel == 0)
        local simpleProxy = not complex and channel == 0 and (target.X == 109 or target.X == 110)
        assert(not skippingDoor or channel == 7 or simpleProxy, "Each channel handles its own door hit")
        traced[#traced + 1] = {id = witness.id, channel = channel, x = target.X,
            skippedDoor = skippingDoor, complex = complex}
        if not complex and simpleOnlyWalls[target.X] == channel then return true end
        if (channel == 7 and doorTargets[target.X]) or simpleProxy then
            if not skippingDoor then
                hit.actor, hit.component = door, proxy
                return true
            end
            if doorTargets[target.X] == "wall_behind_door" then
                hit.actor, hit.component = fartherWall, {}
                return true
            end
            return false
        end
        if channel == 7 then return target.X == 30 end
        return staticObstruction[target.X] == true
    end},
    message = {send_to_sim = function(id, kind, content)
        assert(id == "owner" and kind == "HZoiGameplay.WitnessResult")
        replySize = #content
        replies[#replies + 1] = Json.decode(content)
    end},
}
local owner = {GetEntityId = function() return "owner" end}
local function request(ids, extra)
    local message = {token = "session.1", revision = 2, participants = ids}
    for key, value in pairs(extra or {}) do message[key] = value end
    local before = #replies
    TraceBridge.reply(owner, Json.encode(message))
    if #replies > before then Walls.resolve(replies[#replies], ids) end
end

request({"1", "2", "3"})
assert(#replies == 1, "Sample the witness near the third participant")
for _, ray in ipairs(traced) do
    assert(ray.id == "4")
    if ray.x == 30 then assert(ray.channel == 7, "Skip the second ray when Visibility is blocked") end
end
local reply = replies[1]
assert(reply.token == "session.1" and reply.revision == 2 and reply.language == "fr-fr")
assert(#reply.observations == 1)
local witness = reply.observations[1]
assert(witness.id == "4" and witness.visible["1"] and witness.visible["3"] and not witness.visible["2"])

local wholeRoster = {}
characters = {}
for id = 1, 33 do
    wholeRoster[id] = tostring(id)
    characters[id] = actor(wholeRoster[id], id, true)
end
request({"1"})
request({"1", "2", "1"})
request({"1", "01"})
request({"1", "a"})
request({"1", "111111111111111111111"})
request(wholeRoster)
assert(#replies == 1, "Invalid requests must not invoke the native witness trace")

wholeRoster[33] = nil
characters[33] = actor("33", 40)
participantCount = 32
request(wholeRoster)
assert(#replies == 2 and #replies[2].observations == 1)
assert(replies[2].observations[1].visible["32"], "Support the largest SceneZOI roster")

participantCount = 2
characters = {[1] = actor("1", 0, true), [2] = actor("2", 30, true), [4] = actor("4", 50)}
request({"1", "2"})
assert(#replies == 3 and replies[3].observations[1].visible["1"] and not replies[3].observations[1].visible["2"])
characters, wholeRoster, participantCount = {}, {}, 32
for index = 1, 57 do
    local id = "123456789012345678" .. ("%02d"):format(index)
    characters[{Value = id}] = actor(id, 100 + index, index <= participantCount)
    if index <= participantCount then wholeRoster[index] = id end
end
request(wholeRoster)
assert(#replies == 4 and #replies[4].observations == 24, "Keep the nearby witness cap")
assert(replySize > 0 and replySize <= 32768, "A full trace must fit the B2 decoder budget")
local fullReplySize = replySize
local points = {["1"] = {x = 30, y = 0, z = -100}, ["2"] = {x = 30, y = 10, z = -100}}
participantCount = 2
characters = {[1] = actor("1", 2, true), [2] = actor("2", 10, true), [4] = actor("4", 50)}
request({"1", "2"}, {kind = "arrival", points = points})
assert(replies[5].kind == "arrival" and replies[5].token == "session.1"
    and #replies[5].observations == 0, "Trace to the exact prepared X/Y, and stop at blocking geometry")
points["1"].x = 20
for id = 5, 32 do characters[id] = actor(tostring(id), 55 + id) end
request({"1", "2"}, {kind = "arrival", points = points})
assert(#replies[6].observations == 29, "Do not drop arrival observers at the playback limit")
characters[33] = actor("33", 70)
characters[33].K2_GetComponentsByClass = function() return {} end
request({"1", "2"}, {kind = "arrival", points = points})
local missingView
for _, observation in ipairs(replies[7].observations) do
    if observation.id == "33" then missingView = observation end
end
assert(missingView and missingView.view_unavailable,
    "B2 needs the ID to distinguish an untraceable ghost from a living observer")
request({"1", "2"}, {kind = "arrival", points = {}})
assert(#replies == 7, "Reject a malformed arrival point before native calls")

request({"1", "2"}, {baseline = {"32", "33", "34"}, arrival_reactions = true})
local baselineAbsent = replies[8].baseline_absent
assert(#baselineAbsent == 1 and baselineAbsent[1] == "34",
    "Track continuity even over the playback limit, without clearing an unknown eye position")
for _, observation in ipairs(replies[8].observations) do assert(observation.id ~= "32") end
local visibleAtStart = replies[8].baseline_visible
assert((visibleAtStart["32"] == "1" or visibleAtStart["32"] == "2")
    and not visibleAtStart["33"] and not visibleAtStart["34"],
    "Prove an already-qualified bystander is in view even beyond the regular observation cap")
characters[32] = actor("32", 6000)
request({"1", "2"}, {baseline = {"32", "33", "34"}})
baselineAbsent = replies[9].baseline_absent
assert(#baselineAbsent == 2 and baselineAbsent[1] == "32" and baselineAbsent[2] == "34")
assert(not replies[9].baseline_visible, "Subsequent playback traces omit the arrival-specific map")

characters = {[1] = actor("1", 20, true), [2] = actor("2", 30, true), [4] = actor("4", 50)}
staticObstruction[20] = true
request({"1", "2"})
assert(#replies[10].observations == 0, "A wall that only blocks WorldStatic cannot create a walk-in")
local nearWall = {["1"] = {x = 20, y = 0, z = 0}, ["2"] = {x = 30, y = 10, z = 0}}
request({"1", "2"}, {kind = "arrival", points = nearWall})
assert(#replies[11].observations == 0, "A wall that only blocks WorldStatic cannot deny arrival")
staticObstruction[20] = nil
request({"1", "2"}, {kind = "arrival", points = nearWall})
assert(#replies[12].observations == 1, "One arrival spot visible through a clear opening is sufficient")
local sightline = replies[12].observations[1]
assert(sightline.visible_target == "1" and sightline.observer_eye.x == 50 and sightline.target_point.x == 20,
    "An arrival observation identifies the exact sightline")
request({"1", "2"})
assert(replies[13].observations[1].visible["1"], "A clear sightline can still produce a walk-in")

for x = 101, 107 do doorTargets[x] = "door" end
doorTargets[112] = "door"
doorTargets[104] = "wall_behind_door"
staticObstruction[106] = true
local function doorReply(first, second, arrival)
    characters = {[1] = actor("1", first, true), [2] = actor("2", second, true), [4] = actor("4", 50)}
    local index, ray = #replies + 1, #traced + 1
    request({"1", "2"}, arrival and {kind = "arrival", points = {
        ["1"] = {x = first, y = 0, z = 0}, ["2"] = {x = second, y = 0, z = 0},
    }} or nil)
    local current = replies[index]
    assert(current and not current.diagnostic, current and current.diagnostic or "Missing door trace reply")
    return current.observations, ray
end

assert(#doorReply(101, 30) == 0, "A closed door leaf must block the ray through the permission box")
assert(#doorReply(102, 30, true) == 0, "A partial opening can leave the second door leaf in the ray")
local open, firstRay = doorReply(103, 105)
assert(#open == 1 and open[1].visible["1"] and not open[1].visible["2"],
    "An open gap is visible while the swung leaf still blocks another ray")
local retriedOpenRay, checkedOtherLeaf = false, false
for index = firstRay, #traced do
    local ray = traced[index]
    retriedOpenRay = retriedOpenRay or (ray.x == 103 and ray.channel == 7 and ray.skippedDoor)
    checkedOtherLeaf = checkedOtherLeaf or (ray.x == 105 and ray.channel == 7 and not ray.skippedDoor)
end
assert(retriedOpenRay and checkedOtherLeaf, "Skipping the permission box must be specific to one ray")
assert(#doorReply(103, 30, true) == 1, "An open doorway can expose an arrival point")
assert(#doorReply(104, 30) == 0, "A separate Visibility occluder behind the open door still blocks the ray")
assert(#doorReply(106, 30) == 0, "A solid WorldStatic obstruction behind the open door still blocks the ray")
assert(#doorReply(107, 30) == 0, "The door frame still blocks sight when the leaves are out of the ray")
assert(#doorReply(108, 30, true) == 0, "A wall with only simple WorldStatic collision protects the venue")
assert(#doorReply(111, 30) == 0, "A wall with only simple Visibility collision prevents a walk-in")
assert(#doorReply(109, 30, true) == 0, "A closed door can have only a simple WorldStatic proxy and leaf")
assert(#doorReply(110, 30, true) == 1, "An open doorway can still be visible when its proxy blocks simple WorldStatic")
assert(#doorReply(112, 30, true) == 0, "A door found by a complex ray can have a simple-only leaf")

characters, wholeRoster, participantCount = {}, {}, 32
local maxBaseline = {}
for index = 1, 160 do
    local id = "12345678901234567" .. ("%03d"):format(index)
    characters[{Value = id}] = actor(id, 200 + index, index <= participantCount)
    if index <= participantCount then
        wholeRoster[index] = id
    else
        maxBaseline[#maxBaseline + 1] = id
    end
end
request(wholeRoster, {baseline = maxBaseline, arrival_reactions = true})
local fullArrival = replies[#replies]
assert(replySize <= 32768 and #fullArrival.observations == 24)
for _, id in ipairs(maxBaseline) do assert(fullArrival.baseline_visible[id]) end

local arrivalPoints = {}
for _, id in ipairs(wholeRoster) do arrivalPoints[id] = {x = 200, y = -123, z = 0} end
request(wholeRoster, {kind = "arrival", points = arrivalPoints})
local maxArrival = replies[#replies]
assert(not maxArrival.diagnostic and #maxArrival.observations == 128 and replySize <= 32768,
    "Sightline diagnostics for every arrival observer fit the simulation message budget")

print(("Witness trace bridge: door leaves, two-channel occlusion, bounded rosters, correlation and %d-byte full response passed."):format(fullReplySize))
