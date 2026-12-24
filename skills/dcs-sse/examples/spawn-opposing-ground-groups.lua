-- Load in SSE to spawn two opposing infantry groups at the zones VERSUS BLUE and VERSUS RED, each routed to the other zone.
local config = {
    blueZone = "VERSUS BLUE",
    redZone = "VERSUS RED",
    blueCountry = country.id.USA,
    redCountry = country.id.RUSSIA,
    blueType = "Soldier M4",
    redType = "Soldier AK",
    unitsPerGroup = 8,
    spacing = 5,
    speed = 4,
}

local function zonePoint(name)
    local zone = trigger.misc.getZone(name)
    assert(zone, "Trigger zone not found: " .. name)
    return zone.point
end

local function routePoint(point)
    return {
        x = point.x,
        y = point.z,
        action = "Off Road",
        speed = config.speed,
        type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local function spawnGroup(countryId, groupName, unitType, startPoint, destination)
    local units = {}
    for index = 1, config.unitsPerGroup do
        units[index] = {
            name = string.format("%s-%02d", groupName, index),
            type = unitType,
            x = startPoint.x,
            y = startPoint.z + (index - 1) * config.spacing,
            heading = 0,
            skill = "Excellent",
        }
    end

    local group = coalition.addGroup(countryId, Group.Category.GROUND, {
        name = groupName,
        task = "Ground Nothing",
        units = units,
        route = {
            points = {
                routePoint(startPoint),
                routePoint(destination),
            },
        },
    })
    assert(group, "Unable to spawn group: " .. groupName)

    local controller = group:getController()
    controller:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.OPEN_FIRE)
    controller:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
    return group
end

local bluePoint = zonePoint(config.blueZone)
local redPoint = zonePoint(config.redZone)
spawnGroup(config.blueCountry, "Versus Blue", config.blueType, bluePoint, redPoint)
spawnGroup(config.redCountry, "Versus Red", config.redType, redPoint, bluePoint)

env.info("Spawned opposing ground groups")
