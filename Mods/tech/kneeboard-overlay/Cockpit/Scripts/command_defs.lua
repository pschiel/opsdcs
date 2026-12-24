-- Commands of the devices, grouped by the device that gets them.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
device_commands = {
    HOST_ACCESS = {
        TEST = 3001, -- value = number of the call in Host_Access.lua that sent it
    },
}
