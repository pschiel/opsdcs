-- Run in "Missions/Empty/Caucasus - Empty.miz". Spawns one airborne F-16 for four maneuvers.
-- Task types: ComboTask, Aerobatics.
-- The nested { value = ... } fields and StartImmediatly spelling match the Mission Editor.

local name = "Task Aerobatics"
local old = Group.getByName(name)
if old and old:isExist() then old:destroy() end

local start = { x = -317000, y = 635600 }
local altitude = 4500
local speed = 200 -- m/s; maneuver InitSpeed below is km/h in the Mission Editor.
local function waypoint(x, y)
    return {
        x = x, y = y, alt = altitude, alt_type = "BARO",
        speed = speed, action = "Turning Point", type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local descriptor = assert(Unit.getDescByName("F-16C_50"), "F-16C_50 unavailable")
local group = assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = name,
    task = "Nothing",
    units = {{
        name = name .. "-1", type = "F-16C_50", skill = "Excellent",
        x = start.x, y = start.y, alt = altitude, alt_type = "BARO",
        speed = speed, heading = 0,
        payload = { fuel = descriptor.fuelMassMax, flare = 60, chaff = 60, gun = 100, pylons = {} },
    }},
    route = { points = { waypoint(start.x, start.y), waypoint(start.x + 40000, start.y) } },
}), "Unable to spawn aerobatics aircraft")

local function maneuver(id, fields, startImmediately)
    local params = {
        RepeatQty = { value = 1 },
        InitAltitude = { value = altitude },
        InitSpeed = { value = speed * 3.6 },
        UseSmoke = { value = 1 },
        StartImmediatly = { value = startImmediately and 1 or 0 },
    }
    for key, value in pairs(fields) do params[key] = { value = value } end
    return { name = id, params = params }
end

local task = {
    id = "Aerobatics",
    params = {
        maneuversSequency = {
            maneuver("AILERON_ROLL", { SIDE = 0, RollRate = 90, SECTOR = 360, FIXSECTOR = 0 }, true),
            maneuver("BARREL_ROLL", { SIDE = 0, RollRate = 90, SECTOR = 360 }),
            maneuver("LOOP", {}),
            maneuver("WINGOVER_FLIGHT", { FlightTime = 10 }),
        },
    },
}

local function assign()
    local aircraft = assert(Unit.getByName(name .. "-1"), "Aerobatics aircraft missing")
    assert(aircraft:isExist(), "Aerobatics aircraft no longer exists")
    group:getController():setTask(task)
    env.info("[task-aerobatics] assigned four smoke-enabled maneuvers to " .. name)
end

timer.scheduleFunction(assign, nil, timer.getTime() + 2)
