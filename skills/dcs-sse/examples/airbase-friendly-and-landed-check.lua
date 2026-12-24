-- Load in SSE to report whether the named unit is landed and how far it is from the nearest friendly airbase.
local unitName = "Aerial-1-1" -- Mission Editor UNIT NAME
local maximumDistanceMeters = 3000
local messageDuration = 10

local function distance3d(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    local dz = a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local unit = Unit.getByName(unitName)
local message
if not unit or not unit:isExist() then
    message = unitName .. " does not exist"
elseif unit:inAir() then
    message = unitName .. " is not landed"
else
    local unitPoint = unit:getPoint()
    -- Supplying the unit coalition restricts the result to a friendly airbase.
    local airbase = Airbase.getNearest(unitPoint, unit:getCoalition())
    if not airbase then
        message = unitName .. " has no friendly airbase"
    else
        local distance = distance3d(airbase:getPoint(), unitPoint)
        if distance <= maximumDistanceMeters then
            message = string.format("%s is landed %.0f m from %s", unitName, distance, airbase:getName())
        else
            message = string.format("%s is landed, but %.0f m from %s", unitName, distance, airbase:getName())
        end
    end
end

trigger.action.outText(message, messageDuration)
