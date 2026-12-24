-- "Missions/Empty/Caucasus - Empty.miz": a ground JTAC directs CAS against a moving truck.
-- Task types: ComboTask, Mission, FAC_AttackGroup, FAC_EngageGroup, FAC.
-- Run as mission scripting (DO SCRIPT FILE, or dofile of this file for local testing).
-- An aircraft/player is needed to hear the native JTAC radio exchange. Set the
-- aircraft radio to 30.000 MHz FM and use the JTAC radio menu to request tasking.
-- To populate nine-line lines 1-3, place a BLUE Initial Point (IP) OBJECT in
-- the Mission Editor about 5-10 km west of the target before starting the mission.
-- A waypoint named "IP" does not create the mission's Initial Point object.
-- The empty mission has no IP or player aircraft; it can test tasking and movement,
-- but not the spoken nine-line. Use F10 Other to select the FAC task variant.

local tag = "[task-fac] "
local prefix = "Task FAC Demo "
local names = { fac = prefix .. "JTAC", target = prefix .. "Target", support = prefix .. "Support" }
local facPoint = { x = -320000, y = 638000 } -- open ground inland from Kobuleti
local targetPoint = { x = -320000, y = 638850 }
local supportPoint = { x = -320450, y = 637800 }
local supportEnd = { x = -320250, y = 637800 }
local targetEnd = { x = -320200, y = 638850 }
local radio = { frequency = 30000000, modulation = 1, callname = 1, number = 1 }

local previous = _G.TaskFACDemo
if previous then
    previous.active = false
    if previous.handler then world.removeEventHandler(previous.handler) end
    if previous.menu then missionCommands.removeItem(previous.menu) end
end
for _, name in pairs(names) do
    local old = Group.getByName(name)
    if old and old:isExist() then old:destroy() end
end

local state = { active = true, names = names }
_G.TaskFACDemo = state -- for live inspection and clean re-injection

local function announce(message)
    env.info(tag .. message)
    trigger.action.outTextForCoalition(coalition.side.BLUE, "FAC demo: " .. message, 12)
end

local function waypoint(point, speed)
    return {
        x = point.x, y = point.y, speed = speed, action = "Off Road",
        type = "Turning Point", task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local function spawn(countryId, name, typeName, point, heading)
    local group = assert(coalition.addGroup(countryId, Group.Category.GROUND, {
        name = name, task = "Ground Nothing",
        units = { { name = name .. "-1", type = typeName, skill = "Excellent",
            x = point.x, y = point.y, heading = heading } },
        route = { points = { waypoint(point, 0) } },
    }), "Could not spawn " .. name)
    return group
end

local target = spawn(country.id.RUSSIA, names.target, "Ural-375", targetPoint, 0)
local fac = spawn(country.id.USA, names.fac, "Hummer", facPoint, 0)
local support = spawn(country.id.USA, names.support, "Hummer", supportPoint, 0)
local facController = fac:getController()
local supportController = support:getController()
supportController:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.WEAPON_HOLD)
facController:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)

local function facParams()
    return {
        frequency = radio.frequency, modulation = radio.modulation,
        callname = radio.callname, number = radio.number,
        designation = "Auto", datalink = false,
    }
end

local function assign(mode)
    if not state.active or not fac:isExist() or not target:isExist() then return end
    local params = facParams()
    local taskId
    if mode == "assigned" then
        taskId = "FAC_AttackGroup" -- Perform Task: knows this specific group's location
        params.groupId = target:getID()
    elseif mode == "engage" then
        taskId = "FAC_EngageGroup" -- Enroute Task: must independently detect it
        params.groupId = target:getID()
        params.priority = 0
    else
        taskId = "FAC" -- Enroute Task: independently searches for targets
        params.priority = 0
    end
    facController:setTask({ id = taskId, params = params })
    state.mode = mode
    announce(taskId .. " assigned; JTAC 30.000 FM, target " .. names.target)
end
state.setMode = assign -- also allows TaskFACDemo.setMode("engage") from live SSE

local function route(group, startPoint, endPoint, speed)
    group:getController():setTask({ id = "Mission", params = {
        route = { points = { waypoint(startPoint, speed), waypoint(endPoint, speed) } },
    } })
end

state.menu = missionCommands.addSubMenu("FAC demo")
missionCommands.addCommand("Assign known target (FAC_AttackGroup)", state.menu, assign, "assigned")
missionCommands.addCommand("Search assigned target (FAC_EngageGroup)", state.menu, assign, "engage")
missionCommands.addCommand("Search area (FAC)", state.menu, assign, "search")

local function unitName(object)
    return object and object.getName and object:getName() or "unknown"
end
state.handler = {
    onEvent = function(_, event)
        if not state.active then return end
        if event.id == world.event.S_EVENT_HIT and event.target
            and unitName(event.target) == names.target .. "-1" then
            announce("Target truck hit by " .. unitName(event.initiator))
        elseif (event.id == world.event.S_EVENT_DEAD or event.id == world.event.S_EVENT_UNIT_LOST)
            and event.initiator and unitName(event.initiator) == names.target .. "-1"
            and not state.targetLost then
            state.targetLost = true
            announce("Target truck destroyed; FAC task has no remaining target")
        end
    end,
}
world.addEventHandler(state.handler)

local function begin()
    if not state.active then return end
    -- Newly spawned groups need one model-time second before controller tasking.
    route(target, targetPoint, targetEnd, 4)
    route(support, supportPoint, supportEnd, 5)
    assign("assigned")
    announce("Truck and friendly support vehicle moving; JTAC remains on station")
end
timer.scheduleFunction(begin, nil, timer.getTime() + 2)

local function monitor(_, now)
    if not state.active then return end
    local facUnit = fac:isExist() and fac:getUnit(1)
    local targetUnit = target:isExist() and target:getUnit(1)
    if facUnit and targetUnit and targetUnit:isExist() then
        local a, b = facUnit:getPoint(), targetUnit:getPoint()
        local distance = math.sqrt((a.x - b.x)^2 + (a.z - b.z)^2)
        local visible = land.isVisible({ x = a.x, y = a.y + 2, z = a.z },
            { x = b.x, y = b.y + 2, z = b.z })
        state.last = { time = now, distance = distance, los = visible,
            fac = { x = a.x, z = a.z }, target = { x = b.x, z = b.z } }
        if state.los ~= visible then
            state.los = visible
            announce(string.format("JTAC-target LOS %s (%.0f m)", visible and "clear" or "blocked", distance))
        end
        if not state.targetArrived
            and (b.x - targetEnd.x)^2 + (b.z - targetEnd.y)^2 < 35^2 then
            state.targetArrived = true
            announce("Target truck reached its destination")
        end
    end
    local vehicle = support:isExist() and support:getUnit(1)
    if vehicle and vehicle:isExist() and not state.supportArrived then
        local p = vehicle:getPoint()
        if (p.x - supportEnd.x)^2 + (p.z - supportEnd.y)^2 < 35^2 then
            state.supportArrived = true
            announce("Friendly support vehicle reached its staging point")
        end
    end
    return now + 5
end
timer.scheduleFunction(monitor, nil, timer.getTime() + 4)
announce("Groups spawned near Kobuleti; F10 Other > FAC demo switches task modes")
