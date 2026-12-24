local cockpit = folder .. "../../../Cockpit/Scripts/"
dofile(cockpit .. "devices.lua")
dofile(cockpit .. "command_defs.lua")

-- common_keyboard_binding.lua: views, comms, general commands for any aircraft.
-- base_keyboard_binding.lua adds the FC3 aircraft set on top (cannon, nav/BVR modes, flight clock, ...);
-- Debug Mod uses common and adds below the base commands its EFM and cockpit handle.
local res = external_profile("Config/Input/Aircrafts/common_keyboard_binding.lua")

join(res.keyCommands, {
	-- From base_keyboard_binding.lua
	{ combos = defaultDeviceAssignmentFor("wheel_brake"), down = iCommandPlaneWheelBrakeOn, up = iCommandPlaneWheelBrakeOff, name = _("Wheel Brake On"), category = _("Systems") },
	{ combos = { { key = "P" } }, down = iCommandPlaneParachute, name = _("Dragging Chute"), category = _("Systems") },
	{ combos = { { key = "Home", reformers = { "RShift" } } }, down = iCommandEnginesStart, name = _("Engines Start"), category = _("Systems") },
	{ combos = { { key = "End", reformers = { "RShift" } } }, down = iCommandEnginesStop, name = _("Engines Stop"), category = _("Systems") },
	{ combos = defaultDeviceAssignmentFor("thrust_up"), pressed = iCommandThrottleIncrease, up = iCommandThrottleStop, name = _("Throttle Up"), category = _("Flight Control") },
	{ combos = defaultDeviceAssignmentFor("thrust_down"), pressed = iCommandThrottleDecrease, up = iCommandThrottleStop, name = _("Throttle Down"), category = _("Flight Control") },
	{ combos = { { key = "PageUp" } }, down = iCommandPlaneAUTIncreaseRegime, name = _("Throttle Step Up"), category = _("Flight Control") },
	{ combos = { { key = "PageDown" } }, down = iCommandPlaneAUTDecreaseRegime, name = _("Throttle Step Down"), category = _("Flight Control") },
	{ combos = { { key = "PageUp", reformers = { "RAlt" } } }, down = iCommandPlaneAUTIncreaseRegimeLeft, name = _("Throttle Step Up Left"), category = _("Flight Control") },
	{ combos = { { key = "PageDown", reformers = { "RAlt" } } }, down = iCommandPlaneAUTDecreaseRegimeLeft, name = _("Throttle Step Down Left"), category = _("Flight Control") },
	{ combos = { { key = "PageUp", reformers = { "RShift" } } }, down = iCommandPlaneAUTIncreaseRegimeRight, name = _("Throttle Step Up Right"), category = _("Flight Control") },
	{ combos = { { key = "PageDown", reformers = { "RShift" } } }, down = iCommandPlaneAUTDecreaseRegimeRight, name = _("Throttle Step Down Right"), category = _("Flight Control") },
	{ combos = { { key = "C", reformers = { "LCtrl" } } }, down = iCommandPlaneFonar, name = _("Canopy Open/Close"), category = _("Systems") },
	{ combos = defaultDeviceAssignmentFor("plane_eject"), down = iCommandPlaneEject, name = _("Eject (3 times)"), category = _("Systems") },
	{ combos = { { key = "M" } }, down = iCommandToggleMirrors, name = _("Toggle Mirrors"), category = _("View Cockpit") },
	{ combos = { { key = "P", reformers = { "RShift" } } }, down = iCommandCockpitShowPilotOnOff, name = _("Show Pilot Body"), category = _("General") },
	-- Debug Mod
	{ combos = { { key = "\\" } }, down = iCommandToggleCommandMenu, name = _("Communication menu"), category = _("Communications") },
	{ combos = { { key = "\\", reformers = { "RAlt" } } }, down = iCommandPlane_P_51_PTT_on, up = iCommandPlane_P_51_PTT_off, name = _("Push to talk (selected radio)"), category = _("Communications") },
	{ combos = { { key = "\\", reformers = { "LShift" } } }, down = ICommandSwitchDialog, name = _("Switch dialog"), category = _("Communications") },
	{ combos = { { key = "\\", reformers = { "LCtrl" } } }, down = ICommandSwitchToCommonDialog, name = _("Switch to main menu"), category = _("Communications") },
	{ combos = { { key = "C", reformers = { "RCtrl" } } }, down = device_commands.FRONT_PANEL.CANOPY_SET, value_down = -1, cockpit_device_id = devices.FRONT_PANEL, name = _("Canopy test position - next"), category = _("Systems") },
	{ combos = { { key = "O", reformers = { "RAlt" } } }, down = device_commands.FRONT_PANEL.RADIO.UHF1.POWER, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("UHF1 radio power - toggle"), category = _("Communications") },
	{ combos = { { key = "S", reformers = { "RAlt" } } }, down = device_commands.FRONT_PANEL.RADIO_SELECT_NEXT, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("Transmit radio select - next"), category = _("Communications") },
	{ combos = { { key = "R", reformers = { "RAlt" } } }, down = device_commands.FRONT_PANEL.RADIO.UHF1.PRESET_NEXT, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("UHF1 radio preset - next"), category = _("Communications") },
	{ combos = { { key = "I", reformers = { "RAlt" } } }, down = device_commands.FRONT_PANEL.GROUND_INTERCOM_TOGGLE, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("Ground crew intercom - toggle"), category = _("Communications") },
	{ combos = { { key = "S", reformers = { "LShift", "LCtrl", "LAlt" } } }, down = iCommandPilotGestureSalute, name = _("Pilot Salute"), category = _("Communications") },
	{ combos = { { key = "1" } }, down = iCommandViewCockpitChangeSeat, value_down = 1, name = _("Occupy Pilot Seat"), category = _("View Cockpit") },
	{ combos = { { key = "2" } }, down = iCommandViewCockpitChangeSeat, value_down = 2, name = _("Occupy Copilot Seat"), category = _("View Cockpit") },
	{ combos = { { key = "C", reformers = { "LShift" } } }, down = iCommandNetCrewRequestControl, name = _("Request Aircraft Control"), category = _("Multicrew") },
	{ down = device_commands.EFM.LAUNCH_BAR_TOGGLE, name = _("Launch bar - toggle"), category = _("Systems") },
	{ combos = { { key = "E", reformers = { "RAlt" } } }, down = device_commands.EFM.EFFECT_START, name = _("Startup effect - start, next subtype"), category = _("Systems") },
	{ combos = { { key = "E", reformers = { "RAlt", "RShift" } } }, down = device_commands.EFM.EFFECT_STOP, name = _("Startup effect - stop all"), category = _("Systems") },
	{ combos = { { key = "1", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.GAIN_DOWN, name = _("Piston exhaust - gain down"), category = _("Systems") },
	{ combos = { { key = "2", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.GAIN_UP, name = _("Piston exhaust - gain up"), category = _("Systems") },
	{ combos = { { key = "3", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.RPM_DOWN, name = _("Piston exhaust - RPM down"), category = _("Systems") },
	{ combos = { { key = "4", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.RPM_UP, name = _("Piston exhaust - RPM up"), category = _("Systems") },
	{ combos = { { key = "5", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.MIXTURE_DOWN, name = _("Piston exhaust - mixture down"), category = _("Systems") },
	{ combos = { { key = "6", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.MIXTURE_UP, name = _("Piston exhaust - mixture up"), category = _("Systems") },
	{ combos = { { key = "7", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.RELATED_RPM_DOWN, name = _("Piston exhaust - related RPM down"), category = _("Systems") },
	{ combos = { { key = "8", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.RELATED_RPM_UP, name = _("Piston exhaust - related RPM up"), category = _("Systems") },
	{ combos = { { key = "0", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.PISTON.RESET, name = _("Piston exhaust - reset"), category = _("Systems") },
	{ combos = { { key = "9", reformers = { "RCtrl", "RShift" } } }, down = device_commands.EFM.GROUND_RADAR.RANGE_NEXT, name = _("Ground radar range - next"), category = _("Sensors") },
	{ combos = { { key = "9", reformers = { "RCtrl", "RAlt" } } }, down = device_commands.EFM.GROUND_RADAR.MODE, name = _("Ground radar mode - MAP/GMT"), category = _("Sensors") },
	{ combos = { { key = "9", reformers = { "RAlt", "RShift" } } }, down = device_commands.RADAR.RANGE, up = device_commands.RADAR.RANGE, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar range - up"), category = _("Sensors") },
	{ combos = { { key = "8", reformers = { "RAlt", "RShift" } } }, down = device_commands.RADAR.RANGE, up = device_commands.RADAR.RANGE, value_down = -1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar range - down"), category = _("Sensors") },
	{ combos = { { key = "7", reformers = { "RAlt", "RShift" } } }, down = device_commands.RADAR.AZIMUTH_WIDTH, up = device_commands.RADAR.AZIMUTH_WIDTH, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar azimuth scan width - next"), category = _("Sensors") },
	{ combos = { { key = "6", reformers = { "RAlt", "RShift" } } }, down = device_commands.RADAR.ELEVATION_UP, up = device_commands.RADAR.ELEVATION_UP, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar antenna elevation - up"), category = _("Sensors") },
	{ combos = { { key = "5", reformers = { "RAlt", "RShift" } } }, down = device_commands.RADAR.ELEVATION_DOWN, up = device_commands.RADAR.ELEVATION_DOWN, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar antenna elevation - down"), category = _("Sensors") },
	{ combos = { { key = "G" } }, down = iCommandPlaneGear, name = _("Landing Gear Up/Down"), category = _("Systems") },
	{ combos = { { key = "G", reformers = { "LCtrl" } } }, down = iCommandPlaneGearUp, name = _("Landing Gear Up"), category = _("Systems") },
	{ combos = { { key = "G", reformers = { "LShift" } } }, down = iCommandPlaneGearDown, name = _("Landing Gear Down"), category = _("Systems") },
	{ combos = { { key = "G", reformers = { "LAlt" } } }, down = iCommandPlaneHook, name = _("Tail Hook"), category = _("Systems") },
	{ combos = { { key = "R", reformers = { "LCtrl" } } }, down = iCommandPlaneAirRefuel, name = _("Refueling Probe - toggle"), category = _("Systems") },
	{ combos = { { key = "N", reformers = { "LCtrl" } } }, down = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, up = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, name = _("Nose Wheel Steering"), category = _("Systems") },
	{ combos = { { key = "H", reformers = { "RShift" } } }, down = iCommandViewNightVisionGogglesOn, name = _("Night vision goggles - toggle"), category = _("Sensors") },
	{ combos = { { key = "H", reformers = { "RCtrl", "RShift" } } }, pressed = iCommandPlane_Helmet_Brightess_Up, name = _("Night vision goggles - gain up"), category = _("Sensors") },
	{ combos = { { key = "H", reformers = { "RAlt", "RShift" } } }, pressed = iCommandPlane_Helmet_Brightess_Down, name = _("Night vision goggles - gain down"), category = _("Sensors") },
	{ combos = { { key = "L", reformers = { "RAlt" } } }, down = iCommandPlane_LockOn_start, up = iCommandPlane_LockOn_finish, name = _("Radar - lock target under cursor (hold 1 s) / unlock"), category = _("Sensors") },
	{ combos = { { key = "K", reformers = { "RAlt" } } }, down = device_commands.RADAR.CURSOR_NEXT, value_down = 1, cockpit_device_id = devices.RADAR, name = _("Radar cursor - to nearest/next target"), category = _("Sensors") },
	{ combos = { { key = ";", reformers = { "RAlt" } } }, pressed = iCommandPlaneRadarUp, up = iCommandPlaneRadarStop, name = _("Radar cursor - up (range)"), category = _("Sensors") },
	{ combos = { { key = ".", reformers = { "RAlt" } } }, pressed = iCommandPlaneRadarDown, up = iCommandPlaneRadarStop, name = _("Radar cursor - down (range)"), category = _("Sensors") },
	{ combos = { { key = ",", reformers = { "RAlt" } } }, pressed = iCommandPlaneRadarLeft, up = iCommandPlaneRadarStop, name = _("Radar cursor - left"), category = _("Sensors") },
	{ combos = { { key = "/", reformers = { "RAlt" } } }, pressed = iCommandPlaneRadarRight, up = iCommandPlaneRadarStop, name = _("Radar cursor - right"), category = _("Sensors") },
	{ combos = { { key = "M", reformers = { "RAlt" } } }, down = device_commands.WEAPONS.MASTER_ARM_TOGGLE, value_down = 1, cockpit_device_id = devices.WEAPONS, name = _("Master arm - toggle"), category = _("Weapons") },
	{ combos = { { key = "Space", reformers = { "RAlt" } } }, down = device_commands.WEAPONS.RELEASE, up = device_commands.WEAPONS.RELEASE, value_down = 1, value_up = 0, cockpit_device_id = devices.WEAPONS, name = _("Weapon release - one per press"), category = _("Weapons") },
})

join(res.keyCommands, dofile(folder .. "../front_panel_bindings.lua"))

return res
