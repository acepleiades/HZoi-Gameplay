local FurnitureKind = require("VenueFurnitureKind")
local M = {}
local alternatives = {
    {group = "sofas", weight = 9},
    {group = "showers", weight = 9},
    {group = "standing", weight = 2},
}

-- Draw once per search, without replacement. Extra booths, seat pairs or
-- standing anchors never buy extra chances. Failed probes use the same order.
local function groupOrder(present, previous)
    local pool, total, order = {}, 0, {beds = 0}
    for _, entry in ipairs(alternatives) do
        if present[entry.group] and entry.group ~= previous then
            pool[#pool + 1] = entry
            total = total + entry.weight
        end
    end
    local priority = 1
    while #pool > 0 do
        local draw = #pool == 1 and 1 or math.random(total)
        for i, entry in ipairs(pool) do
            draw = draw - entry.weight
            if draw <= 0 then
                order[entry.group] = priority
                priority = priority + 1
                total = total - entry.weight
                table.remove(pool, i)
                break
            end
        end
    end
    if previous then order[previous] = priority end
    return order
end

-- Exhaust vacant rooms before occupied ones. In either pass the last
-- successful type is a fallback, including both bed sizes together.
function M.candidates(furniture, anchors, inspect, standingPreferences, previous)
    local ranked, roomDistances, present = {}, {}, {}
    local function consider(option)
        local occupied, distance, points = inspect(option)
        if type(occupied) == "boolean" and type(distance) == "number" and distance >= 0 and distance < math.huge
            and type(points) == "table" and #points == 2 then
            option.occupied, option.distance, option.arrival_points = occupied, distance, points
            option.group = FurnitureKind.group(option.kind)
            present[option.group] = true
            if option.group == "beds" then
                option.priority = option.assigned and 1 or option.kind == "bed.queen" and 2 or 3
            end
            local preference = standingPreferences and standingPreferences[option.point]
            if preference then
                option.standing_preference = preference
                local room = preference.room
                roomDistances[room] = math.min(roomDistances[room] or distance, distance)
            end
            ranked[#ranked + 1] = option
        end
    end
    for _, option in ipairs(furniture) do
        if FurnitureKind.supported(option.kind) and option.point and option.available == true
            and (option.kind ~= "sofa.pair" or option.furniture_pair_id) then
            consider(option)
        end
    end
    for _, point in ipairs(anchors or {}) do consider({kind = "ground", point = point}) end

    local order = groupOrder(present, previous)
    table.sort(ranked, function(first, second)
        if first.occupied ~= second.occupied then return not first.occupied end
        if first.group ~= second.group then return order[first.group] < order[second.group] end
        if first.priority ~= second.priority then return first.priority < second.priority end
        local a, b = first.standing_preference, second.standing_preference
        local firstRoom = a and roomDistances[a.room] or first.distance
        local secondRoom = b and roomDistances[b.room] or second.distance
        if firstRoom ~= secondRoom then return firstRoom < secondRoom end
        local firstOrder, secondOrder = a and a.order or 0, b and b.order or 0
        if firstOrder ~= secondOrder then return firstOrder < secondOrder end
        if first.distance ~= second.distance then return first.distance < second.distance end
        if first.furniture_id ~= second.furniture_id then
            return (first.furniture_id or "") < (second.furniture_id or "")
        end
        return (first.furniture_pair_id or "") < (second.furniture_pair_id or "")
    end)
    return ranked
end

return M
