-- Class: avLuaDevice
-- Booster telemetry for the stream-style overlay (indicator/Telemetry_page.lua). The EFM publishes the engine state
-- through exterior arguments (arguments.EFM); the flight program (Systems/FlightPrograms/) publishes SH_PHASE_ID
-- and SH_PROGRAM_T. This device turns them into overlay params.
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local efm = arguments.EFM
local base = get_base_data()

local phase_id = get_param_handle("SH_PHASE_ID")     -- flight program, 0 = manual
local program_t = get_param_handle("SH_PROGRAM_T")   -- s; negative during the countdown

local speed_kmh = get_param_handle("SH_SPEED_KMH")
local altitude_km = get_param_handle("SH_ALT_KM")
local fuel = get_param_handle("SH_FUEL")
-- SH_ENG_1 .. SH_ENG_33: engine n burning (engines_nozzles entry n), 0/1.
local lit = {}
for n = 1, 33 do lit[n] = get_param_handle("SH_ENG_" .. n) end
local clock = get_param_handle("SH_CLOCK")
-- Right-hand widgets: throttle, thrust (80 MN = 1), gimbal pitch/roll and RCS x/z torque, the last four
-- as (value + 1) / 2.
local throttle_pct = get_param_handle("SH_THROTTLE_PCT")
local thrust_mn = get_param_handle("SH_THRUST_MN")
local gimbal_x = get_param_handle("SH_GIMBAL_X")
local gimbal_y = get_param_handle("SH_GIMBAL_Y")
local rcs_x = get_param_handle("SH_RCS_X")
local rcs_y = get_param_handle("SH_RCS_Y")

local function signed(arg)
    return get_aircraft_draw_argument_value(arg) * 2 - 1
end
-- Mission clock: T- during the countdown after key A (flight program countdown_duration), T+ from ignition.
-- Manual / aborted: hold the last value.
local clock_text = "T+00:00:00"

local function update_clock()
    if (tonumber(phase_id:get()) or 0) > 0 then
        local t = tonumber(program_t:get()) or 0
        local sign, s = "+", math.floor(t + 1e-3)
        if t < 0 then
            sign, s = "-", math.ceil(-t - 1e-3)
        end
        clock_text = string.format("T%s%02d:%02d:%02d", sign, math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
    end
    clock:set(clock_text)
end

local function velocity()
    local x, y, z = base:getSelfVelocity()
    if type(x) == "table" then
        x, y, z = x.x, x.y, x.z
    end
    if x and y and z then
        return math.sqrt(x * x + y * y + z * z)
    end
    return base:getTrueAirSpeed() or 0
end

make_default_activity(0.05)

function post_initialize()
    clock:set("T+00:00:00")
end

function update()
    update_clock()
    throttle_pct:set(get_aircraft_draw_argument_value(efm.THROTTLE) * 100)
    thrust_mn:set(get_aircraft_draw_argument_value(efm.THRUST) * 80)
    -- Stick-style dots: roll / x torque horizontal, pitch / z torque vertical.
    -- Both are vectors limited by a circle (gimbal cone, RCS torque limit):
    -- the ring is the maximum in any direction.
    local function vector(handle_x, handle_y, x, y)
        local r = math.sqrt(x * x + y * y)
        if r > 1 then x, y = x / r, y / r end
        handle_x:set(x)
        handle_y:set(y)
    end
    vector(gimbal_x, gimbal_y, signed(efm.GIMBAL.ROLL), signed(efm.GIMBAL.PITCH))
    vector(rcs_x, rcs_y, signed(efm.RCS.X), signed(efm.RCS.Z))
    speed_kmh:set(velocity() * 3.6)
    altitude_km:set((base:getBarometricAltitude() or 0) / 1000)
    fuel:set(get_aircraft_draw_argument_value(efm.FUEL))
    for n, handle in ipairs(lit) do
        handle:set(get_aircraft_draw_argument_value(efm.ENGINE_LIT + n - 1))
    end
end

need_to_be_closed = false
