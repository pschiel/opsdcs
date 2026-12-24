-- Single-player explosion helper. Each command explodes at the player aircraft's
-- center and reports its life one second later. Damage varies by airframe.

local function damagePlayer(power)
    local player = world.getPlayer()
    if not player or not player:isExist() then
        trigger.action.outText("Player aircraft not found", 5)
        return
    end

    local unitName = player:getName()
    local lifeBefore = player:getLife()
    trigger.action.explosion(player:getPoint(), power)

    timer.scheduleFunction(function()
        local unit = Unit.getByName(unitName)
        if not unit or not unit:isExist() then
            trigger.action.outText(string.format("Power %g: player aircraft destroyed", power), 5)
            return
        end
        trigger.action.outText(
            string.format(
                "Power %g: life %.1f -> %.1f / %.1f",
                power,
                lifeBefore,
                unit:getLife(),
                unit:getLife0()
            ),
            5
        )
    end, nil, timer.getTime() + 1)
end

missionCommands.addCommand("Damage player aircraft (power 1)", nil, damagePlayer, 1)
missionCommands.addCommand("Damage player aircraft (power 100)", nil, damagePlayer, 100)
