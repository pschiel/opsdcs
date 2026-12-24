-- Class: avLuaDevice
-- Auto cruise while AUTO is the drive mode (KITT_DRIVE_MODE 1, Drive.lua), with power:
--   In the air: with the flying mode on (KITT_AIR_MODE, Wings.lua) and higher than ENGAGE_AGL above the ground, it
--   flies KITT. Without a route it holds the heading, altitude and speed it had when it took over; with a route
--   (KITT_ROUTE_ACTIVE, Displays/Moving_Map/route.lua) it turns to the target and flies CRUISE_SPEED, at the altitude
--   it took over at. It lets go below RELEASE_AGL, without the flying mode, the power or AUTO.
--   On the ground: with a route, the flying mode off and the engine running, it drives along the route; it moves the
--   gear lever to D itself (Gear_Selector.lua; from R only at standstill)
--   (Displays/Moving_Map/guidance.lua: KITT_GUIDANCE_AIM_*, _SPEED_LIMIT): it steers at the aim point ahead on the
--   route (pure pursuit) and drives at most GROUND_SPEED, slower where the guidance's limit for curves and the stop at
--   the end is lower. It brakes to a stop at the target and lets go (AUTO stays; it drives again for a new target);
--   it also lets go when the route ends or a condition is gone. With gas but not moving for STUCK_TIME (against a wall)
--   it stops and brakes until it is engaged again.
-- The EFM takes its inputs instead of the driver's (EFM/src/aircraft.cpp): KITT_CRUISE_ACTIVE 1 (air):
-- KITT_CRUISE_PITCH, _ROLL (-1..1) and _GAS (0..1); KITT_CRUISE_ACTIVE 2 (ground): KITT_CRUISE_STEER (-1..1), _GAS and
-- _BRAKE (0..1).
-- Air control: heading error -> bank -> roll input; altitude error -> climb rate -> pitch -> pitch input; speed -> gas.
-- The pitch, the pitch input and the gas have integrators (holding level needs a steady input), which start from the
-- state at the take-over.
-- Tuning: KITT_CRUISE_<NAME> (SETTINGS), live from the Export environment, e.g. get_param_handle("KITT_CRUISE_ROLL_P")
-- :set(4). While it flies or drives, the debug page (SYST) shows targets and values (KITT_DEBUG_1 to _6).
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local MPH = 0.44704 -- m/s
local G = 9.81
local TICK = 0.02   -- s
local ENGAGE_AGL, RELEASE_AGL = 10, 3 -- m above the ground: flying
local LEVER_D = 0       -- argument of the gear lever in D (Gear_Selector.lua)
local SHIFT_RETRY = 1.0 -- s: the lever moves; asked again after this if it is not in D yet
local STANDING = 1.0    -- mph: below, it may also shift out of R
-- The EFM's steering (EFM/src/fm/chassis.cpp): wheelbase, full angle, and how it narrows with speed
-- (KITT_EFM_STEER_SPEED, _STEER_GRIP, efm_settings.lua)
local WHEELBASE = 1.1768 + 1.3882 -- m
local STEER_ANGLE = math.rad(35)
local STEER_MIN = math.rad(0.5)

-- Parameter KITT_CRUISE_<name>: start value
local SETTINGS = {
    -- Air
    CRUISE_SPEED = 270,  -- mph with a route
    HEADING_GAIN = 1.5,  -- degrees of bank per degree of heading error ...
    BANK_MAX = 30,       -- ... up to this many degrees
    ROLL_P = 3.0,        -- roll input per radian of bank error
    ROLL_D = 0.8,        -- roll input per rad/s of roll rate (damping)
    ALTITUDE_GAIN = 0.1, -- m/s of climb per metre of altitude error ...
    CLIMB_MAX = 10,      -- ... up to this many m/s
    CLIMB_P = 0.02,      -- radians of pitch per m/s of climb error, on top of ...
    CLIMB_I = 0.005,     -- ... the pitch that holds the climb: grows by this x the climb error per second
    PITCH_MAX = 20,      -- degrees of pitch either way
    PITCH_P = 3.0,       -- pitch input per radian of pitch error, on top of ...
    PITCH_I = 1.0,       -- ... the input that holds the pitch: grows by this x the pitch error per second
    PITCH_D = 1.0,       -- pitch input per rad/s of pitch rate (damping)
    SPEED_P = 0.05,      -- gas per m/s of speed error, on top of ...
    SPEED_I = 0.01,      -- ... the gas that holds the speed: grows by this x the speed error per second
    -- Ground
    GROUND_SPEED = 55,   -- mph at most
    STEER_GAIN = 1.0,    -- x the steering angle pure pursuit asks for
    GAS_P = 0.08,        -- gas per m/s of speed error, on top of ...
    GAS_I = 0.03,        -- ... the gas that holds the speed: grows by this x the speed error per second
    BRAKE_START = 2.5,   -- m/s too fast: brakes from here on ...
    BRAKE_P = 0.15,      -- ... with this per m/s
    STUCK_TIME = 3,      -- s with gas but slower than STUCK_SPEED: stuck, it stops (against a wall)
    STUCK_SPEED = 2,     -- mph
}

local handles = {}
for name, start in pairs(SETTINGS) do
    handles[name] = get_param_handle("KITT_CRUISE_" .. name)
    handles[name]:set(start)
end
local function setting(name) return handles[name]:get() end

local base_data = get_base_data()
local out = { active = get_param_handle("KITT_CRUISE_ACTIVE"), pitch = get_param_handle("KITT_CRUISE_PITCH"),
    roll = get_param_handle("KITT_CRUISE_ROLL"), gas = get_param_handle("KITT_CRUISE_GAS"),
    steer = get_param_handle("KITT_CRUISE_STEER"), brake = get_param_handle("KITT_CRUISE_BRAKE") }
out.active:set(0)
local drive_mode = get_param_handle("KITT_DRIVE_MODE")   -- Drive.lua: 1 = AUTO
local air_mode = get_param_handle("KITT_AIR_MODE")       -- Wings.lua
local driver_gas = get_param_handle("KITT_GAS")          -- EFM: the gas at the take-over
local engine_rpm = get_param_handle("KITT_ENGINE_RPM")   -- EFM
local gear = get_param_handle("KITT_GEAR")               -- Gear_Selector.lua: -1 = R, 1 = D
local speed_mph = get_param_handle("KITT_SPEED_MPH")     -- EFM
local shift_asked = nil -- model time when it moved the lever to D, nil = not yet
local steer_speed = get_param_handle("KITT_EFM_STEER_SPEED")
local steer_grip = get_param_handle("KITT_EFM_STEER_GRIP")
local route = { active = get_param_handle("KITT_ROUTE_ACTIVE"), north = get_param_handle("KITT_ROUTE_TARGET_NORTH"),
    east = get_param_handle("KITT_ROUTE_TARGET_EAST") }
local guidance = { active = get_param_handle("KITT_GUIDANCE_ACTIVE"),
    aim_north = get_param_handle("KITT_GUIDANCE_AIM_NORTH"), aim_east = get_param_handle("KITT_GUIDANCE_AIM_EAST"),
    limit = get_param_handle("KITT_GUIDANCE_SPEED_LIMIT"),
    off = get_param_handle("KITT_GUIDANCE_OFF") }
local debug = {}
for i = 1, 6 do debug[i] = get_param_handle("KITT_DEBUG_" .. i) end

local power = false
local active = nil         -- "air", "ground" or nil
local hold = {}            -- air: heading (degrees true), altitude (m), speed (m/s) to hold
local pitch_hold = 0       -- rad: the pitch that holds the climb (integrator)
local input_hold = 0       -- the pitch input that holds the pitch (integrator)
local gas_hold = 0         -- the gas that holds the speed (integrator)
local stuck_since = nil    -- ground: model time since it pushes without moving
local stuck = false        -- ground: stuck, it brakes until it is engaged again (NORM, then AUTO)
local done_target = nil    -- ground: the target it arrived at (north, east); it drives again only for another one
local last_time = get_model_time()

local function wrap(degrees) return (degrees + 180) % 360 - 180 end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
-- True heading, clockwise (getHeading runs counter-clockwise)
local function true_heading() return (360 - math.deg(base_data.getHeading())) % 360 end

local function engage(mode)
    active = mode
    stuck, stuck_since = false, nil
    gas_hold = tools.read(driver_gas, 0, 1)
    if mode == "air" then
        hold = { heading = true_heading(), altitude = base_data.getBarometricAltitude(),
            speed = base_data.getTrueAirSpeed() }
        pitch_hold, input_hold = base_data.getPitch(), 0
        log.write("KITT.Cruise", log.INFO, string.format("on (air): heading %.0f, altitude %.0f m, speed %.0f mph",
            hold.heading, hold.altitude, hold.speed / MPH))
    else
        log.write("KITT.Cruise", log.INFO, "on (ground): following the route")
    end
end

local function release(reason)
    log.write("KITT.Cruise", log.INFO, "off (" .. tostring(active) .. "): " .. reason)
    active = nil
    out.active:set(0)
    debug[1]:set("CRUISE OFF")
    for i = 2, #debug do debug[i]:set(" ") end
end

function SetCommand(command, value)
    if command == device_commands.POWER then power = value > 0 end
end

local function fly(dt, agl)
    -- Targets: with a route the bearing to its target and the cruise speed, else what it took over
    local heading = true_heading()
    local target_heading, target_speed, mode = hold.heading, hold.speed, "HOLD"
    if tools.is_on(route.active) then
        local x, _, z = base_data.getSelfCoordinates()
        target_heading = math.deg(math.atan2(route.east:get() - z, route.north:get() - x)) % 360
        target_speed, mode = setting("CRUISE_SPEED") * MPH, "ROUTE"
    end

    -- Heading -> bank -> roll input
    local bank_max = math.rad(setting("BANK_MAX"))
    local target_bank = clamp(math.rad(setting("HEADING_GAIN") * wrap(target_heading - heading)), -bank_max, bank_max)
    local bank = base_data.getRoll()
    local roll = clamp(setting("ROLL_P") * (target_bank - bank) - setting("ROLL_D") * base_data.getRateOfRoll(), -1, 1)

    -- Altitude -> climb -> pitch -> pitch input
    local altitude, climb = base_data.getBarometricAltitude(), base_data.getVerticalVelocity()
    local target_climb = clamp(setting("ALTITUDE_GAIN") * (hold.altitude - altitude), -setting("CLIMB_MAX"),
        setting("CLIMB_MAX"))
    local pitch_max = math.rad(setting("PITCH_MAX"))
    pitch_hold = clamp(pitch_hold + setting("CLIMB_I") * (target_climb - climb) * dt, -pitch_max, pitch_max)
    local target_pitch = clamp(pitch_hold + setting("CLIMB_P") * (target_climb - climb), -pitch_max, pitch_max)
    local pitch_error = target_pitch - base_data.getPitch()
    input_hold = clamp(input_hold + setting("PITCH_I") * pitch_error * dt, -1, 1)
    local pitch_input = clamp(input_hold + setting("PITCH_P") * pitch_error
        - setting("PITCH_D") * base_data.getRateOfPitch(), -1, 1)

    -- Speed -> gas
    local speed = base_data.getTrueAirSpeed()
    gas_hold = clamp(gas_hold + setting("SPEED_I") * (target_speed - speed) * dt, 0, 1)
    local gas = clamp(gas_hold + setting("SPEED_P") * (target_speed - speed), 0, 1)

    out.roll:set(roll)
    out.pitch:set(pitch_input)
    out.gas:set(gas)
    out.active:set(1)

    debug[1]:set(string.format("CRUISE %s AGL %.0f", mode, agl))
    debug[2]:set(string.format("HDG %.0f>%.0f BANK %.0f>%.0f", heading, target_heading, math.deg(bank),
        math.deg(target_bank)))
    debug[3]:set(string.format("ROLL IN %.2f", roll))
    debug[4]:set(string.format("ALT %.0f>%.0f VS %.1f>%.1f", altitude, hold.altitude, climb, target_climb))
    debug[5]:set(string.format("PITCH %.1f>%.1f IN %.2f", math.deg(base_data.getPitch()), math.deg(target_pitch),
        pitch_input))
    debug[6]:set(string.format("SPD %.0f>%.0f GAS %.2f", speed / MPH, target_speed / MPH, gas))
end

-- The steering angle the EFM gives at full steering at this speed (chassis.cpp, without the extra for countersteer)
local function steer_limit(speed)
    local vs = steer_speed:get()
    local ratio = vs > 0 and speed / vs or 0
    local limit = STEER_ANGLE / (1 + ratio * ratio)
    local grip = steer_grip:get()
    if grip > 0 and speed * speed > 1 then
        limit = math.min(limit, math.max(STEER_MIN, grip * G * WHEELBASE / speed ^ 2))
    end
    return limit
end

local function drive(dt)
    local x, _, z = base_data.getSelfCoordinates()
    local vx, _, vz = base_data.getSelfVelocity()
    local speed = math.sqrt(vx * vx + vz * vz)
    local heading = true_heading()

    -- Steering: pure pursuit to the aim point (the arc through it), as part of the steering the EFM allows now
    local dx, dz = guidance.aim_north:get() - x, guidance.aim_east:get() - z
    local distance = math.max(1, math.sqrt(dx * dx + dz * dz))
    local alpha = math.rad(wrap(math.deg(math.atan2(dz, dx)) - heading))
    local wheel = math.atan(WHEELBASE * 2 * math.sin(alpha) / distance)
    if math.abs(alpha) > math.pi / 2 then wheel = alpha > 0 and STEER_ANGLE or -STEER_ANGLE end -- behind: full lock
    local steer = clamp(setting("STEER_GAIN") * wheel / steer_limit(speed), -1, 1)

    -- Speed: the lower of GROUND_SPEED and the guidance's limit; 0 when arrived
    -- Stuck: gas, but not moving, for STUCK_TIME: stop and brake
    local now = get_model_time()
    if out.gas:get() > 0.3 and speed < setting("STUCK_SPEED") * MPH then
        stuck_since = stuck_since or now
        if not stuck and now - stuck_since >= setting("STUCK_TIME") then
            stuck = true
            log.write("KITT.Cruise", log.INFO, "stuck: stopped")
        end
    else
        stuck_since = nil
    end
    local at_target = math.floor(tools.read(guidance.active, 0, 2) + 0.5) == 2
    -- Arrived and standing: this route is done (AUTO stays; the EFM holds the car at standstill)
    if at_target and speed < 0.5 then
        done_target = { route.north:get(), route.east:get() }
        release("arrived")
        return
    end
    local arrived = stuck or at_target
    local target = arrived and 0 or math.min(setting("GROUND_SPEED") * MPH, guidance.limit:get())
    local err = target - speed
    local gas, brake = 0, 0
    if target < 0.5 and speed < 0.5 then
        brake, gas_hold = 1, 0 -- stopped: hold it
    elseif err < -setting("BRAKE_START") then
        brake = clamp(setting("BRAKE_P") * (-err - setting("BRAKE_START")), 0, 1)
        gas_hold = math.max(0, gas_hold - setting("GAS_I") * dt)
    else
        gas = clamp(gas_hold + setting("GAS_P") * err, 0, 1)
        -- The gas that holds the speed grows only while the gas is not at its limit (no wind-up while accelerating)
        if (gas < 1 or err < 0) and (gas > 0 or err > 0) then
            gas_hold = clamp(gas_hold + setting("GAS_I") * err * dt, 0, 1)
        end
    end

    out.steer:set(steer)
    out.gas:set(gas)
    out.brake:set(brake)
    out.active:set(2)

    debug[1]:set(string.format("CRUISE GROUND%s OFF %.1fM", stuck and " STUCK" or "", guidance.off:get()))
    debug[2]:set(string.format("AIM %.0fM ALPHA %.0f", distance, math.deg(alpha)))
    debug[3]:set(string.format("WHEEL %.1f LIMIT %.1f STEER %.2f", math.deg(wheel), math.deg(steer_limit(speed)),
        steer))
    debug[4]:set(string.format("SPD %.0f>%.0f LIMIT %.0f", speed / MPH, target / MPH, guidance.limit:get() / MPH))
    debug[5]:set(string.format("GAS %.2f BRAKE %.2f", gas, brake))
    debug[6]:set(" ")
end

make_default_activity(TICK)

function update()
    local now = get_model_time()
    local dt = clamp(now - last_time, 0.001, 0.1)
    last_time = now
    local agl = base_data.getRadarAltitude()
    local auto = power and math.floor(tools.read(drive_mode, 0, 3) + 0.5) == 1
    local flying = tools.is_on(air_mode)
    local air_ok = auto and flying
    local new_target = not done_target or done_target[1] ~= route.north:get() or done_target[2] ~= route.east:get()
    local ground_ready = auto and not flying and tools.is_on(route.active) and new_target
        and tools.read(engine_rpm, 0, math.huge) > 0
    local gear_now = math.floor(tools.read(gear, -1, 3) + 0.5)
    local ground_ok = ground_ready and gear_now == 1
    -- Ready but not in D: the lever to D (out of R only at standstill), once per SHIFT_RETRY
    if ground_ready and gear_now ~= 1 and not active and (gear_now ~= -1 or tools.read(speed_mph, 0, 1000) < STANDING)
        and (not shift_asked or now - shift_asked >= SHIFT_RETRY) then
        shift_asked = now
        local selector = GetDevice(devices.GEAR_SELECTOR)
        if selector then selector:performClickableAction(device_commands.GEAR_SELECTOR.GEAR, LEVER_D, true) end
        log.write("KITT.Cruise", log.INFO, "gear to D")
    end

    if active == "air" and (not air_ok or agl < RELEASE_AGL) then
        release(not air_ok and "AUTO, flying mode or power" or "near the ground")
    elseif active == "ground" and not ground_ok then
        release("AUTO, route, engine, gear, flying mode or power")
    end
    if not active then
        if air_ok and agl > ENGAGE_AGL then
            engage("air")
        elseif ground_ok then
            engage("ground")
        else
            return
        end
    end
    if active == "air" then fly(dt, agl) else drive(dt) end
end
