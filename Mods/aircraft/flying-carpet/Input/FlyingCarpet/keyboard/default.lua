local cockpit = folder .. "../../../Cockpit/Scripts/"
dofile(cockpit .. "devices.lua")
dofile(cockpit .. "command_defs.lua")
local efm, atari = device_commands.EFM, device_commands.ATARI

local res = external_profile("Config/Input/Aircrafts/base_keyboard_binding.lua")

for index, command in ipairs(res.keyCommands) do
	if command.down == iCommandPlaneFire and command.up == iCommandPlaneFireOff then
		command.combos = { { key = "Space" } }
		command.name = _("Machine Gun Fire")
	end
end

join(res.keyCommands, {
	{ combos = { { key = "\\" } }, down = iCommandToggleCommandMenu, name = _("Communication menu"), category = _("Communications") },
	{ combos = { { key = "\\", reformers = { "LShift" } } }, down = ICommandSwitchDialog, name = _("Switch dialog"), category = _("Communications") },
	{ combos = { { key = "\\", reformers = { "LCtrl" } } }, down = ICommandSwitchToCommonDialog, name = _("Switch to main menu"), category = _("Communications") },
	{ combos = { { key = "N", reformers = { "LCtrl" } } }, down = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, up = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, name = _("Nose Wheel Steering"), category = _("Systems") },
	-- Carrier: the launch bar command goes to the EFM (no cockpit device).
	{ down = efm.LAUNCH_BAR_TOGGLE, name = _("Launch bar - toggle"), category = _("Systems") },
	-- Vertical lift on top of normal flight (EFM commands): hold for 1.5 g up / 1 g down.
	{ combos = { { key = "PageUp", reformers = { "LShift" } } }, down = efm.LIFT_UP_PRESS, up = efm.LIFT_UP_RELEASE, name = _("Vertical lift - up (hold)"), category = _("Flight Control") },
	{ combos = { { key = "PageDown", reformers = { "LShift" } } }, down = efm.LIFT_DOWN_PRESS, up = efm.LIFT_DOWN_RELEASE, name = _("Vertical lift - down (hold)"), category = _("Flight Control") },
	{ combos = { { key = "S", reformers = { "LShift", "LCtrl", "LAlt" } } }, down = iCommandPilotGestureSalute, name = _("Pilot Salute"), category = _("Communications") },
	-- Atari 800 XL
	{ down = atari.SHIFT, up = atari.SHIFT, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari SHIFT (hold)"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.SPACE, up = atari.KEYS.SPACE, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari SPACE"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.OPTION, up = atari.KEYS.OPTION, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari OPTION (AVIONICS.BAS)"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.SELECT, up = atari.KEYS.SELECT, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari SELECT (NAV.BAS)"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.START, up = atari.KEYS.START, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari START (RWR.BAS)"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.HELP, up = atari.KEYS.HELP, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari HELP (RADAR.BAS)"), category = _("Atari 800 XL") },
	{ down = atari.KEYS.RESET, up = atari.KEYS.RESET, cockpit_device_id = devices.ATARI, value_down = 1, value_up = 0, name = _("Atari RESET"), category = _("Atari 800 XL") },
})

return res
