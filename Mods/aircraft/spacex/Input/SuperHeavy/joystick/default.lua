local cockpit = folder .. "../../../Cockpit/Scripts/"
dofile(cockpit .. "devices.lua")
dofile(cockpit .. "command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/base_joystick_binding.lua")

local ring_commands = { [iCommandEnginesStart] = true, [iCommandLeftEngineStart] = true, [iCommandRightEngineStart] = true }
local kept = {}
for _, entry in ipairs(res.keyCommands) do
    if not ring_commands[entry.down] then kept[#kept + 1] = entry end
end
res.keyCommands = kept

join(res.keyCommands, {
    { down = iCommandPlaneAutopilot, name = _("Ascent program - engage/abort"), category = _("Autopilot") },
    { down = iCommandLeftEngineStart, name = _("Engines - centre 3 toggle"), category = _("Engines") },
    { down = iCommandRightEngineStart, name = _("Engines - inner ring 10 toggle"), category = _("Engines") },
    { down = iCommandEnginesStart, name = _("Engines - outer ring 20 toggle"), category = _("Engines") },
    { down = device_commands.STAGING.SEPARATE, value_down = 1, cockpit_device_id = devices.STAGING, name = _("Ship separation"), category = _("Engines") },
})

return res
