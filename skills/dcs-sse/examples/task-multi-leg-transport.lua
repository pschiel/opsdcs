-- "Missions/Empty/Caucasus - Empty.miz": four soldiers travel by bus, CH-47, then another bus.
-- Task types: ComboTask, ControlledTask/Land, EmbarkToTransport, Embarking, Disembarking.
-- Zone 1 releases the helicopter's ground hold; zone 2 activates the second bus.
-- The CH-47 holds with ControlledTask/Land until flag 1; without the hold it leaves when no troops wait at Embarking.

local troopsName = "Task Multi-leg Troops"
local bus1Name = "Task Multi-leg Bus 1"
local heloName = "Task Multi-leg CH47"
local bus2Name = "Task Multi-leg Bus 2"
local soldierTypes = { "Soldier M249", "soldier_wwii_us", "soldier_wwii_us", "soldier_wwii_us" }
local zones = {
    { name = "Task Multi-leg Helo Pickup", x = 6917.9590493096, y = 386725.88409683, radius = 120 },
    { name = "Task Multi-leg Bus Pickup", x = 8467.1040268658, y = 384947.12255892, radius = 20 },
}

for _, name in ipairs({ troopsName, bus1Name, heloName, bus2Name }) do
    local existing = Group.getByName(name)
    assert(not (existing and existing:isExist()), "Restart the mission before reinjecting " .. name)
end
for _, zone in ipairs(zones) do
    assert(not trigger.misc.getZone(zone.name), "Restart the mission before reinjecting zones")
    trigger.misc.addZone({ name = zone.name, x = zone.x, y = zone.y, radius = zone.radius, type = 0 })
end

local function task(id, params)
    return { id = id, params = params, number = 1, enabled = true, auto = false }
end

local function point(x, y, alt, speed, action, kind, selectedTask)
    return {
        x = x, y = y, alt = alt, alt_type = "BARO", speed = speed,
        action = action, type = kind or "Turning Point",
        task = { id = "ComboTask", params = { tasks = selectedTask and { selectedTask } or {} } },
    }
end

local function route(points)
    return { points = points }
end

local soldiers = {}
local starts = {
    { x = 7155.6018090663, y = 385854.40649023 },
    { x = 7141.1755566744, y = 385853.51872085 },
    { x = 7135.4050557176, y = 385853.51872085 },
    { x = 7148.2777116981, y = 385854.40649023 },
}
for i, pos in ipairs(starts) do
    soldiers[i] = {
        name = troopsName .. "-" .. i, unitId = i, type = soldierTypes[i],
        skill = "Average", x = pos.x, y = pos.y, heading = 1.083726851264,
    }
end

local infantry = assert(coalition.addGroup(country.id.USA, Group.Category.GROUND, {
    name = troopsName, task = "Ground Nothing", units = soldiers,
    route = route({
        point(7155.6018090663, 385854.40649023, 29, 0, "Off Road"),
        point(7164.0140153625, 385870.28967353, 30, 4, "Off Road", nil,
            task("EmbarkToTransport", {
                x = 7172.9040482772, y = 385874.20731515, selectedType = "LAZ Bus", zoneRadius = 200,
            })),
        point(6915.6220112737, 386719.57409413, 34, 4, "Off Road", nil,
            task("EmbarkToTransport", {
                x = 6916.0091119867, y = 386720.19120844,
                selectedType = "CH-47Fbl1", zoneRadius = 80,
            })),
        point(8466.6434023715, 384950.54727289, 34, 4, "Off Road", nil,
            task("EmbarkToTransport", {
                x = 8469.4619901058, y = 384946.08450898, selectedType = "LAZ Bus", zoneRadius = 50,
            })),
    }),
}), "Unable to spawn infantry")
local infantryId = infantry:getID()

local function embark(transportUnitId, x, y)
    return task("Embarking", {
        x = x, y = y, groupsForEmbarking = { infantryId },
        distribution = { [transportUnitId] = { infantryId } },
        distributionFlag = false, durationFlag = false, duration = 300, onStartMission = false,
    })
end

local function disembark(x, y)
    return task("Disembarking", { x = x, y = y, groupsForEmbarking = { infantryId } })
end

local function bus(name, unitId, countryId, x, y, heading, points)
    local group = assert(coalition.addGroup(countryId, Group.Category.GROUND, {
        name = name, task = "Ground Nothing",
        units = { {
            name = name .. "-1", unitId = unitId, type = "LAZ Bus", skill = "Average",
            x = x, y = y, heading = heading,
        } },
        route = route(points),
    }), "Unable to spawn " .. name)
    assert(tonumber(group:getUnit(1):getID()) == unitId, "Bus ID differs from task distribution")
    return group
end

bus(bus1Name, 6, 80, 7408.2899250733, 385677.56558231, 2.4459798286701, {
    point(7408.2899250733, 385677.56558231, 30, 13.888888888889, "On Road"),
    point(7174.0338418648, 385874.88398648, 30, 13.888888888889, "On Road", nil,
        embark(6, 7173.4851830543, 385874.96764199)),
    point(6818.7454670190, 386583.28986502, 34, 5.5555555555556, "On Road", nil,
        disembark(6820.5220164273, 386587.88602605)),
})

trigger.action.setUserFlag("1", 0)
local helo = assert(coalition.addGroup(country.id.USA, Group.Category.HELICOPTER, {
    name = heloName, task = "Transport",
    units = { {
        name = heloName .. "-1", unitId = 7, type = "CH-47Fbl1", skill = "High",
        x = 6923.5679405959, y = 386738.97150983, alt = 34, alt_type = "BARO",
        heading = 0, speed = 44.444444444444, ropeLength = 15,
        payload = { fuel = 3054.592, flare = 120, chaff = 120, gun = 100, pylons = {} },
    } },
    route = route({
        point(6923.5679405959, 386738.97150983, 34, 44.444444444444, "From Ground Area Hot", "TakeOffGroundHot"),
    }),
}), "Unable to spawn CH-47")
assert(tonumber(helo:getUnit(1):getID()) == 7, "CH-47 ID differs from task distribution")

-- A ControlledTask stopCondition in the addGroup route never releases; assign the route as a Mission task.
local heloMission = { id = "Mission", params = { route = route({
        point(6923.5679405959, 386738.97150983, 34, 44.444444444444,
            "From Ground Area Hot", "TakeOffGroundHot", {
                id = "ControlledTask", number = 1, enabled = true, auto = false,
                params = {
                    task = { id = "Land", params = {
                        x = 6923.0893877331, y = 386738.81346041,
                        direction = 0, directionEnabled = false,
                        durationFlag = false, duration = 300, combatLandingFlag = false,
                    } },
                    stopCondition = { userFlag = "1" },
                },
            }),
        point(6923.5510056081, 386738.96517588, 34, 0, "Turning Point", nil,
            embark(7, 6923.1184047195, 386727.37961615)),
        point(8533.5447695294, 385079.32502474, 34, 44.444444444444, "Turning Point", nil,
            disembark(8533.5447695294, 385079.32502474)),
    }) } }
timer.scheduleFunction(function()
    helo:getController():setTask(heloMission)
end, nil, timer.getTime() + 1)

local bus2 = bus(bus2Name, 8, 80, 8477.6760801006, 384951.62435079, 4.1276487509096, {
    point(8477.6760801006, 384951.62435079, 34, 13.888888888889, "On Road"),
    point(8470.3064163946, 384943.14426387, 34, 13.888888888889, "On Road", nil,
        embark(8, 8470.5579324243, 384943.7007848)),
    point(8032.5395336277, 383971.01055345, 30, 13.888888888889, "On Road"),
})
trigger.action.setGroupAIOff(bus2)

local function allTroopsIn(zone)
    local members = infantry:getUnits()
    if #members ~= 4 then return false end
    local limit = zone.radius * zone.radius
    for _, unit in ipairs(members) do
        if not unit:isExist() then return false end
        local p = unit:getPoint()
        if (p.x - zone.x) ^ 2 + (p.z - zone.y) ^ 2 > limit then return false end
    end
    return true
end

local releasedHelo, activatedBus2 = false, false
local deadline = timer.getTime() + 2400
local function advance()
    local ok, err = pcall(function()
        if not releasedHelo and allTroopsIn(zones[1]) then
            trigger.action.setUserFlag("1", 1)
            releasedHelo = true
            env.info("[task-multi-leg-transport] infantry reached helicopter; flag 1 set")
        end
        if not activatedBus2 and allTroopsIn(zones[2]) then
            trigger.action.setGroupAIOn(bus2)
            activatedBus2 = true
            env.info("[task-multi-leg-transport] infantry reached bus 2; bus AI on")
        end
    end)
    if not ok then env.error("[task-multi-leg-transport] stage check: " .. tostring(err)) end
    if not activatedBus2 and timer.getTime() < deadline then return timer.getTime() + 1 end
end

timer.scheduleFunction(advance, nil, timer.getTime() + 1)
env.info(string.format("[task-multi-leg-transport] spawned infantry=%d, bus 1, CH-47, bus 2 (AI off)", infantryId))
