-- Run in "Missions/Empty/Caucasus - Empty.miz". Attach a TZ-22 fuel trailer, tow it, then detach it.
-- Task types: ComboTask, Mission, AttachTrailer, DetachTrailer.
-- TZ-22_KrAZ.canTow and TZ-22_TANK.canBeTowedBy both include Saddle22.

local tractorName = "Task Trailer Tractor"
local trailerName = "Task Trailer Tank"
local start = { x = -317000, y = 640000 }
local destination = { x = -316850, y = 640000 }

local function remove(name)
    local old = Group.getByName(name)
    if old and old:isExist() then old:destroy() end
end

local function waypoint(point, speed, eta, tasks)
    return {
        x = point.x, y = point.y, speed = speed,
        action = "Off Road", type = "Turning Point",
        alt = land.getHeight(point), alt_type = "BARO",
        ETA = eta, ETA_locked = eta == 0, speed_locked = true,
        formation_template = "",
        task = { id = "ComboTask", params = { tasks = tasks or {} } },
    }
end

remove(tractorName)
remove(trailerName)
local trailerGroup = assert(coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
    name = trailerName, task = "Ground Nothing",
    units = {{
        name = trailerName .. "-1", type = "TZ-22_TANK", skill = "Excellent",
        x = start.x - 28, y = start.y, heading = 0,
    }},
    route = { points = { waypoint({ x = start.x - 28, y = start.y }, 0, 0) } },
}), "Unable to spawn trailer")

local tractorGroup = assert(coalition.addGroup(country.id.RUSSIA, Group.Category.GROUND, {
    name = tractorName, task = "Ground Nothing",
    units = {{
        name = tractorName .. "-1", type = "TZ-22_KrAZ", skill = "Excellent",
        x = start.x + 15, y = start.y + 22, heading = math.pi / 2,
    }},
    route = { points = { waypoint({ x = start.x + 15, y = start.y + 22 }, 0, 0) } },
}), "Unable to spawn tractor")

local tractor = assert(tractorGroup:getUnit(1))
local trailer = assert(trailerGroup:getUnit(1))
local tractorId = tractor:getID()
local pickup = { x = start.x - 17, y = start.y }
local exit = { x = destination.x + 50, y = destination.y }
local driveSpeed = 5.5555555555556
local function travelTime(a, b)
    return math.sqrt((a.x - b.x)^2 + (a.y - b.y)^2) / driveSpeed
end
local spawn = { x = start.x + 15, y = start.y + 22 }
local pickupEta = travelTime(spawn, pickup)
local dropEta = pickupEta + travelTime(pickup, destination)
local route = { points = {
    waypoint(spawn, 0, 0),
    waypoint(pickup, driveSpeed, pickupEta, {{
        id = "AttachTrailer", enabled = true, auto = false, number = 1,
        params = { unitIdTractor = tractorId, unitIdTrailer = trailer:getID(), onStartMission = false },
    }}),
    waypoint(destination, driveSpeed, dropEta, {{
        id = "DetachTrailer", enabled = true, auto = false, number = 1,
        params = { unitIdTractor = tractorId, x = destination.x, y = destination.y },
    }}),
    waypoint(exit, driveSpeed, dropEta + travelTime(destination, exit)),
} }
local function assignRoute()
    tractorGroup:getController():setTask({ id = "Mission", params = { route = route } })
    env.info("[task-trailer] WP0 start -> WP1 attach -> WP2 detach -> WP3 drive away")
end

-- Let the dynamically spawned group initialize before replacing its task.
timer.scheduleFunction(assignRoute, nil, timer.getTime() + 2)
