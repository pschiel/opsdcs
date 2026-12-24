-- Helpers for the devices:
--   local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")
-- The LCD displays: lcd.lua.
local tools = {}

-- Sets an argument in the cockpit and the exterior: kitt.edm has the cockpit too, with the same numbers.
-- argument: a number, or a group of argument_defs.lua (all of them get value).
--   tools.set(arguments.WHEEL.BUTTON_LIGHTS, lights.BUTTON_DIM)
function tools.set(argument, value)
    if type(argument) == "table" then
        for _, each in pairs(argument) do tools.set(each, value) end
        return
    end
    local panel = GetDevice(0)
    if panel then panel:set_argument_value(argument, value) end
    set_aircraft_draw_argument_value(argument, value)
end

function tools.clamp(value, min, max)
    return math.max(min, math.min(max, value))
end

-- Parameter as a number between min and max.
function tools.read(parameter, min, max)
    return tools.clamp(tonumber(parameter:get()) or 0, min, max)
end

function tools.is_on(parameter)
    return tools.read(parameter, 0, 1) >= 0.5
end

-- on: value for on, at least 0.5 (default 1)
function tools.toggle(parameter, on)
    parameter:set(tools.is_on(parameter) and 0 or on or 1)
end

function tools.approach(value, target, step)
    if value < target then return math.min(value + step, target) end
    return math.max(value - step, target)
end

-- Soft start and stop for a value from 0 to 1.
function tools.smooth(value)
    return value * value * (3 - 2 * value)
end

-- A group of 3 lamps (the yellow lamps of a bar, the wheel lamps): which of them are on, from the driver's left. The
-- model shows each combination at its own value: left 1, middle 2, right 4, the sum / 7.
--   tools.set_lamps(arguments.SENSORS.BAR_LAMPS.VOLTS_DC, { true, true, true })
function tools.set_lamps(argument, on)
    local state = (on[1] and 1 or 0) + (on[2] and 2 or 0) + (on[3] and 4 or 0)
    tools.set(argument, state / 7)
end

-- True while a door is open (Doors.lua moves them). Needs argument_defs.lua.
function tools.door_open()
    return get_aircraft_draw_argument_value(arguments.DOORS.DOOR_L) > 0.001
        or get_aircraft_draw_argument_value(arguments.DOORS.DOOR_R) > 0.001
end

return tools
