dofile(folder .. "../../../Cockpit/Scripts/devices.lua")
dofile(folder .. "../../../Cockpit/Scripts/command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/common_joystick_binding.lua")

-- All KITT commands, without the default keys of the keyboard
local kitt = dofile(folder .. "../commands.lua")
for _, command in ipairs(kitt) do command.combos = nil end
join(res.keyCommands, kitt)

-- The EFM gets the axes (no cockpit_device_id). Use either the two pedals, or the shared axis (LT/RT of a controller).
-- If the directions are wrong: Axis Tune, Invert.
local DRIVING = _("KITT Driving")
join(res.axisCommands, {
    { action = device_commands.EFM.STEERING_AXIS, name = _("Steering"), category = DRIVING },
    { action = device_commands.EFM.GAS_AXIS, name = _("Gas pedal"), category = DRIVING },
    { action = device_commands.EFM.BRAKE_AXIS, name = _("Brake pedal"), category = DRIVING },
    { action = device_commands.EFM.PEDALS_AXIS, name = _("Gas and brake on one axis (LT/RT)"), category = DRIVING },
    { action = device_commands.EFM.PITCH_AXIS, name = _("Pitch (flying mode, pull = nose up)"), category = DRIVING },
})

return res
