-- Class: avLuaDevice
-- Values from the outside world, for the displays and later systems, every frame:
--   KITT_HEADING: magnetic heading in degrees, 0..360
-- The EFM writes KITT_ENGINE_RPM and KITT_SPEED_MPH (the speed of the wheels, as a real speedometer; virtual while the
-- EFM has no forces).
-- The bars of the readings on the dashboard (INLET TEMP to RANGE ESTIMATES), with power: each bar shows its value in
-- its range (BARS); PROPAGATION DELAY, ACCESS, APPROACH WARNING, RADAR WATTS and SENSOR RANGE show fixed cells for now. Their 3 yellow lamps (LAMPS) are all on with power, each lamp
-- separately controllable. During the light test (KITT_LIGHT_TEST) Electrics.lua sets them. Ideas for the values:
-- README.md.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local STRESS_PER_G = 150 -- HYD SYST STRESS: psi per g of vertical acceleration (1 g at rest = the middle)
local STRESS_TIME = 0.3  -- s: the stress follows the acceleration

local sensors = get_base_data()
local heading = get_param_handle("KITT_HEADING")
local light_test = get_param_handle("KITT_LIGHT_TEST") -- Electrics.lua

-- A value from a parameter
local function parameter(name)
    local handle = get_param_handle(name)
    return function() return tonumber(handle:get()) or 0 end
end

-- A fixed value: count of the 24 cells of a bar lit (with min = 0, max = 24); for bars without a source yet
local function cells(count)
    return function() return count end
end

local stress = 0 -- psi, follows the vertical acceleration
-- Each bar with a value: where it comes from and its range as printed (empty at min, full at max). Engine values,
-- fuel and the outside temperature: EFM (aircraft.cpp, readings_simulate).
local BARS = {
    INLET_TEMP = { value = parameter("KITT_OUTSIDE_TEMP"), min = 0, max = 100 },      -- F, the outside air
    MASS_FLOW = { value = parameter("KITT_MASS_FLOW"), min = 50, max = 200 },         -- lb/s
    FUEL_FLOW = { value = parameter("KITT_FUEL_FLOW"), min = 30, max = 200 },         -- gal/h
    FREE_TURBINE = { value = parameter("KITT_FREE_TURBINE"), min = 1000, max = 10000 }, -- rpm, printed in hundreds
    EGT = { value = parameter("KITT_EGT"), min = 500, max = 2000 },                   -- F
    MAIN_OIL_PRESS = { value = parameter("KITT_OIL_PRESSURE"), min = 0, max = 30 },   -- psi
    COMPRESSOR_TEMP = { value = parameter("KITT_COMPRESSOR_TEMP"), min = 100, max = 500 }, -- F
    HYD_SYST_STRESS = { value = function() return stress end, min = 100, max = 200 }, -- psi
    VOLTS_DC = { value = parameter("KITT_POWER_BUS"), min = 0, max = 32 },            -- Electrics.lua: the bus
    CAPACITY_STATUS = { value = parameter("KITT_BATTERY_CHARGE"), min = 0, max = 1 }, -- Electrics.lua: E to FULL
    FUEL_GALLONS = { value = parameter("KITT_FUEL_GALLONS"), min = 0, max = 50 },
    MI_GALLONS = { value = parameter("KITT_MILEAGE"), min = 0, max = 6 },             -- printed in tenths
    RANGE_ESTIMATES = { value = parameter("KITT_RANGE"), min = 0, max = 100 },        -- miles
    -- Fixed until they have a source
    PROPAGATION_DELAY = { value = cells(6), min = 0, max = 24 },
    ACCESS = { value = cells(22), min = 0, max = 24 },
    APPROACH_WARNING = { value = cells(16), min = 0, max = 24 },
    RADAR_WATTS = { value = cells(13), min = 0, max = 24 },
    SENSOR_RANGE = { value = cells(24), min = 0, max = 24 },
}

local power = false
-- [bar name] = { left, middle, right }: true = on (from the driver's left)
local lamps = {}
for name in pairs(arguments.SENSORS.BAR_LAMPS) do lamps[name] = { true, true, true } end

-- The yellow lamps: as in lamps, with power
local function show_lamps()
    for name, argument in pairs(arguments.SENSORS.BAR_LAMPS) do
        tools.set_lamps(argument, power and lamps[name] or {})
    end
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        show_lamps()
        if not power then tools.set(arguments.SENSORS.BARS, 0) end
    end
end

make_default_activity(0.012)

local last_time = get_model_time()

function update()
    local now = get_model_time()
    local dt = now - last_time
    last_time = now
    heading:set(math.deg(sensors.getMagneticHeading()) % 360)
    local target = STRESS_PER_G * sensors.getVerticalAcceleration()
    stress = stress + (target - stress) * (1 - math.exp(-dt / STRESS_TIME))

    if not power or tools.is_on(light_test) then return end
    for name, bar in pairs(BARS) do
        local value = tools.clamp(bar.value(), bar.min, bar.max)
        tools.set(arguments.SENSORS.BARS[name], (value - bar.min) / (bar.max - bar.min))
    end
end
