-- Run in "Missions/Empty/Caucasus - Empty.miz". Drive three Hummers around the Adlia road loop.
-- Task types: ComboTask, WrappedAction, Mission, GoToWaypoint; waypoint command: Script.
-- Assign the Mission Editor road route; WP5 loops to WP1. Each waypoint displays "WP X".

local name = "Task Adlia Convoy"
local old = Group.getByName(name)
if old and old:isExist() then old:destroy() end

-- Copied from the live Mission Editor; WP5 lies on the WP0-to-WP1 road leg.
local points = {
    { x = -354190.59626912, y = 618095.02828665 },
    { x = -354598.72668253, y = 618050.08552320 },
    { x = -354684.41848235, y = 617966.60880221 },
    { x = -354780.10932566, y = 617803.51617529 },
    { x = -354396.47325901, y = 617807.15238458 },
    { x = -354456.22024116, y = 618037.70222503 },
}
local speed = 5.5555555555556 -- 20 km/h, as set in the Mission Editor
local heading = 3.5291432919977 -- heading of the editor's WP0 unit
local units = {}
for index = 1, 3 do
    units[index] = {
        name = name .. "-" .. index, type = "Hummer", skill = "Excellent",
        x = points[1].x + (index - 1) * 18, y = points[1].y + (index - 1) * 7, heading = heading,
    }
end

local function waypointMessage(index)
    return {
        id = "WrappedAction", enabled = true, auto = false, number = 1,
        params = { action = { id = "Script", params = {
            command = string.format("trigger.action.outText('WP %d', 6); env.info('[task-ground-route] WP %d')", index, index),
        } } },
    }
end

local function waypoint(point, travelSpeed, index)
    return {
        x = point.x, y = point.y, speed = travelSpeed,
        action = "On Road", type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = index and { waypointMessage(index) } or {} } },
    }
end

local function repeatRoute()
    return {
        id = "GoToWaypoint", enabled = true, auto = false, number = 1,
        params = { fromWaypointIndex = 6, nWaypointIndx = 2 },
    }
end

local group = assert(coalition.addGroup(country.id.USA, Group.Category.GROUND, {
    name = name, task = "Ground Nothing", units = units,
    route = { points = { waypoint(points[1], 0) } },
}), "Unable to spawn convoy")

local function startConvoy()
    local route = { points = {
        waypoint(points[1], speed, 0),
        waypoint(points[2], speed, 1),
        waypoint(points[3], speed, 2),
        waypoint(points[4], speed, 3),
        waypoint(points[5], speed, 4),
        waypoint(points[6], speed, 5),
    } }
    route.points[6].task.params.tasks[2] = repeatRoute()
    route.points[6].task.params.tasks[2].number = 2
    group:getController():setTask({ id = "Mission", params = { route = route } })
    env.info("[task-ground-route] " .. name .. " assigned editor road loop; WP5 loops to WP1")
end

timer.scheduleFunction(startConvoy, nil, timer.getTime() + 3)
