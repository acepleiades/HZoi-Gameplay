local VenuePath = require("VenuePath")
local FurnitureKind = require("VenueFurnitureKind")
local M = {}

-- Only the interaction slot identifies a booth entrance. Water and other FX
-- slots can be inside the booth and their names vary across furniture packs.
local function entrance(slots, state)
    if state.Blocked then return false end
    local param = inzoi.FB2TargetSlotParam()
    param.ComponentName, param.SlotName = state.ComponentName, state.SlotName
    local match = slots:FindSlotStateInfoBySlotParam(inzoi.EB1SlotType.Interaction, param)
    return match and tostring(match.ComponentName) == tostring(state.ComponentName)
        and tostring(match.SlotName) == tostring(state.SlotName)
end

local function distanceSquared(a, b)
    return (a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2
end

function M.points(furniture, floor, initiator, partner, kind)
    local center = furniture:GetLocation()
    local yaw = math.rad(furniture:GetRotation().Yaw)
    local shower = kind == "shower.booth"
    local minSeparationSq = FurnitureKind.minimumSeparation(kind) ^ 2
    local sites = inzoi.getB2Manager("FB2SiteManager")
    local site = sites and sites:FindClosestSite(center, false)
    if site and not site:IsIn(center) then site = nil end
    local indoor = site and site:IsSameRoom(center, center) == true
    local origins = {initiator:GetLocation(), partner:GetLocation()}
    local routes = {}
    local grid = inzoi.getB2Subsystem and inzoi.getB2Subsystem("FB2PathFindSystem") or floor
    for i, person in ipairs({initiator, partner}) do
        if site and site:IsIn(origins[i]) then
            routes[i] = VenuePath.query(site, sites, grid, person)
        end
    end

    local candidates = {}
    local function reachable(candidate, person)
        if candidate.paths[person] == nil then
            -- The site query covers internal routes. A Zoi outside the site
            -- is still routed by the native walk when queued.
            candidate.paths[person] = not routes[person] or routes[person](candidate.point)
        end
        return candidate.paths[person]
    end

    local function consider(x, y)
        local spot = UE.FVector(x, y, center.Z)
        if floor:IsOnWalkableGrid(spot) ~= true
            or (indoor and site:IsSameRoom(center, spot) ~= true) then return end
        local nextPoint = {point = spot, paths = {}}
        for _, candidate in ipairs(candidates) do
            local point = candidate.point
            if distanceSquared(point, spot) >= minSeparationSq then
                local swap = distanceSquared(origins[1], point) + distanceSquared(origins[2], spot)
                    > distanceSquared(origins[1], spot) + distanceSquared(origins[2], point)
                local first, second = candidate, nextPoint
                if swap then first, second = second, first end
                if reachable(first, 1) and reachable(second, 2) then return {first.point, second.point} end
                if reachable(second, 1) and reachable(first, 2) then return {second.point, first.point} end
            end
        end
        candidates[#candidates + 1] = nextPoint
    end

    local function radial(radii, directions)
        for _, radius in ipairs(radii) do
            for direction = 1, directions do
                local angle = yaw + direction * 2 * math.pi / directions
                local pair = consider(center.X + radius * math.cos(angle), center.Y + radius * math.sin(angle))
                if pair then return pair end
            end
        end
    end

    -- Preserve bed approaches. Prefer a booth's entrance in a small bathroom.
    if not shower then
        local pair = radial({150, 200, 250}, 8)
        if pair then return pair end
    end

    local slots = furniture:GetComponent(inzoi.EB2ComponentType.Slot)
    local offsets = shower and {55, -55, 0, 110, -110} or {0, 80, -80, 155, -155}
    for _, state in ipairs(slots and slots.SlotStateInfos or {}) do
        if not shower or entrance(slots, state) then
            local found, slot = slots:GetSlotLocationBySlotStateInfo(state, UE.FVector(0, 0, 0))
            if found and slot then
                local dx, dy = slot.X - center.X, slot.Y - center.Y
                local radius = math.sqrt(dx ^ 2 + dy ^ 2)
                if radius >= 45 and radius <= 190 then
                    for _, offset in ipairs(offsets) do
                        local pair = consider(slot.X - offset * dy / radius, slot.Y + offset * dx / radius)
                        if pair then return pair end
                    end
                end
            end
        end
    end

    -- A blocked entrance or a custom object may have no usable slot. Every
    -- alternative still has to be walkable, reachable and in the same room.
    return radial({85, 115}, 16) or (shower and radial({150, 200, 250}, 8) or nil)
end

return M
