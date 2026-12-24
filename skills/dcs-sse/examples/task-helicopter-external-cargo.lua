-- "Missions/Empty/Caucasus - Empty.miz": two CH-47s sling-load cargo near Batumi.
-- Task types: ComboTask, ExternalCargoLoad, ExternalCargoUnLoad, CargoTransportation.
-- The load/unload helicopter may circle repeatedly before setting down its cargo.

local zones = {
    { name = "Task Sling Zone 1", x = -356174.39788089, y = 615746.69735119, radius = 100 },
    { name = "Task Sling Zone 2", x = -356237.02168505, y = 616055.37466791, radius = 100 },
}
local cases = {
    {
        name = "Task Sling Load Helo", transportId = 900101,
        cargoName = "Task Sling Load Cargo", cargoId = 900102,
        start = { x = -356028.30180941, y = 618149.76438261 },
        pickup = { x = -356036.06858056, y = 618147.70974519, alt = 0 },
        destination = { x = -356171.78570204, y = 615758.88423681, alt = 30 },
        destinationSpeed = 41.666666666667, loadTask = "ExternalCargoLoad",
    },
    {
        name = "Task Sling Transport Helo", transportId = 900103,
        cargoName = "Task Sling Transport Cargo", cargoId = 900104,
        start = { x = -356107.30804748, y = 618247.04118442 },
        pickup = { x = -356114.63672643, y = 618248.06437687, alt = 10 },
        destination = { x = -356229.91268675, y = 616053.79489051, alt = 37.488684513518 },
        destinationSpeed = 41.666666666667, loadTask = "CargoTransportation",
    },
}

for _, zone in ipairs(zones) do
    assert(not trigger.misc.getZone(zone.name), "Restart mission before injecting sling-load zones again")
    -- AI tasks need the ID assigned by addZone, not the zone's name.
    local created = assert(trigger.misc.addZone({
        name = zone.name, type = 0, x = zone.x, y = zone.y,
        radius = zone.radius, hidden = false,
    }), "Unable to add " .. zone.name)
    zone.runtimeId = assert(created.zoneId, "Zone has no runtime ID: " .. zone.name)
end

local function waypoint(point, altitude, speed, action, waypointType)
    return {
        x = point.x, y = point.y, alt = altitude, alt_type = "BARO", speed = speed,
        action = action, type = waypointType,
        task = { id = "ComboTask", params = { tasks = {} } },
    }
end

for _, setup in ipairs(cases) do
    local oldHelo = Group.getByName(setup.name)
    local oldCargo = StaticObject.getByName(setup.cargoName)
    assert(not (oldHelo and oldHelo:isExist()) and not (oldCargo and oldCargo:isExist()),
        "Restart the mission before injecting the sling-load fixture again")

    local cargo = assert(coalition.addStaticObject(country.id.USA, {
        name = setup.cargoName, type = "uh1h_cargo", shape_name = "ab-212_cargo",
        category = "Cargos", canCargo = true, mass = 1000,
        x = setup.pickup.x, y = setup.pickup.y, alt = setup.pickup.alt, heading = 0,
        groupId = setup.cargoId, unitId = setup.cargoId,
    }), "Unable to spawn " .. setup.cargoName)
    local cargoId = assert(tonumber(cargo:getID()), "Cargo ID is not numeric")

    local pickupPoint = waypoint(setup.start, 10, 44.444444444444,
        "From Ground Area Hot", "TakeOffGroundHot")
    local loadParams = { groupId = cargoId, unitId = cargoId, unitIdTransport = setup.transportId }
    if setup.loadTask == "CargoTransportation" then loadParams.zoneId = zones[2].runtimeId end
    pickupPoint.task.params.tasks[1] = {
        id = setup.loadTask, number = 1, enabled = true, auto = false, params = loadParams,
    }
    local dropPoint = waypoint(setup.destination, setup.destination.alt,
        setup.destinationSpeed, "Turning Point", "Turning Point")
    dropPoint.task.params.tasks[1] = {
        id = "ExternalCargoUnLoad", number = 1, enabled = true, auto = false,
        params = { zoneId = zones[1].runtimeId, unitIdTransport = -1 },
    }

    local helo = assert(coalition.addGroup(country.id.USA, Group.Category.HELICOPTER, {
        name = setup.name, task = "Transport",
        units = { {
            name = setup.name .. "-1", unitId = setup.transportId,
            type = "CH-47Fbl1", skill = "Excellent",
            x = setup.start.x, y = setup.start.y, alt = 10, alt_type = "BARO",
            speed = 44.444444444444, heading = 4.5727626402251, ropeLength = 15,
            payload = { fuel = 3054.592, flare = 120, chaff = 120, gun = 100, pylons = {} },
        } },
        route = { points = { pickupPoint, dropPoint } },
    }), "Unable to spawn " .. setup.name)
    local unit = assert(helo:getUnit(1), "Helicopter not initialized")
    assert(tonumber(unit:getID()) == setup.transportId, "Restart mission: helicopter ID differs from requested ID")
    env.info(string.format("[task-helicopter-external-cargo] spawned %s cargo=%d transport=%d",
        setup.loadTask, cargoId, setup.transportId))
end

env.info(string.format("[task-helicopter-external-cargo] runtime zone IDs: %d, %d",
    zones[1].runtimeId, zones[2].runtimeId))
