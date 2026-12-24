-- Class: avLuaDevice
-- Keys of the trailer ramp: "Trailer ramp - open/close" and "Trailer ramp - automatic on/off" (Input/KITT/commands.lua)
-- count their presses in KITT_RAMP_TOGGLE and KITT_RAMP_AUTO. The ramp itself is the mission script
-- Scripts/kitt-ramp.lua, which reads them through the Export state; without it the keys do nothing.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")

local commands = device_commands.TRAILER_RAMP
local counters = { [commands.TOGGLE] = get_param_handle("KITT_RAMP_TOGGLE"),
    [commands.AUTO] = get_param_handle("KITT_RAMP_AUTO") }
for _, counter in pairs(counters) do counter:set(0) end

function SetCommand(command, value)
    local counter = counters[command]
    if counter and value > 0 then counter:set((tonumber(counter:get()) or 0) + 1) end
end
