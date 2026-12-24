-- Self-contained AttackUnit fixture for mission scripting/SSE.
-- Task types: ComboTask, AttackUnit.
-- Run an all-events handler first when using this fixture for event discovery.

local config = {
    attackerCountry = country.id.USA,
    attackerGroupName = "Task Ground Combat Attacker",
    attackerUnitName = "Task Ground Combat Attacker-1",
    attackerType = "M-1 Abrams",
    targetCountry = country.id.RUSSIA,
    targetGroupName = "Task Ground Combat Target",
    targetUnitName = "Task Ground Combat Target-1",
    targetType = "Ural-375",
    -- Flat terrain beside Kobuleti on Caucasus.
    attackerPoint = { x = -317300, y = 635600 },
    targetPoint = { x = -317000, y = 635600 },
}

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then
        group:destroy()
    end
end

local function routePoint(point)
    return {
        x = point.x,
        y = point.y,
        action = "Off Road",
        speed = 0,
        type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

local function spawnGroup(countryId, groupName, unitName, unitType, point, heading)
    local group = coalition.addGroup(countryId, Group.Category.GROUND, {
        name = groupName,
        task = "Ground Nothing",
        units = {
            {
                name = unitName,
                type = unitType,
                x = point.x,
                y = point.y,
                heading = heading,
                skill = "Excellent",
            },
        },
        route = { points = { routePoint(point) } },
    })
    assert(group, "Unable to spawn group: " .. groupName)
    return group
end

destroyExistingGroup(config.attackerGroupName)
destroyExistingGroup(config.targetGroupName)

local targetGroup = spawnGroup(
    config.targetCountry,
    config.targetGroupName,
    config.targetUnitName,
    config.targetType,
    config.targetPoint,
    math.pi
)
local attackerGroup = spawnGroup(
    config.attackerCountry,
    config.attackerGroupName,
    config.attackerUnitName,
    config.attackerType,
    config.attackerPoint,
    0
)

local targetUnit = targetGroup:getUnit(1)
assert(targetUnit, "Target unit was not created")

local controller = attackerGroup:getController()
controller:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.OPEN_FIRE)
controller:setOption(AI.Option.Ground.id.ALARM_STATE, AI.Option.Ground.val.ALARM_STATE.RED)
controller:setTask({
    id = "AttackUnit",
    params = {
        unitId = targetUnit:getID(),
        groupAttack = true,
    },
})

env.info(string.format(
    "[task-ground-combat] assigned AttackUnit attacker=%s target=%s targetId=%s",
    config.attackerUnitName,
    config.targetUnitName,
    tostring(targetUnit:getID())
))
