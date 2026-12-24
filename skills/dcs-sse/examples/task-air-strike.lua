-- Four F-16s attack truck groups; a B-52H and two F-16s attack Batumi's runway.
-- Task types: ComboTask, Bombing, AttackGroup, TossAttack, Strafing,
-- CarpetBombing, BombingRunway, AttackMapObject.
-- Run an all-events handler first when using this fixture for event discovery.

local config = {
    attackerCountry = country.id.USA,
    attackerGroupName = "Task Air Strike Attacker",
    attackerUnitName = "Task Air Strike Attacker-1",
    attackerType = "F-16C_50",
    targetCountry = country.id.RUSSIA,
    targetGroupName = "Task Air Strike Target",
    targetUnitName = "Task Air Strike Target-",
    targetType = "Ural-375",
    groupAttackerGroupName = "Task Air Strike Group Attacker",
    groupAttackerUnitName = "Task Air Strike Group Attacker-1",
    groupTargetGroupName = "Task Air Strike Group Target",
    groupTargetUnitName = "Task Air Strike Group Target-",
    -- Point bombing starts east; AttackGroup starts 6 km southwest on its 27-degree bomb run.
    attackerPoint = { x = -317000, y = 641600 },
    targetPoint = { x = -317000, y = 635600 },
    groupAttackerPoint = { x = -321366.40956605, y = 632916.41128907 },
    groupTargetPoint = { x = -316000, y = 635600 },
    groupAltitude = 500,
    groupSpeed = 136.11111111111, -- spawn speed; direct AttackGroup accelerates to ~216 m/s
    groupHeading = 0.46370484159318,
    altitude = 2000,
    speed = 220,
}

-- The F-16s start 6 km east; the carpet route matches the live ME runway example.
local additionalStrikes = {
    { label = "Toss", taskId = "TossAttack", x = -315000, y = 635600 },
    { label = "Strafing", taskId = "Strafing", x = -314000, y = 635600 },
    -- Batumi runway target and aligned WP0/WP1 copied from the working ME route.
    { label = "Carpet", taskId = "CarpetBombing", aircraftType = "B-52H",
        altitude = 2000, speed = 144.44444444444, heading = -0.94405342557841,
        x = -356391.53832404, y = 618225.15453638,
        startPoint = { x = -359045.74833174, y = 622091.20491135 },
        actionPoint = { x = -358661.79981211, y = 621560.99028901 } },
}

-- Independent, fast F-16 baselines copied from the live Mission Editor.
local editorBaselines = {
    {
        label = "Runway", taskId = "BombingRunway", altitude = 2000,
        speed = 219.44444444444, heading = -0.93102654397532,
        startPoint = { x = -363267.65062966, y = 628212.54441761 },
        actionPoint = { x = -362839.38481767, y = 627637.06223274 },
        params = {
            runwayId = 22, weaponType = 1073741822, expend = "Auto",
            attackQtyLimit = false, attackQty = 1, groupAttack = true,
            directionEnabled = false, direction = 0,
            altitudeEnabled = false, altitude = 2000,
        },
    },
    {
        label = "Map Object", taskId = "AttackMapObject", altitude = 500,
        speed = 136.11111111111, heading = -1.070355513649,
        startPoint = { x = -359220.01391861, y = 623753.97448678 },
        actionPoint = { x = -358896.03746469, y = 623161.56039961 },
        params = {
            x = -356458.04332596, y = 618568.20129944,
            weaponType = 2032, expend = "All",
            attackQtyLimit = false, attackQty = 1, groupAttack = false,
            directionEnabled = true, direction = 2.0943951023932,
            altitudeEnabled = false, altitude = 2000,
        },
    },
}

local function destroyExistingGroup(name)
    local group = Group.getByName(name)
    if group and group:isExist() then
        group:destroy()
    end
end

local function routePoint(point, altitude, speed)
    return {
        x = point.x,
        y = point.y,
        alt = altitude,
        alt_type = "BARO",
        action = "Turning Point",
        speed = speed,
        type = "Turning Point",
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

destroyExistingGroup(config.attackerGroupName)
destroyExistingGroup(config.targetGroupName)
destroyExistingGroup(config.groupAttackerGroupName)
destroyExistingGroup(config.groupTargetGroupName)
for _, strike in ipairs(additionalStrikes) do
    destroyExistingGroup("Task Air Strike " .. strike.label .. " Attacker")
    destroyExistingGroup("Task Air Strike " .. strike.label .. " Target")
end
for _, baseline in ipairs(editorBaselines) do
    destroyExistingGroup("Task Air Strike " .. baseline.label .. " Attacker")
end

local function spawnTargets(name, unitPrefix, point)
    local units = {}
    for index = 1, 6 do
        local column = (index - 1) % 3
        local row = math.floor((index - 1) / 3)
        units[index] = {
            name = unitPrefix .. index,
            type = config.targetType,
            x = point.x + (column - 1) * 18,
            y = point.y + (row * 18 - 9),
            heading = math.pi,
            skill = "Excellent",
        }
    end
    return assert(coalition.addGroup(config.targetCountry, Group.Category.GROUND, {
        name = name,
        task = "Ground Nothing",
        units = units,
        route = { points = { routePoint(point, 0, 0) } },
    }), "Unable to spawn target group: " .. name)
end

local targetGroup = spawnTargets(config.targetGroupName, config.targetUnitName, config.targetPoint)
local groupTarget = spawnTargets(config.groupTargetGroupName, config.groupTargetUnitName, config.groupTargetPoint)

local function mk82FuzeSettings(outerStation)
    local settings = {
        NFP_PRESID = "MDRN_B_A_GPLD", NFP_PRESVER = 2,
        NFP_fuze_type_nose = "M904E4", NFP_fuze_type_tail = "M905",
        ["00_prfx_arm_delay_ctrl_M904E4"] = 4,
        ["00_prfx_function_delay_ctrl_M904E4"] = 0,
        ["01_prfx_arm_delay_ctrl_M905"] = 4,
        ["01_prfx_function_delay_ctrl_M905"] = 0,
    }
    if outerStation then settings.NFP_VIS_DrawArgNo_57 = 0 end
    return settings
end

local function editorF16Payload()
    return {
        fuel = 3249, flare = 60, chaff = 60, gun = 100, ammo_type = 5,
        pylons = {
            [4] = { CLSID = "{TER_9A_3*MK-82}", settings = mk82FuzeSettings(true) },
            [6] = { CLSID = "{TER_9A_3*MK-82}", settings = mk82FuzeSettings(true) },
        },
    }
end

local function spawnAttacker(name, unitName, point, gunsOnly, aircraftType, altitude, speed, heading, role, payloadOverride)
    -- B-52H bomb stations and fuzes from the working Mission Editor group.
    local payload = aircraftType == "B-52H" and {
        fuel = 141135, flare = 192, chaff = 1125, gun = 100,
        pylons = {
            [1] = { CLSID = "{585D626E-7F42-4073-AB70-41E728C333E2}", settings = mk82FuzeSettings(true) },
            [2] = { CLSID = "{6C47D097-83FF-4FB2-9496-EAB36DDF0B05}", settings = mk82FuzeSettings() },
            [3] = { CLSID = "{585D626E-7F42-4073-AB70-41E728C333E2}", settings = mk82FuzeSettings(true) },
        },
    } or {
        fuel = 2500, flare = 60, chaff = 60, gun = 100,
        pylons = gunsOnly and {} or {
            [3] = { CLSID = "{TER_9A_3*MK-82}" },
            [7] = { CLSID = "{TER_9A_3*MK-82}" },
        },
    }
    return assert(coalition.addGroup(config.attackerCountry, Group.Category.AIRPLANE, {
        name = name,
        task = role or "Ground Attack",
        units = {
            {
                name = unitName,
                type = aircraftType or config.attackerType,
                skill = "Excellent",
                x = point.x,
                y = point.y,
                alt = altitude or config.altitude,
                alt_type = "BARO",
                speed = speed or config.speed,
                heading = heading or math.pi * 1.5,
                payload = payloadOverride or payload,
            },
        },
        route = { points = { routePoint(point, altitude or config.altitude, speed or config.speed) } },
    }), "Unable to spawn attacker group: " .. name)
end

local attackerGroup = spawnAttacker(config.attackerGroupName, config.attackerUnitName, config.attackerPoint)
local groupAttacker = spawnAttacker(config.groupAttackerGroupName, config.groupAttackerUnitName,
    config.groupAttackerPoint, false, config.attackerType, config.groupAltitude,
    config.groupSpeed, config.groupHeading, "CAS", editorF16Payload())
for _, strike in ipairs(additionalStrikes) do
    strike.targetPoint = { x = strike.x, y = strike.y }
    strike.attackerPoint = strike.startPoint or { x = strike.x, y = strike.y + 6000 }
    strike.targetName = strike.taskId == "CarpetBombing" and "Batumi runway"
        or "Task Air Strike " .. strike.label .. " Target"
    strike.attackerName = "Task Air Strike " .. strike.label .. " Attacker"
    if strike.taskId ~= "CarpetBombing" then
        spawnTargets(strike.targetName, strike.targetName .. "-", strike.targetPoint)
    end
    spawnAttacker(strike.attackerName, strike.attackerName .. "-1", strike.attackerPoint,
        strike.taskId == "Strafing", strike.aircraftType, strike.altitude, strike.speed, strike.heading)
end
for _, baseline in ipairs(editorBaselines) do
    baseline.attackerName = "Task Air Strike " .. baseline.label .. " Attacker"
    spawnAttacker(baseline.attackerName, baseline.attackerName .. "-1", baseline.startPoint,
        false, config.attackerType, baseline.altitude, baseline.speed, baseline.heading,
        "Runway Attack", editorF16Payload())
end

local function assignStrikeTask()
    local group = assert(Group.getByName(config.attackerGroupName), "Attacker group disappeared")
    local controller = group:getController()
    controller:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.OPEN_FIRE)
    controller:setTask({
        id = "Bombing",
        params = {
            x = config.targetPoint.x,
            y = config.targetPoint.y,
            expend = AI.Task.WeaponExpend.ALL,
            attackQtyLimit = true,
            attackQty = 1,
            groupAttack = true,
            directionEnabled = true,
            -- Mission Editor "DIRECTION FROM": approach from east while flying west.
            direction = math.pi / 2,
            altitudeEnabled = true,
            altitude = config.altitude,
        },
    })

    env.info(string.format(
        "[task-air-strike] assigned Bombing attacker=%s target=%s point=(%.0f, %.0f)",
        config.attackerUnitName,
        config.targetGroupName,
        config.targetPoint.x,
        config.targetPoint.y
    ))

    local groupController = groupAttacker:getController()
    groupController:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.OPEN_FIRE)
    groupController:setTask({
        id = "AttackGroup",
        params = {
            groupId = groupTarget:getID(),
            expend = AI.Task.WeaponExpend.ALL,
            attackQtyLimit = true,
            attackQty = 1,
            groupAttack = true,
        },
    })
    env.info(string.format(
        "[task-air-strike] assigned AttackGroup attacker=%s target=%s groupId=%d",
        config.groupAttackerUnitName, config.groupTargetGroupName, groupTarget:getID()
    ))

    for _, strike in ipairs(additionalStrikes) do
        local strikeGroup = assert(Group.getByName(strike.attackerName), strike.attackerName .. " disappeared")
        local strikeController = strikeGroup:getController()
        strikeController:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.OPEN_FIRE)
        local params = {
            x = strike.targetPoint.x, y = strike.targetPoint.y,
            expend = AI.Task.WeaponExpend.ALL,
            groupAttack = false,
        }
        if strike.taskId == "TossAttack" then
            -- ME defaults: 35-degree toss, zero release interval; Mk-82 iron bombs.
            params.weaponType = 240
            params.attackType = "Toss"
            params.desiredAngle = 35
            params.timing = 0
            params.speed = config.speed
            params.directionEnabled = true
            params.direction = math.pi / 2 -- from east
        elseif strike.taskId == "Strafing" then
            params.weaponType = 805306368 -- ME's cannon mask; no bombs on this attacker
            params.attackQtyLimit = true
            params.attackQty = 1
            params.length = 0 -- one aim point, not a long strafing strip
            params.directionEnabled = true
            params.direction = math.pi / 2
        else
            -- ME's Bombs mask, full release, and 1-km pattern; altitude override off.
            params.weaponType = 2032
            params.attackType = "Carpet"
            params.carpetLength = 1000
            params.attackQtyLimit = false
            params.attackQty = 1
            params.altitudeEnabled = false
            params.altitude = strike.altitude
        end
        if strike.taskId == "CarpetBombing" then
            local actionPoint = routePoint(strike.actionPoint, strike.altitude, strike.speed)
            actionPoint.task.params.tasks[1] = {
                id = strike.taskId, params = params, number = 1, enabled = true, auto = false,
            }
            strikeController:setTask({
                id = "Mission",
                params = { route = { points = {
                    routePoint(strike.attackerPoint, strike.altitude, strike.speed),
                    actionPoint,
                } } },
            })
        else
            strikeController:setTask({ id = strike.taskId, params = params })
        end
        env.info(string.format(
            "[task-air-strike] assigned %s attacker=%s target=%s point=(%.0f, %.0f)",
            strike.taskId, strike.attackerName, strike.targetName, strike.targetPoint.x, strike.targetPoint.y
        ))
    end

    for _, baseline in ipairs(editorBaselines) do
        local baselineGroup = assert(Group.getByName(baseline.attackerName), baseline.attackerName .. " disappeared")
        local baselineController = baselineGroup:getController()
        baselineController:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.OPEN_FIRE)
        local actionPoint = routePoint(baseline.actionPoint, baseline.altitude, baseline.speed)
        actionPoint.task.params.tasks[1] = {
            id = baseline.taskId, params = baseline.params, number = 1, enabled = true, auto = false,
        }
        baselineController:setTask({
            id = "Mission",
            params = { route = { points = {
                routePoint(baseline.startPoint, baseline.altitude, baseline.speed),
                actionPoint,
            } } },
        })
        env.info("[task-air-strike] assigned " .. baseline.taskId .. " attacker=" .. baseline.attackerName)
    end
end

timer.scheduleFunction(function()
    local ok, err = pcall(assignStrikeTask)
    if not ok then env.error("[task-air-strike] assignment failed: " .. tostring(err)) end
end, nil, timer.getTime() + 1)
