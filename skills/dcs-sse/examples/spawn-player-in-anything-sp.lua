-- In single player, coalition.addGroup can immediately seat the player when a
-- mission-style aircraft unit table uses skill = "Player".

local spawnZoneName = "player-spawn"
local countryId = country.id.USA
local groupCategory = Group.Category.AIRPLANE
local unitType = "TF-51D"
local altitudeAgl = 1000
local speed = 100
local descriptor = assert(Unit.getDescByName(unitType), "Unknown unit type: " .. unitType)

local zone = assert(trigger.misc.getZone(spawnZoneName), "Missing zone: " .. spawnZoneName)
local x = zone.point.x
local z = zone.point.z
local altitude = land.getHeight({ x = x, y = z }) + altitudeAgl

local groupData = {
    name = "Dynamic Player Aircraft",
    task = "Nothing",
    route = {
        points = {
            {
                x = x,
                y = z,
                alt = altitude,
                alt_type = "BARO",
                speed = speed,
                action = "Turning Point",
                type = AI.Task.WaypointType.TURNING_POINT,
                task = { id = "ComboTask", params = { tasks = {} } },
            },
        },
    },
    units = {
        {
            name = "Dynamic Player Aircraft",
            type = unitType,
            skill = "Player",
            x = x,
            y = z,
            alt = altitude,
            alt_type = "BARO",
            speed = speed,
            heading = 0,
            payload = {
                fuel = descriptor.fuelMassMax,
                flare = 0,
                chaff = 0,
                gun = 100,
                pylons = {},
            },
        },
    },
}

return coalition.addGroup(countryId, groupCategory, groupData)
