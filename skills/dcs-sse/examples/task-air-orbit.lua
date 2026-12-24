-- Run in "Missions/Empty/Caucasus - Empty.miz". One airborne E-3A circles a fixed point.
-- Task types: ComboTask, Orbit.
-- This tests the Orbit task, not AWACS detection or radio reporting.

local name = "Task Air Orbit E-3A"
local old = Group.getByName(name)
if old and old:isExist() then old:destroy() end

local start = { x = -315000, y = 635600 }
local center = { x = -301000, y = 635600 }
local altitude = 7000
local speed = 170 -- meters per second

local function waypoint(point)
    return {
        x = point.x, y = point.y, alt = altitude, alt_type = "BARO", speed = speed,
        action = "Turning Point", type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local descriptor = assert(Unit.getDescByName("E-3A"), "E-3A unavailable")
local group = assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = name, task = "AWACS",
    units = {{
        name = name .. "-1", type = "E-3A", skill = "Excellent",
        x = start.x, y = start.y, alt = altitude, alt_type = "BARO",
        speed = speed, heading = 0,
        payload = { fuel = descriptor.fuelMassMax, flare = 0, chaff = 0, gun = 0, pylons = {} },
    }},
    route = { points = { waypoint(start), waypoint(center) } },
}), "Unable to spawn E-3A")

local function assignOrbit()
    group:getController():setTask({
        id = "Orbit",
        params = {
            pattern = AI.Task.OrbitPattern.CIRCLE,
            point = { x = center.x, y = center.y },
            speed = speed, altitude = altitude,
        },
    })
    env.info(string.format("[task-air-orbit] %s orbiting x=%.0f y=%.0f", name, center.x, center.y))
end

timer.scheduleFunction(assignOrbit, nil, timer.getTime() + 5)
