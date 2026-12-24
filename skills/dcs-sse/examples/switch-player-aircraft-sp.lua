-- Advanced single-player helper: switch to an existing mission aircraft by
-- mission UNIT NAME. DCS.setPlayerUnit is a GUI API, so this bridges from SSE.

local aircraftUnitNames = { "p1", "p2", "p3" }

local function switchPlayerAircraft(unitName)
    local unit = Unit.getByName(unitName)
    if not unit then
        trigger.action.outText("Aircraft not found: " .. unitName, 5)
        return
    end

    local _, success = net.dostring_in("gui", string.format("DCS.setPlayerUnit(%d)", unit:getID()))
    if not success then
        trigger.action.outText("Could not switch to " .. unitName, 5)
    end
end

for _, unitName in ipairs(aircraftUnitNames) do
    missionCommands.addCommand("Switch player to " .. unitName, nil, switchPlayerAircraft, unitName)
end
