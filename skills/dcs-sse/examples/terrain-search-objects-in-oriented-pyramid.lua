-- Search the volume in front of the SP player using an oriented pyramid.

local length = 10000
local horizontalFov = 30
local verticalFov = 20

local player = world.getPlayer()
if not player or not player:isExist() then
    trigger.action.outText("Player aircraft not found", 5)
    return
end

local result = { total = 0, byCategory = {}, names = {} }
-- The full position matrix orients the pyramid along the player's forward axis.
local volume = {
    id = world.VolumeType.PYRAMID,
    params = {
        pos = player:getPosition(),
        length = length,
        halfAngleHor = math.rad(horizontalFov / 2),
        halfAngleVer = math.rad(verticalFov / 2),
    },
}

local function collect(object, data)
    local category = object:getCategory()
    data.total = data.total + 1
    data.byCategory[category] = (data.byCategory[category] or 0) + 1
    if #data.names < 10 then
        data.names[#data.names + 1] = object:getName() or object:getTypeName()
    end
    return true -- false stops the entire search, rather than skipping one object
end

-- The fourth argument is passed to every callback, avoiding globals or a closure per search.
for _, category in ipairs({ Object.Category.UNIT, Object.Category.STATIC, Object.Category.SCENERY }) do
    world.searchObjects(category, volume, collect, result)
end

local lines = {
    string.format("Objects in %.0f km / %.0f x %.0f deg: %d", length / 1000, horizontalFov, verticalFov, result.total),
    string.format("Units: %d  Statics: %d  Scenery: %d",
        result.byCategory[Object.Category.UNIT] or 0,
        result.byCategory[Object.Category.STATIC] or 0,
        result.byCategory[Object.Category.SCENERY] or 0),
}
if #result.names > 0 then
    lines[#lines + 1] = table.concat(result.names, ", ")
end
trigger.action.outText(table.concat(lines, "\n"), 15)
