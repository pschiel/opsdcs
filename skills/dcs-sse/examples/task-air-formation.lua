-- Run in "Missions/Empty/Caucasus - Empty.miz". Four AI F-16s fly Finger Four (Close).
-- Task types: ComboTask (formation itself is an AI option).
-- The formation option is encoded as formation index * 65536 + variant index.

local name = "Task Formation Flight"
local old = Group.getByName(name)
if old and old:isExist() then old:destroy() end

local start = { x = -310000, y = 635600 }
local altitude = 3000
local speed = 180
local descriptor = assert(Unit.getDescByName("F-16C_50"), "F-16C_50 unavailable")

local function waypoint(x, y)
    return {
        x = x, y = y, alt = altitude, alt_type = "BARO", speed = speed,
        action = "Turning Point", type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local units = {}
local offsets = {
    { x = 0, z = 0, altitude = 0 },
    { x = -65, z = -45, altitude = -5 },
    { x = -130, z = 45, altitude = -10 },
    { x = -195, z = 0, altitude = -15 },
}
for index, offset in ipairs(offsets) do
    units[index] = {
        name = name .. "-" .. index, type = "F-16C_50", skill = "Excellent",
        x = start.x + offset.x, y = start.y + offset.z,
        alt = altitude + offset.altitude, alt_type = "BARO", speed = speed, heading = 0,
        payload = { fuel = descriptor.fuelMassMax, flare = 60, chaff = 60, gun = 100, pylons = {} },
    }
end

local group = assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = name, task = "Nothing", units = units,
    route = { points = {
        waypoint(start.x, start.y), waypoint(start.x + 50000, start.y),
    } },
}), "Unable to spawn formation flight")

local function setCloseFormation()
    group:getController():setOption(AI.Option.Air.id.FORMATION, 6 * 65536 + 1)
    env.info(string.format("[task-air-formation] %d F-16s: Finger Four (Close)", group:getSize()))
end

timer.scheduleFunction(setCloseFormation, nil, timer.getTime() + 2)
