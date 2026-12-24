-- Add an F10 command that reports each player's MGRS position and heading.

local cooldownByUnitName = {}
local menuByGroupId = {}
local cooldownSeconds = 30

local function degreesToDirection(degrees)
    local directions = {
        "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
        "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW",
    }
    return directions[math.floor((degrees + 11.25) / 22.5) % 16 + 1]
end

local function showPosition(groupId, unitName)
    local now = timer.getTime()
    if cooldownByUnitName[unitName] and now < cooldownByUnitName[unitName] then return end

    local unit = Unit.getByName(unitName)
    if not unit or not unit:isExist() then return end
    cooldownByUnitName[unitName] = now + cooldownSeconds

    local position = unit:getPosition()
    local latitude, longitude = coord.LOtoLL(position.p)
    local mgrs = coord.LLtoMGRS(latitude, longitude)
    local heading = math.deg(math.atan2(position.x.z, position.x.x)) % 360
    trigger.action.outTextForGroup(groupId, string.format(
        "MGRS: %s %s %05d %05d\nHeading: %03d deg (%s)",
        mgrs.UTMZone, mgrs.MGRSDigraph, mgrs.Easting, mgrs.Northing,
        math.floor(heading + 0.5) % 360, degreesToDirection(heading)), 10)
end

local function addMenuForUnit(unit)
    if not unit or not unit:isExist() or unit:getCategory() ~= Object.Category.UNIT
        or not unit:getPlayerName()
    then
        return
    end
    local group = unit:getGroup()
    if not group then return end
    local groupId = group:getID()
    if menuByGroupId[groupId] then return end
    menuByGroupId[groupId] = missionCommands.addCommandForGroup(
        groupId, "Show MGRS and heading", nil, showPosition, groupId, unit:getName())
end

for _, side in ipairs({ coalition.side.RED, coalition.side.BLUE }) do
    for _, unit in ipairs(coalition.getPlayers(side)) do
        addMenuForUnit(unit)
    end
end

world.addEventHandler({
    onEvent = function(_, event)
        if event and event.id == world.event.S_EVENT_BIRTH then
            addMenuForUnit(event.initiator)
        end
    end,
})
