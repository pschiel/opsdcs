-- Only the shared DCS commands (views, general, communications, kneeboard, ...) plus the S-64 commands and axes;
-- no FC3 aircraft commands.
dofile(folder .. "../../../Cockpit/Scripts/devices.lua")
dofile(folder .. "../../../Cockpit/Scripts/command_defs.lua")

local res = external_profile("Config/Input/Aircrafts/common_joystick_binding.lua")

-- All S-64 commands, without the default keys of the keyboard
-- commands.lua runs in this profile's environment: the iCommand constants exist only here, a plain dofile
-- would see them as nil.
local load_commands = assert(loadfile(folder .. "../commands.lua"))
setfenv(load_commands, getfenv(1))
local skycrane = load_commands()
for _, command in ipairs(skycrane) do command.combos = nil end
join(res.keyCommands, skycrane)

-- The EFM gets the axes (commands 2001-2004). Default devices as the stock aircraft profiles.
local FLIGHT = _("S-64 Flight Control")
local thrust = MultiEngineDefaultDeviceAssignmentForThrust()
join(res.axisCommands, {
    { combos = defaultDeviceAssignmentFor("pitch"), action = iCommandPlanePitch, name = _("Cyclic pitch"), category = FLIGHT },
    { combos = defaultDeviceAssignmentFor("roll"), action = iCommandPlaneRoll, name = _("Cyclic roll"), category = FLIGHT },
    { combos = defaultDeviceAssignmentFor("rudder"), action = iCommandPlaneRudder, name = _("Pedals"), category = FLIGHT },
    { combos = thrust, action = iCommandPlaneThrustCommon, name = _("Collective"), category = FLIGHT },
})

return res
