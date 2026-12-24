-- Load in SSE to accumulate simulated water while the named unit hovers slowly
-- over water. The script reports the running amount with in-game text.

local unitName = "Player" -- Mission Editor UNIT NAME
local updateInterval = 1
local maximumAgl = 10
local maximumSpeed = 10
local litresPerSecond = 1000
local waterLitres = 0

local surfaceNames = {
    [land.SurfaceType.LAND] = "land",
    [land.SurfaceType.SHALLOW_WATER] = "shallow water",
    [land.SurfaceType.WATER] = "water",
    [land.SurfaceType.ROAD] = "road",
    [land.SurfaceType.RUNWAY] = "runway",
}

local function update(_, time)
    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then
        trigger.action.outText(unitName .. " does not exist", updateInterval, true)
        return time + updateInterval
    end

    local point = unit:getPoint()
    local velocity = unit:getVelocity()
    local agl = point.y - land.getHeight({ x = point.x, y = point.z })
    local speed = math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y + velocity.z * velocity.z)
    local surface = land.getSurfaceType({ x = point.x, y = point.z })
    local hovering = unit:inAir() and agl <= maximumAgl and speed <= maximumSpeed
    local overWater = surface == land.SurfaceType.SHALLOW_WATER or surface == land.SurfaceType.WATER

    if hovering and overWater then
        waterLitres = waterLitres + litresPerSecond * updateInterval
    end

    trigger.action.outText(string.format(
        "%s\nSurface: %s\nAGL: %.1f m\nSpeed: %.1f m/s\nHovering: %s\nWater: %.0f l",
        unitName,
        surfaceNames[surface] or tostring(surface),
        agl,
        speed,
        tostring(hovering),
        waterLitres
    ), updateInterval, true)
    return time + updateInterval
end

timer.scheduleFunction(update, nil, timer.getTime() + updateInterval)
