-- Tracks infantry embarkation, transport occupancy, cargo, and controller task state.
-- Run in mission scripting/SSE. Reloading replaces the previous scheduled loop.
-- SSE exposes Controller.hasTask(), but no Controller.getTask() function.

local updateInterval = 1
local messageDuration = 5
local logPrefix = "[embark-tracker] "

embarkTracker = embarkTracker or { generation = 0 }
embarkTracker.generation = embarkTracker.generation + 1
local generation = embarkTracker.generation

local function call(method, object, ...)
    if not method or not object then return nil end
    local ok, first, second = pcall(method, object, ...)
    if not ok then return nil end
    return first, second
end

local function yesNo(value)
    if value == nil then return "n/a" end
    return value and "yes" or "no"
end

local function objectNames(objects)
    if not objects or #objects == 0 then return "-" end

    local names = {}
    for _, object in pairs(objects) do
        names[#names + 1] = call(Group.getName, object) or "?"
    end
    table.sort(names)
    return table.concat(names, ", ")
end

local function cargoNames(cargos)
    if not cargos or #cargos == 0 then return "-" end

    local names = {}
    for _, cargo in pairs(cargos) do
        local name = call(StaticObject.getCargoDisplayName, cargo)
            or call(Object.getName, cargo)
            or "?"
        local weight = call(StaticObject.getCargoWeight, cargo)
        if weight then
            name = string.format("%s (%g kg)", name, weight)
        end
        names[#names + 1] = name
    end
    table.sort(names)
    return table.concat(names, ", ")
end

local function groupHasTask(group)
    local controller = call(Group.getController, group)
    return call(Controller.hasTask, controller)
end

local function groupPosition(group)
    local unit = call(Group.getUnit, group, 1)
    local point = call(Object.getPoint, unit)
    if not point then return "n/a" end
    return string.format("%.0f,%.0f", point.x, point.z)
end

local function inspectUnit(unit)
    local objectId = call(Unit.getObjectID, unit)
    local capacity = call(Unit.getDescentCapacity, unit)
    local onboardCount, reserve = call(Unit.getDescentOnBoard, unit)
    local isTransport = call(Object.hasAttribute, unit, "Transports")
        or call(Object.hasAttribute, unit, "Transport helicopters")
        or (capacity ~= nil and capacity > 0)

    if not isTransport then return nil end

    local onboardGroups
    local embarkableGroups
    local markableGroups
    if objectId then
        onboardGroups = coalition.getDescentsOnBoard(objectId)
        embarkableGroups = coalition.getAllDescents(objectId, true)
        markableGroups = coalition.getAllDescents(objectId, false)
    end

    return {
        name = call(Object.getName, unit) or "?",
        typeName = call(Object.getTypeName, unit) or "?",
        objectId = objectId,
        capacity = capacity,
        onboardCount = onboardCount,
        reserve = reserve,
        onboardGroups = onboardGroups,
        embarkableGroups = embarkableGroups,
        markableGroups = markableGroups,
        cargos = call(Unit.getCargosOnBoard, unit),
        rampOpen = call(Unit.checkOpenRamp, unit),
    }
end

local function appendGroup(lines, group, sideName)
    local groupName = call(Group.getName, group) or "?"
    local groupId = call(Group.getID, group)
    local units = call(Group.getUnits, group) or {}
    local infantry = false
    local transports = {}

    for _, unit in pairs(units) do
        if call(Object.hasAttribute, unit, "Infantry") then
            infantry = true
        end

        local transport = inspectUnit(unit)
        if transport then
            transports[#transports + 1] = transport
        end
    end

    if not infantry and #transports == 0 then return end

    lines[#lines + 1] = ""
    lines[#lines + 1] = string.format(
        "Group: %s [%s]",
        groupName,
        infantry and "infantry" or "transport"
    )
    lines[#lines + 1] = string.format(
        "  id=%s side=%s size=%s hasTask=%s",
        tostring(groupId),
        sideName,
        tostring(call(Group.getSize, group) or "n/a"),
        yesNo(groupHasTask(group))
    )
    lines[#lines + 1] = "  pos(x,z)=" .. groupPosition(group)

    for _, unit in pairs(units) do
        local transport = inspectUnit(unit)
        lines[#lines + 1] = "  Unit: " .. (call(Object.getName, unit) or "?")
        lines[#lines + 1] = string.format(
            "    id=%s type=%s",
            tostring(call(Unit.getObjectID, unit) or "n/a"),
            call(Object.getTypeName, unit) or "?"
        )

        if transport then
            lines[#lines + 1] = string.format(
                "    descents: capacity=%s onboard=%s reserve=%s",
                tostring(transport.capacity or "n/a"),
                tostring(transport.onboardCount or "n/a"),
                tostring(transport.reserve or "n/a")
            )
            lines[#lines + 1] = "    onboard groups: " .. objectNames(transport.onboardGroups)
            lines[#lines + 1] = "    candidates(true): " .. objectNames(transport.embarkableGroups)
            lines[#lines + 1] = "    candidates(false): " .. objectNames(transport.markableGroups)
            lines[#lines + 1] = "    cargo: " .. cargoNames(transport.cargos)
            lines[#lines + 1] = "    ramp open: " .. yesNo(transport.rampOpen)
        end
    end
end

local sides = {
    { id = coalition.side.NEUTRAL, name = "neutral" },
    { id = coalition.side.RED, name = "red" },
    { id = coalition.side.BLUE, name = "blue" },
}

local function update(argument, time)
    if argument ~= embarkTracker.generation then return nil end

    local lines = { string.format("EMBARK TRACKER t=%.1f", time) }

    for _, side in pairs(sides) do
        local groups = coalition.getGroups(side.id) or {}
        for _, group in pairs(groups) do
            appendGroup(lines, group, side.name)
        end
    end

    if #lines == 1 then
        lines[#lines + 1] = "No infantry or transport-capable units found"
    end

    local snapshot = table.concat(lines, "\n")
    trigger.action.outText(snapshot, messageDuration, true)
    env.info(logPrefix .. snapshot)
    return time + updateInterval
end

env.info(logPrefix .. "started")
timer.scheduleFunction(update, generation, timer.getTime() + updateInterval)
