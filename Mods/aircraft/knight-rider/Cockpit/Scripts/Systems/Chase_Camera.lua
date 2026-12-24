-- Class: avLuaDevice
-- Chase camera switch: the key "Chase camera - on/off" (Input/KITT/commands.lua) toggles the cockpit argument
-- ARGUMENT between 0 and 1. The camera itself runs in a hook (Scripts/kitt-cam-chase.lua), which reads it: on
-- switches to the external view (F2) and swings the camera behind the car, off goes back to the cockpit (F1).
-- Off at the mission start.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")

local ARGUMENT = 980 -- not in the models; the same number in Scripts/kitt-cam-chase.lua (SWITCH_ARGUMENT)

local on = false

local function show()
    local panel = GetDevice(0)
    if panel then panel:set_argument_value(ARGUMENT, on and 1 or 0) end
end

function post_initialize()
    show()
end

function SetCommand(command, value)
    if command == device_commands.CHASE_CAMERA.TOGGLE and value > 0 then
        on = not on
        show()
    end
end
