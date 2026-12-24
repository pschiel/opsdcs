-- Self-contained AI cold-start, circuit, landing, and shutdown fixture for SSE.
-- Task types: ComboTask (takeoff/landing are route waypoint types).
-- Run an all-events handler first when using this fixture for event discovery.

local config = {
    airbaseName = "Kobuleti",
    countryId = country.id.USA,
    coalitionId = coalition.side.BLUE,
    groupName = "Task Airfield Sortie",
    unitName = "Task Airfield Sortie-1",
    unitType = "vwv_mig21mf", --"DebugMod", --"F-16C_50",
    altitude = 1500,
    speed = 180,
}

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then
        group:destroy()
    end
end

local function turningPoint(x, y)
    return {
        x = x,
        y = y,
        alt = config.altitude,
        alt_type = "BARO",
        action = "Turning Point",
        speed = config.speed,
        type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

destroyExistingGroup(config.groupName)

local airbase = assert(Airbase.getByName(config.airbaseName), "Airbase not found: " .. config.airbaseName)
airbase:autoCapture(false)
airbase:setCoalition(config.coalitionId)

local parking
for _, candidate in ipairs(airbase:getParking(true)) do
    if candidate.fDistToRW > 0 then
        parking = candidate
        break
    end
end
assert(parking, "No available parking at " .. config.airbaseName)

local airbasePoint = airbase:getPoint()
local parkingPoint = parking.vTerminalPos
local descriptor = assert(Unit.getDescByName(config.unitType), "Unknown unit type: " .. config.unitType)
local group = coalition.addGroup(config.countryId, Group.Category.AIRPLANE, {
    name = config.groupName,
    task = "Nothing",
    units = {
        {
            name = config.unitName,
            type = config.unitType,
            skill = "Excellent",
            x = parkingPoint.x,
            y = parkingPoint.z,
            alt = parkingPoint.y,
            alt_type = "BARO",
            speed = 0,
            heading = 0,
            parking = parking.Term_Index,
            payload = {
                fuel = descriptor.fuelMassMax,
                flare = 60,
                chaff = 60,
                gun = 100,
                pylons = {},
            },
        },
    },
    route = {
        points = {
            {
                x = parkingPoint.x,
                y = parkingPoint.z,
                alt = parkingPoint.y,
                alt_type = "BARO",
                action = "From Parking Area",
                speed = 0,
                type = AI.Task.WaypointType.TAKEOFF_PARKING,
                airdromeId = airbase:getID(),
                task = { id = "ComboTask", params = { tasks = {} } },
            },
            turningPoint(airbasePoint.x, airbasePoint.z + 12000),
            turningPoint(airbasePoint.x + 12000, airbasePoint.z + 12000),
            turningPoint(airbasePoint.x + 12000, airbasePoint.z),
            {
                x = airbasePoint.x,
                y = airbasePoint.z,
                alt = airbasePoint.y,
                alt_type = "BARO",
                action = "Landing",
                speed = config.speed,
                type = AI.Task.WaypointType.LAND,
                airdromeId = airbase:getID(),
                task = { id = "ComboTask", params = { tasks = {} } },
            },
        },
    },
})
assert(group, "Unable to spawn sortie aircraft")

env.info(string.format(
    "[task-airfield-sortie] spawned aircraft=%s airbase=%s parking=%s",
    config.unitName,
    config.airbaseName,
    tostring(parking.Term_Index)
))
