-- Class: avLuaDevice
-- Flight instruments of both front seats from the flight data (get_base_data) and the rotor speed (exterior arg 448,
-- the tail-rotor RPM the EFM reports: 850 = 100 %). Needles and parts: cockpit_gauges.lua (generated with the model);
-- a needle argument -1..1 turns it 360 deg counterclockwise .. clockwise from its modelled pose (rest, a clock angle).
-- Dial scales are clock angles (deg clockwise from 12 o'clock) read from the dial textures. Unlisted needles stay put.
dofile(LockOn_Options.script_path .. "cockpit_gauges.lua")

local dev = GetSelf()
local panel = GetDevice(0)
local data = get_base_data()
local update_time_step = 0.02
make_default_activity(update_time_step)

local MS_TO_KT, M_TO_FT = 1.943844, 3.28084
local TAIL_RPM_100 = 850

-- piecewise-linear lookup in {{value, result}, ...} (ascending values), clamped at the ends
local function lookup(points, v)
    if v <= points[1][1] then return points[1][2] end
    for i = 2, #points do
        local a, b = points[i - 1], points[i]
        if v <= b[1] then return a[2] + (b[2] - a[2]) * (v - a[1]) / (b[1] - a[1]) end
    end
    return points[#points][2]
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- needle to a clock angle (shortest turn from its modelled pose)
local function needle(name, clock)
    local g = cockpit_gauges[name]
    local d = (clock - g.rest) % 360
    if d > 180 then d = d - 360 end
    panel:set_argument_value(g.arg, d / 360)
end

-- other parts: degrees within their range (+ = clockwise as the crew sees it; pitch: + = ball turns nose up)
local function part(name, deg)
    local g = cockpit_gauges[name]
    panel:set_argument_value(g.arg, clamp(deg / g.range, -1, 1))
end

local ASI = { { 0, -15 }, { 10, 3 }, { 20, 25 }, { 40, 92 }, { 60, 140 }, { 80, 190 }, { 100, 240 }, { 120, 278 },
    { 140, 318 }, { 150, 335 } }                                     -- knots -> clock deg
-- Engine and system dials (value -> clock deg), read from the dial textures
local GGT = { { 0, 5 }, { 100, 275 } }                               -- gas generator %
local T5 = { { 0, 220 }, { 10, 505 } }                               -- engine temperature, deg C x 100
local FUEL_FLOW = { { 0, 120 }, { 5, 150 }, { 10, 215 }, { 15, 255 }, { 20, 295 }, { 25, 340 }, { 30, 375 },
    { 35, 405 }, { 40, 440 } }                                       -- lb/h x 100
local PRESS_RATIO = { { 0, 120 }, { 1.5, 240 }, { 2.0, 320 }, { 2.5, 400 } }
local TORQUE = { { 0, 115 }, { 10, 145 }, { 20, 165 }, { 30, 190 }, { 40, 215 }, { 50, 240 }, { 60, 262 },
    { 70, 285 }, { 80, 305 }, { 90, 325 }, { 100, 355 }, { 110, 380 }, { 120, 405 }, { 130, 425 } } -- percent
local OIL_TEMP = { { -50, 120 }, { 0, 180 }, { 50, 245 }, { 100, 310 }, { 150, 370 } }           -- deg C
local OIL_PRESS = { { 0, 75 }, { 2, 140 }, { 4, 200 }, { 6, 260 }, { 8, 315 }, { 10, 370 } }    -- psi x 10
local XMSN_PRESS = { { 0, 92 }, { 5, 150 }, { 10, 215 }, { 15, 270 }, { 20, 330 }, { 25, 390 } } -- psi x 10
local HYD_PRESS = { { 0, 75 }, { 1, 150 }, { 2, 210 }, { 3, 270 }, { 4, 330 }, { 5, 390 } }     -- psi x 1000
local FUEL_QTY = { { 0, 205 }, { 30, 481 } }                         -- lb x 100
local KG_TO_LB, TANK_LB = 2.20462, 3000                              -- forward and aft tank capacity (guess)
local ARG_ENGINE, ARG_POWER = 1020, 1021                             -- written by the EFM (aircraft.cpp)
local oil_temp = 15                                                  -- deg C, warms up while running

function update()
    local kt = data.getIndicatedAirSpeed() * MS_TO_KT
    local ft = data.getBarometricAltitude() * M_TO_FT
    local vv = data.getVerticalVelocity()                            -- m/s
    local pitch, roll = math.deg(data.getPitch()), math.deg(data.getRoll())
    local hdg = math.deg(data.getMagneticHeading())                  -- clockwise
    local yaw_rate = math.deg(data.getRateOfYaw())                   -- deg/s
    local slide = math.deg(data.getAngleOfSlide())
    local rotor = get_aircraft_draw_argument_value(448) / TAIL_RPM_100 * 100

    for _, n in ipairs({ "needle", "needle.001" }) do needle(n, lookup(ASI, kt)) end
    -- vertical speed: 0 at 9 o'clock, 9 deg per 100 ft/min, +-2000 ft/min at 3 o'clock
    for _, n in ipairs({ "needle.026", "needle.027" }) do needle(n, 270 + 9 * clamp(vv * 196.85 / 100, -20, 20)) end
    for _, sfx in ipairs({ "", ".001" }) do
        needle("needle100" .. sfx, (ft % 1000) / 1000 * 360)
        needle("needle1000" .. sfx, (ft % 10000) / 10000 * 360)
        needle("needle10000" .. sfx, (ft % 100000) / 100000 * 360)
        -- rotor (inner, short needle) and engine (outer) percent: 0 at 25 deg, 25 deg per 10 %
        needle("needle-p" .. sfx, 25 + 2.5 * clamp(rotor, 0, 140))
        needle("needle-c" .. sfx, 25 + 2.5 * clamp(rotor, 0, 140))
    end
    -- turn needle: 13 deg per deg/s (the 4-minute-turn mark at 1.5 deg/s); slip ball
    needle("needle.023", clamp(-yaw_rate * 13, -40, 40))
    needle("needle.024", clamp(-yaw_rate * 13, -40, 40))
    part("ball", clamp(-slide * 2, -30, 30))
    part("ball.001", clamp(-slide * 2, -30, 30))
    -- attitude balls, compass and RMI cards
    for _, b in ipairs({ "Ball", "AttitudeBall" }) do
        part(b .. "_roll", roll)
        part(b .. "_pitch", pitch)
    end
    for _, card in ipairs({ "face.002", "face.011", "face.012" }) do part(card, -hdg) end

    -- Engines (both alike): speed 0 off, 0.6 idle .. 1; power share of the installed power
    local engine = get_aircraft_draw_argument_value(ARG_ENGINE)
    local power = clamp(get_aircraft_draw_argument_value(ARG_POWER), 0, 1.3)
    local running = engine > 0.05
    oil_temp = oil_temp + ((running and 70 or 15) - oil_temp) * update_time_step / 120
    local turning = clamp(rotor / 100, 0, 1)                         -- transmission-driven pumps
    for _, n in ipairs({ "needle.012", "needle.013" }) do needle(n, lookup(GGT, engine * 100)) end
    for _, n in ipairs({ "needle.008", "needle.009" }) do needle(n, lookup(T5, running and 3.5 + 3 * power or 0.15)) end
    for _, n in ipairs({ "needle.010", "needle.011" }) do needle(n, lookup(FUEL_FLOW, running and 4 + 12 * power or 0)) end
    for _, n in ipairs({ "needle1.002", "needle1.003" }) do
        needle(n, lookup(PRESS_RATIO, running and 1.5 + 0.8 * (engine - 0.6) / 0.4 or 0))
    end
    for _, n in ipairs({ "needle.002", "needle.003" }) do needle(n, lookup(TORQUE, power * 100)) end
    for _, n in ipairs({ "needle.019", "needle.020", "needle.022" }) do needle(n, lookup(OIL_TEMP, oil_temp)) end
    for _, n in ipairs({ "needle.017", "needle.018" }) do needle(n, lookup(OIL_PRESS, running and 6 * engine / 0.8 or 0)) end
    for _, n in ipairs({ "needle.021", "needle.030" }) do needle(n, lookup(XMSN_PRESS, 15 * turning)) end
    for _, n in ipairs({ "needle.014", "needle.015" }) do needle(n, lookup(HYD_PRESS, 3 * turning)) end
    needle("needle.016", lookup(XMSN_PRESS, 15 * turning))          -- hydraulic utility
    -- fuel: forward and aft tanks full first, the rest in the auxiliary tank
    local lb = data.getTotalFuelWeight() * KG_TO_LB
    local fwd = math.min(lb / 2, TANK_LB)
    needle("needle.005", lookup(FUEL_QTY, fwd / 100))
    needle("needle.006", lookup(FUEL_QTY, fwd / 100))
    needle("needle.007", lookup(FUEL_QTY, math.max(0, lb - 2 * fwd) / 100))
end

need_to_be_closed = false
