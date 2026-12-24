-- Inject in "Missions/Empty/Caucasus - Empty.miz".
-- Task types: ComboTask, Mission, EmbarkToTransport, Embarking, Disembarking.
-- Assign one Mission task per group one second after spawning.

local pickup = { x = -50021.913547596, y = 298517.30950264 }
local embark = { x = -50021.304031395, y = 298498.4145004 }
local drop = { x = -45038.173883851, y = 298457.99446087 }
local troopStart = { x = -50106.088236984, y = 298404.35468462 }
local troopPickup = { x = -50058.489534163, y = 298445.70631507 }
local troopDrop = { x = -45037.820710594, y = 298354.3545244 }

local function waypoint(x, y, alt, speed, action, kind, tasks)
    return {
        x = x, y = y, alt = alt, alt_type = "BARO", speed = speed,
        action = action, type = kind,
        task = { id = "ComboTask", params = { tasks = tasks or {} } },
    }
end

local function perform(id, params)
    return { id = id, params = params, enabled = true, auto = false, number = 1 }
end

local troops = {}
for i = 1, 5 do
    troops[i] = {
        name = "Task CH47 Troop-" .. i, type = "Soldier M4", skill = "Average",
        x = troopStart.x - (i - 1) * 3, y = troopStart.y, heading = 0,
    }
end
local ground = assert(coalition.addGroup(country.id.USA, Group.Category.GROUND, {
    name = "Task CH47 Troops", task = "Ground Nothing", units = troops,
    route = { points = {
        waypoint(troopStart.x, troopStart.y, 22, 0, "Off Road", "Turning Point"),
    } },
}))

local desc = assert(Unit.getDescByName("CH-47Fbl1"))
local helicopter = assert(coalition.addGroup(country.id.USA, Group.Category.HELICOPTER, {
    name = "Task CH47", task = "Transport", units = {{
        name = "Task CH47-1", type = "CH-47Fbl1", skill = "Excellent",
        x = pickup.x, y = pickup.y, alt = 22, alt_type = "BARO", speed = 44.444444444444,
        heading = 0, payload = { fuel = desc.fuelMassMax, pylons = {} },
    }},
    route = { points = {
        waypoint(pickup.x, pickup.y, 22, 44.444444444444, "From Ground Area Hot", "TakeOffGroundHot"),
    } },
}))

local groundMission = { id = "Mission", params = { route = { points = {
    waypoint(troopStart.x, troopStart.y, 22, 0, "Off Road", "Turning Point"),
    waypoint(troopPickup.x, troopPickup.y, 22, 4, "Off Road", "Turning Point", {
        perform("EmbarkToTransport", {
            x = -50016.028951358, y = 298477.95081781,
            selectedType = "CH-47Fbl1", zoneRadius = 200,
        }),
    }),
    waypoint(troopDrop.x, troopDrop.y, 108, 4, "Off Road", "Turning Point"),
    waypoint(-44781.596334464, 298347.20390687, 108, 4, "Off Road", "Turning Point"),
} } } }

local helicopterMission = { id = "Mission", params = { route = { points = {
    waypoint(pickup.x, pickup.y, 22, 44.444444444444, "From Ground Area Hot", "TakeOffGroundHot"),
    waypoint(embark.x, embark.y, 22, 44.444444444444, "Turning Point", "Turning Point", {
        perform("Embarking", {
            x = embark.x, y = embark.y, groupsForEmbarking = { ground:getID() },
            distribution = { [tonumber(helicopter:getUnit(1):getID())] = { ground:getID() } },
            durationFlag = false, distributionFlag = false, duration = 300, onStartMission = false,
        }),
    }),
    waypoint(drop.x, drop.y, 108, 44.444444444444, "Turning Point", "Turning Point", {
        perform("Disembarking", {
            x = -45036.813532536, y = 298355.36170245,
            groupsForEmbarking = { ground:getID() },
        }),
    }),
    waypoint(-50378.611328, 298406.15625, 500, 55.555555555556, "Turning Point", "Turning Point"),
} } } }

timer.scheduleFunction(function()
    ground:getController():setTask(groundMission)
    helicopter:getController():setTask(helicopterMission)
    env.info("[task-helicopter-transport] assigned both Mission tasks")
end, nil, timer.getTime() + 1)

env.info("[task-helicopter-transport] spawned CH-47 and infantry")
