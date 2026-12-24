-- Add one group-specific F10 command when a player enters an aircraft.

local menuByGroupId = {}

local function exampleCommand(groupId)
    trigger.action.outTextForGroup(groupId, "Command invoked for group " .. groupId, 5)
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
        groupId, "Example command", nil, exampleCommand, groupId)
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
