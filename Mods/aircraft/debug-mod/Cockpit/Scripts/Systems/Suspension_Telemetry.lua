-- Class: avLuaDevice
-- Cockpit-local suspension telemetry: Saved Games/DCS/Logs/<type>-suspension-<time>.csv
-- every sample_interval of model time, opened when the cockpit is created. No Export.lua needed.
-- Runs in the local player's cockpit only. Per-contact forces come from the EFM's
-- debug-mod-efm-forces-<time>.csv (EFM/src/aircraft.cpp).
local sample_interval = 0.02 -- model seconds
local strut_travel = 0.35 -- FM/config.lua travel: arg_amortizer 1 = 0.35 m
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local steering_arg = arguments.EXTERIOR.NOSE_STEERING
-- Exterior gear arguments (arguments.EXTERIOR.GEAR): extension, strut, rotation
local gear = arguments.EXTERIOR.GEAR
local wheels = {
    { name = "N", extension = gear.NOSE.EXTENSION, strut = gear.NOSE.STRUT, rotation = gear.NOSE.ROTATION },
    { name = "L", extension = gear.LEFT.EXTENSION, strut = gear.LEFT.STRUT, rotation = gear.LEFT.ROTATION },
    { name = "R", extension = gear.RIGHT.EXTENSION, strut = gear.RIGHT.STRUT, rotation = gear.RIGHT.ROTATION },
}
local type_id = get_aircraft_type()

local sensors
local csv
local rows = 0
local next_sample = 0
local failed = false

local function number(value)
    if type(value) == "number" then return string.format("%.6f", value) end
    if type(value) == "boolean" then return value and "1" or "0" end
    return ""
end

local columns = {
    "model_time_s", "position_y_m", "radar_altitude_m", "pitch_rad", "roll_rad",
    "aoa", "ias_mps", "tas", "velocity_x", "velocity_y", "velocity_z",
    "vertical_velocity", "accel_vertical", "accel_horizontal", "accel_lateral",
    "gear_handle", "wow_nose", "wow_left", "wow_right",
    "stick_pitch", "stick_roll", "rudder", "throttle_left", "throttle_right",
    "rpm_left", "rpm_right", "fuel_weight", "steering_arg",
}
for _, wheel in ipairs(wheels) do
    columns[#columns + 1] = wheel.name .. "_extension_arg"
    columns[#columns + 1] = wheel.name .. "_strut_arg"
    columns[#columns + 1] = wheel.name .. "_compression_m"
    columns[#columns + 1] = wheel.name .. "_rotation_arg"
end

function post_initialize()
    sensors = get_base_data()
    local path = lfs.writedir() .. "Logs/" .. type_id .. "-suspension-" .. os.date("%Y%m%d-%H%M%S") .. ".csv"
    csv = io.open(path, "w")
    if not csv then
        failed = true
        log.write("debug-mod", log.ERROR, "Cannot open suspension telemetry: " .. path)
        return
    end
    csv:write(table.concat(columns, ","), "\n")
    csv:flush()
    log.write("debug-mod", log.INFO, "Suspension telemetry: " .. path)
end

local function sample(time)
    local px, py = sensors.getSelfCoordinates()
    if type(px) == "table" then py = px.y or px[2] end
    local vx, vy, vz = sensors.getSelfVelocity()
    if type(vx) == "table" then vx, vy, vz = vx.x or vx[1], vx.y or vx[2], vx.z or vx[3] end
    local row = {}
    local function add(value) row[#row + 1] = number(value) end

    add(time)
    add(py)
    add(sensors.getRadarAltitude())
    add(sensors.getPitch())
    add(sensors.getRoll())
    add(sensors.getAngleOfAttack())
    add(sensors.getIndicatedAirSpeed())
    add(sensors.getTrueAirSpeed())
    add(vx)
    add(vy)
    add(vz)
    add(sensors.getVerticalVelocity())
    add(sensors.getVerticalAcceleration())
    add(sensors.getHorizontalAcceleration())
    add(sensors.getLateralAcceleration())
    add(sensors.getLandingGearHandlePos())
    add(sensors.getWOW_NoseLandingGear())
    add(sensors.getWOW_LeftMainLandingGear())
    add(sensors.getWOW_RightMainLandingGear())
    add(sensors.getStickPitchPosition())
    add(sensors.getStickRollPosition())
    add(sensors.getRudderPosition())
    add(sensors.getThrottleLeftPosition())
    add(sensors.getThrottleRightPosition())
    add(sensors.getEngineLeftRPM())
    add(sensors.getEngineRightRPM())
    add(sensors.getTotalFuelWeight())
    add(get_aircraft_draw_argument_value(steering_arg))

    for _, wheel in ipairs(wheels) do
        add(get_aircraft_draw_argument_value(wheel.extension))
        local arg = get_aircraft_draw_argument_value(wheel.strut)
        add(arg)
        add(type(arg) == "number" and arg * strut_travel or nil)
        add(get_aircraft_draw_argument_value(wheel.rotation))
    end
    csv:write(table.concat(row, ","), "\n")
    rows = rows + 1
    if rows % 10 == 0 then csv:flush() end
end

-- MFD page SUSPENSION (Displays/MFD/MFD_helpers.lua mfd.text_page), every 0.2 model seconds.
local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
local page = text.page("DEBUG_MOD_SUSPENSION")
local next_page = 0
local page_failed = false
local function yes_no(value)
    if type(value) == "boolean" then return value and "YES" or "NO" end
    return (tonumber(value) or 0) > 0.5 and "YES" or "NO"
end
local function update_page()
    local wow = {
        N = sensors.getWOW_NoseLandingGear(),
        L = sensors.getWOW_LeftMainLandingGear(),
        R = sensors.getWOW_RightMainLandingGear(),
    }
    local row = "%-3s %-4s %-7s %-4s %s" -- wheel, extension arg, compression m, weight on wheel, rotation arg
    local lines = { string.format(row, "WHL", "EXT", "COMP", "WOW", "ROT") }
    for _, wheel in ipairs(wheels) do
        lines[#lines + 1] = string.format(row, wheel.name,
            string.format("%.2f", get_aircraft_draw_argument_value(wheel.extension)),
            string.format("%.3f", get_aircraft_draw_argument_value(wheel.strut) * strut_travel),
            yes_no(wow[wheel.name]),
            string.format("%.2f", get_aircraft_draw_argument_value(wheel.rotation)))
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = text.row("STEERING", string.format("%.2f", get_aircraft_draw_argument_value(steering_arg)))
    lines[#lines + 1] = text.row("RAD ALT", string.format("%.1f m", sensors.getRadarAltitude()))
    lines[#lines + 1] = text.row("VERT SPEED", string.format("%.1f m/s", sensors.getVerticalVelocity()))
    lines[#lines + 1] = text.row("PITCH/ROLL", string.format("%.1f / %.1f deg",
        math.deg(sensors.getPitch()), math.deg(sensors.getRoll())))
    lines[#lines + 1] = text.row("G", string.format("%.1f", sensors.getVerticalAcceleration()))
    page.set(lines)
end

make_default_activity(sample_interval)

function update()
    local time = get_model_time()
    if sensors and time >= next_page then
        next_page = time + 0.2
        local ok, err = pcall(update_page)
        if not ok and not page_failed then
            page_failed = true
            log.write("debug-mod", log.ERROR, "Suspension page: " .. tostring(err))
        end
    end
    if failed or not csv then return end
    if time < next_sample then return end
    next_sample = time + sample_interval
    local ok, err = pcall(sample, time)
    if not ok then
        failed = true
        csv:close()
        csv = nil
        log.write("debug-mod", log.ERROR, "Suspension telemetry stopped: " .. tostring(err))
    end
end

function release()
    if csv then csv:flush(); csv:close(); csv = nil end
end

need_to_be_closed = false
