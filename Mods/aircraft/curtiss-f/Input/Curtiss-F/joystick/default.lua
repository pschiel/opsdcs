-- Only the shared DCS commands (views, general, communications, kneeboard, ...) plus the Curtiss commands and axes;
-- no FC3 aircraft commands (modes, weapons).
local res = external_profile("Config/Input/Aircrafts/common_joystick_binding.lua")

-- All Curtiss commands, without the default keys of the keyboard. commands.lua runs in this profile's
-- environment: the iCommand constants exist only here, a plain dofile would see them as nil.
local load_commands = assert(loadfile(folder .. "../commands.lua"))
setfenv(load_commands, getfenv(1))
local curtiss = load_commands()
for _, command in ipairs(curtiss) do command.combos = nil end
join(res.keyCommands, curtiss)

-- The EFM gets the axes (commands 2001-2004). Default devices as the stock aircraft profiles.
local FLIGHT = _("Curtiss Flight Control")
join(res.axisCommands, {
    { combos = defaultDeviceAssignmentFor("pitch"), action = iCommandPlanePitch, name = _("Pitch (wheel fore/aft)"), category = FLIGHT },
    { combos = defaultDeviceAssignmentFor("roll"), action = iCommandPlaneRoll, name = _("Roll (wheel turn)"), category = FLIGHT },
    { combos = defaultDeviceAssignmentFor("rudder"), action = iCommandPlaneRudder, name = _("Rudder"), category = FLIGHT },
    { combos = MultiEngineDefaultDeviceAssignmentForThrust(), action = iCommandPlaneThrustCommon, name = _("Throttle"), category = FLIGHT },
})

return res
