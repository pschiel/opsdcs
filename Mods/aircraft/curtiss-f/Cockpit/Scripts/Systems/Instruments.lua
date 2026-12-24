-- Class: avLuaDevice
-- Instruments from the flight data (get_base_data). Needles and parts: cockpit_gauges.lua (generated with the
-- model); a needle argument -1..1 turns it 360 deg counterclockwise .. clockwise from its modelled pose (rest,
-- a clock angle). Dial scales are clock angles (deg clockwise from 12 o'clock) read roughly from the textures;
-- the SPEED dial's units are a guess. Also holds exterior arg 38 at 1: the open cockpit counts as an open canopy.
dofile(LockOn_Options.script_path .. "cockpit_gauges.lua")

local panel = GetDevice(0)
local data = get_base_data()
local update_time_step = 0.02
make_default_activity(update_time_step)

local MS_TO_KMH, MS_TO_FPM = 3.6, 196.85
-- True engine rpm from the EFM (getEngineLeftRPM is scaled for the propeller blur: EFM/src/aircraft.cpp).
local engine_rpm = get_param_handle("CF_ENGINE_RPM")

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

-- rev counter (asi.png, "compte-tours", x100 rpm): rpm -> clock deg
local RPM = { { 0, 0 }, { 400, 0 }, { 600, 55 }, { 800, 100 }, { 1000, 180 }, { 1200, 235 }, { 1400, 275 },
    { 1600, 315 } }
-- speed dial (tach.png, Phylax): km/h -> clock deg; units and scale not verified
local SPEED = { { 0, 0 }, { 160, 360 } }
-- altimeter: the modelled needle pose (cockpit_gauges.ALT.rest) reads about this many deg too far clockwise
-- (1799 m showed ~21.5 instead of 18 on the dial)
local ALT_TRIM = -26

function post_initialize()
    set_aircraft_draw_argument_value(38, 1)
end

function update()
    set_aircraft_draw_argument_value(38, 1)
    local rpm = engine_rpm:get()
    local kmh = data.getIndicatedAirSpeed() * MS_TO_KMH
    local alt = data.getBarometricAltitude()                       -- m
    local fpm = data.getVerticalVelocity() * MS_TO_FPM
    local hdg = math.deg(data.getMagneticHeading())                -- clockwise from north
    local slide = math.deg(data.getAngleOfSlide())

    needle("RPM", lookup(RPM, rpm))
    needle("SPEED", lookup(SPEED, kmh))
    needle("ALT", (alt % 4800) / 4800 * 360 + ALT_TRIM)            -- m x 100, 0..48 per turn
    needle("VSI", 270 + 9 * clamp(fpm / 100, -20, 20))             -- 0 at 9 o'clock, +-20 at 3 o'clock
    panel:set_argument_value(cockpit_gauges.COMPASS.arg, (hdg % 360) / 360) -- card direction to verify
    panel:set_argument_value(cockpit_gauges.BALL.arg, clamp(-slide / 10, -1, 1)) -- placeholder: sideslip
end

need_to_be_closed = false
