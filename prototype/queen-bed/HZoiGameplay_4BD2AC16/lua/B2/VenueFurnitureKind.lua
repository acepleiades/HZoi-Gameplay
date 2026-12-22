local M = {}
local groups = {
    ["bed.queen"] = "beds", ["bed.single"] = "beds",
    ["sofa.pair"] = "sofas", ["shower.booth"] = "showers", ground = "standing",
}

function M.group(kind)
    return groups[kind]
end

function M.isBed(kind)
    return groups[kind] == "beds"
end

function M.wholeObject(kind)
    return M.isBed(kind) or kind == "shower.booth"
end

function M.supported(kind)
    return kind ~= "ground" and groups[kind] ~= nil
end

-- Allow side-by-side approaches in front of narrow booths and sofa seats.
function M.minimumSeparation(kind)
    return (kind == "sofa.pair" or kind == "shower.booth") and 100 or 150
end

return M
