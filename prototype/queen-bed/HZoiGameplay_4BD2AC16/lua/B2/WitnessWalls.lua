-- SPDX-License-Identifier: GPL-3.0-only
-- A camera cutaway can physically remove the wall from B1 collision. Consult
-- the live site in B2 for rays that made it past the door and furniture tests.
local M = {}

-- In the site grid each node packs two 16-bit cell indices. A wall key
-- contains the two node keys. Keep this integer in Lua (never send it as JSON).
local function point(node)
    return (node & 0xffff) * 25 + 12.5, (node >> 16) * 25 + 12.5
end

local function covers(part, wall, along)
    if part.NodeFrom == wall.last then along = wall.length - along end
    return along >= part.Start and along <= part.End
end

local function opening(wall, along, height)
    local data = wall.data
    for _, cut in ipairs(data.CutWalls) do
        -- A door opening leaves the physical door panels to B1.
        if covers(cut, wall, along) and (cut.CutMode == 1 or height <= cut.Size.Y) then return true end
    end
    for _, mask in ipairs(data.MaskWalls) do
        -- The mask starts at the window sill.
        if covers(mask, wall, along) and height >= mask.Location.Z
            and height <= mask.Location.Z + mask.Size.Z then return true end
    end
    for _, low in ipairs(data.HalfWalls) do
        if covers(low, wall, along) and height > low.Height then return true end
    end
    for _, hidden in ipairs(data.HideWalls) do
        if hidden.bIsHide and covers(hidden, wall, along) then return true end
    end
    return false
end

local function indexLayer(layer)
    local walls, graphs = {}, {}
    for _, graph in ipairs(layer.Graphs) do
        graphs[#graphs + 1] = graph
    end
    local byEdge = {}
    if #graphs > 1 then
        -- A split-level storey can contain graphs at different elevations.
        for _, graph in ipairs(graphs) do
            for _, node in ipairs(graph.Nodes) do
                for _, other in ipairs(node.Edges) do
                    byEdge[(other << 32) | node.Key] = graph
                end
            end
        end
    end
    for _, data in ipairs(layer.CustomWalls) do
        local key = data.WallKey
        local graph = #graphs == 1 and graphs[1] or byEdge[key]
        if graph then
            local first, last = key & 0xffffffff, key >> 32
            local x, y = point(first)
            local bx, by = point(last)
            local dx, dy = bx - x, by - y
            walls[#walls + 1] = {
                x = x, y = y, dx = dx, dy = dy, last = last, data = data,
                length = math.sqrt(dx * dx + dy * dy), base = graph.FloorHeight, height = graph.WallHeight,
            }
        end
    end
    return walls
end

-- Both endpoints are in site-local centimetres, including their actual
-- eye/head elevations. A ray can cross several openings before hitting a wall.
local function blocked(walls, start, target)
    local dx, dy = target.X - start.X, target.Y - start.Y
    for _, wall in ipairs(walls) do
        local det = dx * wall.dy - dy * wall.dx
        if math.abs(det) > 1e-6 then
            local x, y = wall.x - start.X, wall.y - start.Y
            local t = (x * wall.dy - y * wall.dx) / det
            local u = (x * dy - y * dx) / det
            if t > 0 and t < 1 and u >= 0 and u <= 1 then
                local height = start.Z + t * (target.Z - start.Z) - wall.base
                if height >= 0 and height <= wall.height and not opening(wall, u * wall.length, height) then
                    return true, wall.data.WallKey
                end
            end
        end
    end
    return false
end

function M.blocks(layer, start, target)
    return blocked(indexLayer(layer), start, target)
end

local function world(p)
    return UE.FVector(p.x, p.y, p.z)
end

local function prepare(point, plans)
    local sites = inzoi.getB2Manager("FB2SiteManager")
    local target = world(point)
    local site = sites and sites:FindClosestSite(target, false)
    if not site or not site:IsIn(target) then return end
    local found, level = sites:GetFloorLevel(site, target, 0)
    if not found then return end
    local id = site:GetEntityId().Value
    plans[id] = plans[id] or {}
    if not plans[id][level] then
        local built = site:GetComponent(inzoi.EB2ComponentType.SiteBuilt)
        if not built then return end
        local data = built.BuiltData
        local layers = level >= 0 and data.GroundFloors or data.Basements
        local index = level >= 0 and level + 1 or -level
        for i, layer in ipairs(layers) do
            if i == index then
                plans[id][level] = indexLayer(layer)
                break
            end
        end
    end
    local walls = plans[id][level]
    if not walls then return end
    local finish = site:ToRelativeLocation(target)
    return function(eye)
        return blocked(walls, site:ToRelativeLocation(world(eye)), finish)
    end
end

local function occluded(tests, plans, stats, row, id, target)
    -- A site without accessible structural data keeps its physical result.
    if tests[id] == nil then
        local ok, test = pcall(prepare, target, plans)
        tests[id] = ok and test or false
        if not ok then stats.wall_error = "plan_unavailable" end
    end
    if not tests[id] then return false end
    local ok, hit, key = pcall(tests[id], row.observer_eye)
    if not ok then
        stats.wall_error = "intersection_unavailable"
        return false
    end
    if hit then
        stats.blocked_rays = stats.blocked_rays + 1
        if not stats.wall then
            stats.wall = tostring(key)
            stats.witness, stats.target = row.id, id
            stats.observer_eye, stats.target_point = row.observer_eye, target
        end
    end
    return hit
end

-- Resolve only a correlated B1 reply. The plan cache lives for this sample
-- alone, so rebuilding or switching sites cannot leave a stale floor plan.
function M.resolve(reply, ids)
    if not reply.targets then return end
    local rows, plans, tests = {}, {}, {}
    local baseline = reply.arrival_reactions and {} or nil
    local stats = {blocked_rays = 0}
    for _, row in ipairs(reply.observations) do
        if row.view_unavailable then
            rows[#rows + 1] = row
        else
            local visible, first = {}, nil
            for i, id in ipairs(ids) do
                if row.rays & (1 << (i - 1)) ~= 0
                    and not occluded(tests, plans, stats, row, id, reply.targets[id]) then
                    visible[id] = true
                    first = first or id
                end
            end
            if first then
                if baseline and row.baseline then baseline[row.id] = first end
                if not row.baseline_only then
                    row.visible, row.revision = visible, reply.revision
                    row.visible_target, row.target_point = first, reply.targets[first]
                    rows[#rows + 1] = row
                end
            elseif row.baseline and reply.baseline_absent then
                table.insert(reply.baseline_absent, row.id)
            end
        end
    end
    reply.observations, reply.baseline_visible = rows, baseline
    return stats
end

return M
