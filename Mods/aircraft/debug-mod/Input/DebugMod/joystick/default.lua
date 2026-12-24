local cockpit = folder .. "../../../Cockpit/Scripts/"
dofile(cockpit .. "devices.lua")
dofile(cockpit .. "command_defs.lua")

-- common_joystick_binding.lua: views, comms, general commands for any aircraft.
-- base_joystick_binding.lua adds the FC3 aircraft set on top, including the flight axes;
-- Debug Mod uses common and adds below the base commands and axes its EFM and cockpit handle.
local res = external_profile("Config/Input/Aircrafts/common_joystick_binding.lua")

join(res.keyCommands, {
	-- From base_joystick_binding.lua
	{ down = iCommandPlaneWheelBrakeOn, up = iCommandPlaneWheelBrakeOff, name = _("Wheel Brake On"), category = _("Systems") },
	{ down = iCommandPlaneParachute, name = _("Dragging Chute"), category = _("Systems") },
	{ down = iCommandEnginesStart, name = _("Engines Start"), category = _("Systems") },
	{ down = iCommandEnginesStop, name = _("Engines Stop"), category = _("Systems") },
	{ pressed = iCommandThrottleIncrease, up = iCommandThrottleStop, name = _("Throttle Up"), category = _("Flight Control") },
	{ pressed = iCommandThrottleDecrease, up = iCommandThrottleStop, name = _("Throttle Down"), category = _("Flight Control") },
	{ down = iCommandPlaneAUTIncreaseRegime, name = _("Throttle Step Up"), category = _("Flight Control") },
	{ down = iCommandPlaneAUTDecreaseRegime, name = _("Throttle Step Down"), category = _("Flight Control") },
	{ down = iCommandPlaneFonar, name = _("Canopy Open/Close"), category = _("Systems") },
	{ down = iCommandPlaneEject, name = _("Eject (3 times)"), category = _("Systems") },
	{ down = iCommandToggleMirrors, name = _("Toggle Mirrors"), category = _("View Cockpit") },
	{ down = iCommandCockpitShowPilotOnOff, name = _("Show Pilot Body"), category = _("General") },
	-- Debug Mod
	{ down = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, up = iCommandPlane_HOTAS_NoseWheelSteeringButtonOff, name = _("Nose Wheel Steering"), category = _("Systems") },
	{ down = device_commands.EFM.LAUNCH_BAR_TOGGLE, name = _("Launch bar - toggle"), category = _("Systems") },
	{ down = device_commands.EFM.GROUND_RADAR.RANGE_NEXT, name = _("Ground radar range - next"), category = _("Sensors") },
	{ down = device_commands.EFM.GROUND_RADAR.MODE, name = _("Ground radar mode - MAP/GMT"), category = _("Sensors") },
	{ down = device_commands.RADAR.RANGE, up = device_commands.RADAR.RANGE, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar range - up"), category = _("Sensors") },
	{ down = device_commands.RADAR.RANGE, up = device_commands.RADAR.RANGE, value_down = -1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar range - down"), category = _("Sensors") },
	{ down = device_commands.RADAR.AZIMUTH_WIDTH, up = device_commands.RADAR.AZIMUTH_WIDTH, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar azimuth scan width - next"), category = _("Sensors") },
	{ down = device_commands.RADAR.ELEVATION_UP, up = device_commands.RADAR.ELEVATION_UP, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar antenna elevation - up"), category = _("Sensors") },
	{ down = device_commands.RADAR.ELEVATION_DOWN, up = device_commands.RADAR.ELEVATION_DOWN, value_down = 1, value_up = 0, cockpit_device_id = devices.RADAR, name = _("Radar antenna elevation - down"), category = _("Sensors") },
	{ down = iCommandPlaneHook, name = _("Tail Hook"), category = _("Systems") },
	{ down = iCommandPlaneAirRefuel, name = _("Refueling Probe - toggle"), category = _("Systems") },
	{ down = iCommandPilotGestureSalute, name = _("Pilot Salute"), category = _("Communications") },
	{ down = device_commands.FRONT_PANEL.CANOPY_SET, value_down = -1, cockpit_device_id = devices.FRONT_PANEL, name = _("Canopy test position - next"), category = _("Systems") },
	{ down = device_commands.FRONT_PANEL.RADIO.UHF1.POWER, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("UHF1 radio power - toggle"), category = _("Communications") },
	{ down = device_commands.FRONT_PANEL.RADIO_SELECT_NEXT, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("Transmit radio select - next"), category = _("Communications") },
	{ down = device_commands.FRONT_PANEL.RADIO.UHF1.PRESET_NEXT, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("UHF1 radio preset - next"), category = _("Communications") },
	{ down = device_commands.FRONT_PANEL.GROUND_INTERCOM_TOGGLE, value_down = 1, cockpit_device_id = devices.FRONT_PANEL, name = _("Ground crew intercom - toggle"), category = _("Communications") },
	{ down = iCommandViewCockpitChangeSeat, value_down = 1, name = _("Occupy Pilot Seat"), category = _("View Cockpit") },
	{ down = iCommandViewCockpitChangeSeat, value_down = 2, name = _("Occupy Copilot Seat"), category = _("View Cockpit") },
	{ down = iCommandNetCrewRequestControl, name = _("Request Aircraft Control"), category = _("Multicrew") },
	{ down = iCommandViewNightVisionGogglesOn, name = _("Night vision goggles - toggle"), category = _("Sensors") },
	{ pressed = iCommandPlane_Helmet_Brightess_Up, name = _("Night vision goggles - gain up"), category = _("Sensors") },
	{ pressed = iCommandPlane_Helmet_Brightess_Down, name = _("Night vision goggles - gain down"), category = _("Sensors") },
	{ down = iCommandPlane_LockOn_start, up = iCommandPlane_LockOn_finish, name = _("Radar - lock target under cursor"), category = _("Sensors") },
	{ pressed = iCommandPlaneRadarUp, up = iCommandPlaneRadarStop, name = _("Radar cursor - up (range)"), category = _("Sensors") },
	{ pressed = iCommandPlaneRadarDown, up = iCommandPlaneRadarStop, name = _("Radar cursor - down (range)"), category = _("Sensors") },
	{ pressed = iCommandPlaneRadarLeft, up = iCommandPlaneRadarStop, name = _("Radar cursor - left"), category = _("Sensors") },
	{ pressed = iCommandPlaneRadarRight, up = iCommandPlaneRadarStop, name = _("Radar cursor - right"), category = _("Sensors") },
	{ down = device_commands.WEAPONS.MASTER_ARM_TOGGLE, value_down = 1, cockpit_device_id = devices.WEAPONS, name = _("Master arm - toggle"), category = _("Weapons") },
	{ down = device_commands.WEAPONS.RELEASE, up = device_commands.WEAPONS.RELEASE, value_down = 1, value_up = 0, cockpit_device_id = devices.WEAPONS, name = _("Weapon release - one per press"), category = _("Weapons") },
})

join(res.keyCommands, dofile(folder .. "../front_panel_bindings.lua"))
local thrust_common, thrust_left, thrust_right = MultiEngineDefaultDeviceAssignmentForThrust()
join(res.axisCommands, {
    -- From base_joystick_binding.lua
    { combos = defaultDeviceAssignmentFor("roll"), action = iCommandPlaneRoll, name = _("Roll") },
    { combos = defaultDeviceAssignmentFor("pitch"), action = iCommandPlanePitch, name = _("Pitch") },
    { combos = defaultDeviceAssignmentFor("rudder"), action = iCommandPlaneRudder, name = _("Rudder") },
    { combos = thrust_common, action = iCommandPlaneThrustCommon, name = _("Thrust") },
    { combos = thrust_left, action = iCommandPlaneThrustLeft, name = _("Thrust Left") },
    { combos = thrust_right, action = iCommandPlaneThrustRight, name = _("Thrust Right") },
    -- Debug Mod
    { action = device_commands.FRONT_PANEL.MIRROR_TILT, cockpit_device_id = devices.FRONT_PANEL, name = _("Center mirror tilt (rotary 1)"), category = _("Front Panel") },
    { action = device_commands.FRONT_PANEL.MIRROR_YAW, cockpit_device_id = devices.FRONT_PANEL, name = _("Side mirror yaw (rotary 2)"), category = _("Front Panel") },
})

return res
