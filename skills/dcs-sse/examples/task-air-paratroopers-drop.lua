-- Self-contained ParatroopersDrop fixture for mission scripting/SSE on Caucasus.
-- Task types: ComboTask, ParatroopersDrop.
-- The infantry is created late-activated and treated as already onboard; no load task is used.

local config = {
    countryId = country.id.USA,
    aircraftGroupName = "Task Air Paratroopers Aircraft",
    aircraftUnitName = "Task Air Paratroopers Aircraft-1",
    aircraftType = "C-17A",
    aircraftCategory = Group.Category.AIRPLANE,
    infantryGroupName = "Task Air Paratroopers Infantry Group-",
    infantryUnitName = "Task Air Paratroopers Infantry-",
    infantryType = "Soldier M4",
    troopCount = 100,
    -- Flat terrain west of Kobuleti and clear of its capture area.
    landingPoint = { x = -324000, y = 635600 },
    startPoint = { x = -324000, y = 633850 },
    releasePoint = { x = -324000, y = 634600 },
    exitPoint = { x = -324000, y = 645600 },
    dropHeight = 400,
    routeHeight = 400,
    speed = 120,
}

for key, value in pairs(paratrooperDropConfig or {}) do
    config[key] = value
end
paratrooperDropConfig = nil

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then
        group:destroy()
    end
end

local function routePoint(point, altitude, task)
    return {
        x = point.x,
        y = point.y,
        alt = altitude,
        alt_type = "BARO",
        action = "Turning Point",
        speed = config.speed,
        type = "Turning Point",
        task = task or { id = "ComboTask", params = { tasks = {} } },
    }
end

destroyExistingGroup(config.aircraftGroupName)

local infantryGroupIds = {}
local troopsPerGroup = math.ceil(config.troopCount / 2)
local unitIndex = 0
for groupIndex = 1, 2 do
    local groupName = config.infantryGroupName .. groupIndex
    local infantryUnits = {}
    destroyExistingGroup(groupName)

    for index = 1, troopsPerGroup do
        if unitIndex >= config.troopCount then break end
        unitIndex = unitIndex + 1
        local column = (unitIndex - 1) % 6
        local row = math.floor((unitIndex - 1) / 6)
        infantryUnits[index] = {
            name = config.infantryUnitName .. unitIndex,
            type = config.infantryType,
            x = config.landingPoint.x + column * 2,
            y = config.landingPoint.y + row * 2,
            heading = 0,
            skill = "Excellent",
            transportable = { randomTransportable = false },
        }
    end

    local infantryGroup = coalition.addGroup(config.countryId, Group.Category.GROUND, {
        name = groupName,
        task = "Ground Nothing",
        visible = false,
        lateActivation = true,
        units = infantryUnits,
        route = {
            points = {
                routePoint(config.landingPoint, 0),
                routePoint({ x = config.landingPoint.x + 500, y = config.landingPoint.y }, 0),
            },
        },
    })
    assert(infantryGroup, "Unable to create late-activated infantry group")
    infantryGroupIds[#infantryGroupIds + 1] = infantryGroup:getID()
end

local terrainHeight = land.getHeight({ x = config.releasePoint.x, y = config.releasePoint.y })
local dropTask = {
    id = "ComboTask",
    params = {
        tasks = {
            {
                id = "ParatroopersDrop",
                enabled = true,
                auto = false,
                number = 1,
                params = {
                    x = config.releasePoint.x,
                    y = config.releasePoint.y,
                    altitude = terrainHeight + config.dropHeight,
                    altitudeEnabled = true,
                    altitudeEdited = true,
                    carpetLength = 500,
                    groupsOnBoard = infantryGroupIds,
                    groupAttack = false,
                    attackQtyLimit = false,
                    attackQty = 1,
                    attackType = "Carpet",
                    scriptFileName = "",
                },
            },
        },
    },
}

local aircraftDescriptor = assert(Unit.getDescByName(config.aircraftType), "Unknown aircraft type")
local aircraftGroup = coalition.addGroup(config.countryId, config.aircraftCategory, {
    name = config.aircraftGroupName,
    task = "Transport",
    uncontrolled = false,
    units = {
        {
            name = config.aircraftUnitName,
            type = config.aircraftType,
            skill = "Excellent",
            x = config.startPoint.x,
            y = config.startPoint.y,
            alt = land.getHeight(config.startPoint) + config.routeHeight,
            alt_type = "BARO",
            speed = config.speed,
            heading = math.pi / 2,
            payload = {
                fuel = aircraftDescriptor.fuelMassMax,
                flare = 60,
                chaff = 60,
                gun = 100,
                pylons = {},
            },
        },
    },
    route = {
        points = {
            routePoint(config.startPoint, terrainHeight + config.routeHeight, dropTask),
            routePoint(config.exitPoint, land.getHeight(config.exitPoint) + config.routeHeight),
        },
    },
})
assert(aircraftGroup, "Unable to spawn paratrooper aircraft")

env.info(string.format(
    "[task-air-paratroopers-drop] spawned aircraft=%s infantryGroups=%d troops=%d release=(%.0f, %.0f)",
    config.aircraftUnitName,
    #infantryGroupIds,
    config.troopCount,
    config.releasePoint.x,
    config.releasePoint.y
))
trigger.action.outText("Paratrooper fixture spawned; select F2 aircraft view", 10)
