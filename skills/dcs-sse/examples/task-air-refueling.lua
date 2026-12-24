-- Self-contained AI aerial-refueling fixture for mission scripting/SSE.
-- Task types: ComboTask, Tanker, Refueling.
-- Run an all-events handler first when using this fixture for event discovery.

local config = {
    countryId = country.id.USA,
    tankerGroupName = "Task Air Refueling Tanker",
    tankerUnitName = "Task Air Refueling Tanker-1",
    tankerType = "KC-135", -- canonical type ID; KC135MPRS for drogue, KC-135 for boom
    receiverGroupName = "Task Air Refueling Receiver",
    receiverUnitName = "Task Air Refueling Receiver-1",
    receiverType = "F-16C_50", -- "DebugMod",
    startPoint = { x = -300000, y = 600000 },
    altitude = 6000,
    speed = 190,
    receiverTrail = 1500, -- behind heading 0: negative mission X (north/south)
    skill = "Player", -- set to "Player" to spawn as player in SP
}

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then
        group:destroy()
    end
end

local function routePoint(point, task)
    return {
        x = point.x,
        y = point.y,
        alt = config.altitude,
        alt_type = "BARO",
        action = "Turning Point",
        speed = config.speed,
        type = "Turning Point",
        task = task or { id = "ComboTask", params = { tasks = {} } },
    }
end

local function tankerTasks()
    return {
        id = "ComboTask",
        params = {
            tasks = {
                {
                    id = "Tanker",
                    params = {},
                    enabled = true,
                    auto = true,
                    number = 1,
                },
            },
        },
    }
end

destroyExistingGroup(config.receiverGroupName)
destroyExistingGroup(config.tankerGroupName)

local tankerDescriptor = assert(Unit.getDescByName(config.tankerType), "Unknown tanker type")
assert(tankerDescriptor.fuelMassMax and tankerDescriptor.fuelMassMax > 0,
    "Tanker type must have a valid fuelMassMax (use KC135MPRS, not KC-135MPRS)")
local tankerGroup = coalition.addGroup(config.countryId, Group.Category.AIRPLANE, {
    name = config.tankerGroupName,
    task = "Refueling",
    radioSet = false,
    modulation = 0,
    communication = true,
    frequency = 251,
    units = {
        {
            name = config.tankerUnitName,
            type = config.tankerType,
            callsign = { [1] = 1, [2] = 1, [3] = 1, name = "Texaco11" },
            skill = "Excellent",
            x = config.startPoint.x,
            y = config.startPoint.y,
            alt = config.altitude,
            alt_type = "BARO",
            speed = config.speed,
            heading = 0,
            payload = {
                fuel = tankerDescriptor.fuelMassMax,
                flare = 60,
                chaff = 60,
                gun = 100,
                pylons = {},
            },
        },
    },
    route = {
        points = {
            routePoint(config.startPoint, tankerTasks()),
            routePoint({ x = config.startPoint.x + 120000, y = config.startPoint.y }, tankerTasks()),
        },
    },
})
assert(tankerGroup, "Unable to spawn tanker group")

local receiverGroup = coalition.addGroup(config.countryId, Group.Category.AIRPLANE, {
    name = config.receiverGroupName,
    task = "Refueling",
    radioSet = false,
    modulation = 0,
    communication = true,
    frequency = 251,
    units = {
        {
            name = config.receiverUnitName,
            type = config.receiverType,
            callsign = { [1] = 1, [2] = 1, [3] = 1, name = "Enfield11" },
            skill = config.skill,
            x = config.startPoint.x - config.receiverTrail,
            y = config.startPoint.y,
            alt = config.altitude,
            alt_type = "BARO",
            speed = config.speed,
            heading = 0,
            payload = {
                fuel = 1000,
                flare = 60,
                chaff = 60,
                gun = 100,
                pylons = {},
            },
        },
    },
    route = {
        points = {
            routePoint({ x = config.startPoint.x - config.receiverTrail, y = config.startPoint.y }),
            routePoint({ x = config.startPoint.x + 120000, y = config.startPoint.y }),
        },
    },
})
assert(receiverGroup, "Unable to spawn receiver group")

local function assignRefuelingTask()
    local group = assert(Group.getByName(config.receiverGroupName), "Receiver group disappeared")
    group:getController():setTask({ id = "Refueling", params = {} })
    env.info(string.format(
        "[task-air-refueling] assigned Refueling receiver=%s tanker=%s",
        config.receiverUnitName,
        config.tankerUnitName
    ))
end

timer.scheduleFunction(assignRefuelingTask, nil, timer.getTime() + 1)
