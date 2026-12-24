-- "Missions/Empty/Caucasus - Empty.miz": a C-130 loads an ammo pallet at Batumi and unloads at Kobuleti.
-- Task types: ComboTask, Mission, CargoTransportationPlane, CargoUnloadPlane.
-- WP1 is a Turning Point; the transport chooses its own landing and parking spot.

local name = "Task C-130 Internal Cargo"
local cargoName = "Task C-130 Ammo Pallet"
local start = { x = -356069.625, y = 618234.9375 }
local pickup = { x = -356082.94222182, y = 618220.58772396 }
local destination = { x = -317873.52237938, y = 635893.13786125 }
local speed = 138.88888888889
local cargoId = 900022 -- Explicit static group and unit ID for the AI task references.
TaskAirInternalCargoGeneration = (TaskAirInternalCargoGeneration or 0) + 1
local generation = TaskAirInternalCargoGeneration

local oldGroup = Group.getByName(name)
if oldGroup and oldGroup:isExist() then oldGroup:destroy() end
local oldCargo = StaticObject.getByName(cargoName)
if oldCargo and oldCargo:isExist() then oldCargo:destroy() end

local batumi = assert(Airbase.getByName("Batumi"), "Batumi unavailable")
local kobuleti = assert(Airbase.getByName("Kobuleti"), "Kobuleti unavailable")
batumi:autoCapture(false)
batumi:setCoalition(coalition.side.BLUE)
kobuleti:autoCapture(false)
kobuleti:setCoalition(coalition.side.BLUE)

local cargo = assert(coalition.addStaticObject(country.id.USA, {
    name = cargoName, type = "M92_Ammo_Pallet", category = "Cargos",
    shape_name = "M92_Cargo03", canCargo = true, mass = 112,
    x = pickup.x, y = pickup.y, heading = 0,
    groupId = cargoId, unitId = cargoId,
}), "Unable to spawn cargo")
local actualCargoId = assert(tonumber(cargo:getID()), "Cargo ID is not numeric")

local group = assert(coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, {
    name = name, task = "Transport", frequency = 251, modulation = 0,
    units = { {
        name = name .. "-1", type = "C-130", skill = "Veteran",
        x = start.x, y = start.y, alt = 10, alt_type = "BARO",
        speed = speed, heading = 0.43298559408066, parking = 2,
        payload = { fuel = 10415, flare = 60, chaff = 120, gun = 100, pylons = {} },
    } },
    route = { points = { {
        x = start.x, y = start.y, alt = 10, alt_type = "BARO", speed = speed,
        action = "From Parking Area Hot", type = AI.Task.WaypointType.TAKEOFF_PARKING_HOT,
        airdromeId = batumi:getID(),
        task = { id = "ComboTask", params = { tasks = {} } },
    } } },
}), "Unable to spawn C-130")

local function assignRoute()
    local transport = assert(group:getUnit(1), "C-130 not initialized")
    local transportId = transport:getID()
    local route = { points = {
        {
            x = start.x, y = start.y, alt = 10, alt_type = "BARO", speed = speed,
            action = "From Parking Area Hot", type = AI.Task.WaypointType.TAKEOFF_PARKING_HOT,
            airdromeId = batumi:getID(),
            task = { id = "ComboTask", params = { tasks = { {
                id = "CargoTransportationPlane", number = 1, enabled = true, auto = false,
                params = {
                    groupId = actualCargoId, unitId = actualCargoId,
                    unitIdTransport = transportId, x = start.x, y = start.y,
                },
            } } } },
        },
        {
            x = destination.x, y = destination.y, alt = 2000, alt_type = "BARO", speed = speed,
            action = "Turning Point", type = "Turning Point",
            task = { id = "ComboTask", params = { tasks = { {
                id = "CargoUnloadPlane", number = 1, enabled = true, auto = false,
                params = { groupId = actualCargoId, unitId = actualCargoId },
            } } } },
        },
    } }
    group:getController():setTask({ id = "Mission", params = { route = route } })
    env.info(string.format("[task-air-internal-cargo] assigned transport=%d cargo=%d Batumi -> Kobuleti",
        transportId, actualCargoId))
end

local loaded, unloaded = false, false
local deadline = timer.getTime() + 1800
local function monitorCargo()
    if generation ~= TaskAirInternalCargoGeneration then return end
    local ok, err = pcall(function()
        local transport = group:getUnit(1)
        if not transport or not transport:isExist() then return end
        local onBoard = false
        for _, item in pairs(transport:getCargosOnBoard() or {}) do
            if tonumber(item:getID()) == actualCargoId then onBoard = true end
        end
        if onBoard and not loaded then
            loaded = true
            env.info("[task-air-internal-cargo] cargo loaded at t=" .. timer.getTime())
        elseif loaded and not onBoard and not transport:inAir() then
            local p = cargo:getPoint()
            env.info(string.format("[task-air-internal-cargo] cargo unloaded at t=%.1f point=(%.0f, %.0f)",
                timer.getTime(), p.x, p.z))
            unloaded = true
        end
    end)
    if not ok then env.error("[task-air-internal-cargo] monitor: " .. tostring(err)) end
    if generation == TaskAirInternalCargoGeneration and not unloaded and timer.getTime() < deadline then
        return timer.getTime() + 5
    end
end

timer.scheduleFunction(function()
    if generation ~= TaskAirInternalCargoGeneration then return end
    local ok, err = pcall(assignRoute)
    if not ok then env.error("[task-air-internal-cargo] route assignment: " .. tostring(err)) end
end, nil, timer.getTime() + 1)
timer.scheduleFunction(monitorCargo, nil, timer.getTime() + 5)
