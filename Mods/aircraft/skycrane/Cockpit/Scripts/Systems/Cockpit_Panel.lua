-- Class: avLuaDevice
-- Cockpit switches, knobs and levers (cockpit_controls.lua). Puts each control in its rest position (the pose of the
-- source model) at mission start and receives their commands; the controls have no function yet.
dofile(LockOn_Options.script_path .. "cockpit_controls.lua")

local dev = GetSelf()
local panel = GetDevice(0)

for _, c in ipairs(cockpit_controls) do
    dev:listen_command(c.command)
end

function post_initialize()
    for _, c in ipairs(cockpit_controls) do
        panel:set_argument_value(c.arg, c.rest)
    end
end

function SetCommand(command, value)
end

need_to_be_closed = false
