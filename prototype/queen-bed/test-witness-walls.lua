package.path = "HZoiGameplay_4BD2AC16/lua/B2/?.lua;" .. package.path
local Walls = require("WitnessWalls")

local function point(x, y, z)
    return {X = x, Y = y, Z = z or 150}
end

local function wall(key)
    return {WallKey = key, NodeFrom = -1, CutWalls = {}, MaskWalls = {}, HalfWalls = {}, HideWalls = {}}
end

-- Site-relative centimeters and packed wall keys from the two-bedroom layout.
-- The partition runs along x = 1037.5, from y = 87.5 to 562.5.
local partition = wall(6192625581490217)
local hallway = wall(6192625582735386)
local exterior = wall(844601023987738)
local door = {
    NodeFrom = 1441818, Start = 47, End = 153, Size = {X = 106, Y = 225.5}, CutMode = 0,
}
hallway.CutWalls = {door}
exterior.MaskWalls = {{
    NodeFrom = 196634, Start = 153, End = 346,
    Size = point(193, 0, 173), Location = point(912, 87.5, 104),
}}
local floor = {
    Graphs = {{
        FloorHeight = 0, BaseHeight = 0, WallHeight = 300,
        Nodes = {
            {Key = 196634, Edges = {196649}, Directions = {4}},
            {Key = 196649, Edges = {196634, 1441833}, Directions = {64, 1}},
            {Key = 1441833, Edges = {196649, 1441818}, Directions = {16, 64}},
            {Key = 1441818, Edges = {1441833}, Directions = {4}},
        },
    }},
    CustomWalls = {hallway, partition, exterior},
}

local function check(label, a, b, expected)
    local function direction(start, target)
        local blocked, key = Walls.blocks(floor, start, target)
        if expected then
            assert(blocked == true and key == expected.WallKey, label .. " should hit " .. expected.WallKey)
        else
            assert(not blocked, label .. " should be clear")
        end
    end
    direction(a, b)
    direction(b, a)
end

-- Both rays originally passed through the partition with interior walls lowered.
check("First arrival", point(761.87, 197.81, 131.72), point(1244.46, 168.68, 158.72), partition)
check("Second arrival", point(761.99, 200.04, 127.72), point(1350.21, 424.96, 157.72), partition)
check("Same bedroom", point(760, 200), point(980, 450))
check("Parallel to partition", point(900, 100), point(900, 500))
check("Zero-length ray", point(800, 260), point(800, 260))
check("Above ceiling", point(900, 200, 305), point(1200, 200, 320))

-- B1 checks the swinging door itself. B2 checks the structure around the opening.
check("Open doorway", point(762.5, 450), point(762.5, 685))
check("Beside doorway", point(825, 450), point(825, 685), hallway)
check("Above doorway", point(762.5, 450, 240), point(762.5, 685, 240), hallway)
check("Second wall beyond doorway", point(645, 684), point(1250, 150), partition)
door.CutMode = 1
check("Full-height opening", point(762.5, 450, 240), point(762.5, 685, 240))
door.CutMode = 0

check("Window", point(912, 0), point(912, 200))
check("Below window sill", point(912, 0, 95), point(912, 200, 95), exterior)
check("Above window", point(912, 0, 285), point(912, 200, 285), exterior)
check("Beside window", point(780, 0), point(780, 200), exterior)

-- Distances measured from the far end put this segment at y = 362.5 to 462.5.
partition.HalfWalls = {{NodeFrom = 1441833, Start = 100, End = 200, Height = 120}}
check("Above half wall", point(900, 400), point(1175, 400))
check("Below half wall", point(900, 400, 80), point(1175, 400, 140), partition)
check("Beyond half wall", point(900, 200), point(1175, 200), partition)
partition.HalfWalls = {}
partition.HideWalls = {{NodeFrom = 1441833, Start = 100, End = 200, bIsHide = true}}
check("Hidden segment", point(900, 400), point(1175, 400))
check("Beside hidden segment", point(900, 200), point(1175, 200), partition)

-- A raised wall on the same storey must use the elevation of its own graph.
floor.Graphs[2] = {
    FloorHeight = 90, WallHeight = 300,
    Nodes = {
        {Key = 1441833, Edges = {1441818}, Directions = {64}},
        {Key = 1441818, Edges = {1441833}, Directions = {4}},
    },
}
floor.Graphs[1].Nodes[3].Edges = {196649}
floor.Graphs[1].Nodes[3].Directions = {16}
floor.Graphs[1].Nodes[4] = nil
check("Raised doorway", point(762.5, 450, 240), point(762.5, 685, 240))
check("Raised wall", point(825, 450, 350), point(825, 685, 350), hallway)
check("Unraised partition", point(900, 200, 350), point(1175, 200, 350))

-- The two rays see different sides of the partition. Keep the nearer Zoi
-- visible, without allowing the blocked Zoi to contribute to a walk-in.
local reads = 0
local site = {
    IsIn = function() return true end,
    GetEntityId = function() return {Value = 7} end,
    ToRelativeLocation = function(_, p) return p end,
    GetComponent = function()
        reads = reads + 1
        return {BuiltData = {GroundFloors = {floor}}}
    end,
}
local sites = {
    FindClosestSite = function() return site end,
    GetFloorLevel = function() return true, 0 end,
}
UE = {FVector = point}
inzoi = {getB2Manager = function() return sites end, EB2ComponentType = {SiteBuilt = 65}}
local eye = {x = 760, y = 200, z = 132}
local ids = {"1", "2"}
local targets = {["1"] = {x = 1244, y = 169, z = 159}, ["2"] = {x = 738, y = 315, z = 150}}
local reply = {
    revision = 5, targets = targets, arrival_reactions = true, baseline_absent = {},
    observations = {
        {id = "3", observer_eye = eye, rays = 3, baseline = true},
        {id = "4", observer_eye = eye, rays = 1, baseline = true},
        {id = "5", observer_eye = eye, rays = 3, baseline = true, baseline_only = true},
    },
}
local stats = Walls.resolve(reply, ids)
assert(reads == 1 and stats.blocked_rays == 3 and stats.wall == tostring(partition.WallKey))
assert(#reply.observations == 1 and reply.observations[1].revision == 5)
local row = reply.observations[1]
assert(row.visible_target == "2" and row.target_point == targets["2"])
assert(row.visible["2"] and not row.visible["1"])
assert(reply.baseline_visible["3"] == "2" and reply.baseline_visible["5"] == "2")
assert(#reply.baseline_absent == 1 and reply.baseline_absent[1] == "4")

local arrival = {targets = targets, observations = {
    {id = "3", observer_eye = eye, rays = 1}, {id = "4", view_unavailable = true},
}}
Walls.resolve(arrival, ids)
assert(reads == 2 and #arrival.observations == 1 and arrival.observations[1].view_unavailable)
site.GetComponent = function() error("native failure") end
local fallback = {targets = targets, observations = {{id = "3", observer_eye = eye, rays = 1}}}
assert(Walls.resolve(fallback, ids).wall_error == "plan_unavailable")
assert(fallback.observations[1].visible["1"] and not fallback.observations[1].visible["2"])
print("Witness walls passed for arrival, playback, openings, wall heights and unavailable site data.")
