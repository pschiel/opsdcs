-- The S-64 commands of the controls, for both keyboard/default.lua and joystick/default.lua, so every command can be
-- bound on every device. combos: the default keys (only the keyboard uses them). All go to the EFM
-- (no cockpit_device_id), except the seat and cargo commands, which DCS handles, and the door and light commands
-- (Doors and Lights devices).
-- Needs devices.lua and command_defs.lua.
-- Load it with the profile's environment (setfenv), see keyboard/default.lua: the iCommand constants are not global.
local FLIGHT, SYSTEMS, CARGO, LIGHTS = _("S-64 Flight Control"), _("S-64 Systems"), _("S-64 Cargo"), _("S-64 Lights")

return {
    -- Collective from keys: hold to move, or steps of 4 %.
    { combos = { { key = "Num+" } }, down = iCommandThrottleIncrease, up = iCommandThrottleStop, name = _("Collective up (hold)"), category = FLIGHT },
    { combos = { { key = "Num-" } }, down = iCommandThrottleDecrease, up = iCommandThrottleStop, name = _("Collective down (hold)"), category = FLIGHT },
    { combos = { { key = "PageUp" } }, down = iCommandPlaneAUTIncreaseRegime, name = _("Collective step up"), category = FLIGHT },
    { combos = { { key = "PageDown" } }, down = iCommandPlaneAUTDecreaseRegime, name = _("Collective step down"), category = FLIGHT },
    { combos = { { key = "W" } }, down = iCommandPlaneWheelBrakeOn, up = iCommandPlaneWheelBrakeOff, name = _("Wheel brakes (hold)"), category = FLIGHT },

    -- Engines and rotor: one entry per command (DCS merges entries with the same command), keys as the FC3
    -- profile (RShift) and the Auto Start/Stop of the stock helicopters (LWin, UH-1H, Mi-8).
    { combos = { { key = "Home", reformers = { "RShift" } }, { key = "Home", reformers = { "LWin" } } }, down = iCommandEnginesStart, name = _("Engines start (Auto Start)"), category = SYSTEMS },
    { combos = { { key = "End", reformers = { "RShift" } }, { key = "End", reformers = { "LWin" } } }, down = iCommandEnginesStop, name = _("Engines stop (Auto Stop)"), category = SYSTEMS },

    -- Seats, as the AH-64D.
    { combos = { { key = "1" } }, down = iCommandViewCockpitChangeSeat, value_down = 1, name = _("Occupy Pilot Seat"), category = _("View Cockpit") },
    { combos = { { key = "2" } }, down = iCommandViewCockpitChangeSeat, value_down = 2, name = _("Occupy Copilot Seat"), category = _("View Cockpit") },
    { combos = { { key = "3" } }, down = iCommandViewCockpitChangeSeat, value_down = 3, name = _("Occupy Aft Pilot Seat"), category = _("View Cockpit") },

    -- Cab doors (Cockpit/Scripts/Systems/Doors.lua); LCtrl+C is DCS's usual canopy key.
    { combos = { { key = "C", reformers = { "LCtrl" } } }, down = device_commands.DOORS.LEFT_TOGGLE, value_down = 1, cockpit_device_id = devices.DOORS, name = _("Left door - open/close"), category = SYSTEMS },
    { combos = { { key = "C", reformers = { "RCtrl" } } }, down = device_commands.DOORS.RIGHT_TOGGLE, value_down = 1, cockpit_device_id = devices.DOORS, name = _("Right door - open/close"), category = SYSTEMS },

    -- Exterior lights (Cockpit/Scripts/Systems/Lights.lua), keys as the UH-1H. Moves: held key.
    { combos = { { key = "L", reformers = { "RCtrl" } } }, down = device_commands.LIGHTS.POSITION_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Position lights - on/off"), category = LIGHTS },
    { combos = { { key = "L", reformers = { "RShift" } } }, down = device_commands.LIGHTS.ANTICOLL_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Anti-collision lights - on/off"), category = LIGHTS },
    { combos = { { key = ",", reformers = { "RCtrl" } } }, down = device_commands.LIGHTS.LANDING_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Landing light - on/off"), category = LIGHTS },
    { combos = { { key = "/", reformers = { "RCtrl" } } }, down = device_commands.LIGHTS.LANDING_TILT, up = device_commands.LIGHTS.LANDING_TILT, value_down = 1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Landing light - extend"), category = LIGHTS },
    { combos = { { key = "/", reformers = { "RWin" } } }, down = device_commands.LIGHTS.LANDING_TILT, up = device_commands.LIGHTS.LANDING_TILT, value_down = -1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Landing light - retract"), category = LIGHTS },
    { combos = { { key = ";", reformers = { "RCtrl" } } }, down = device_commands.LIGHTS.SEARCH_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Searchlight - on/off"), category = LIGHTS },
    { combos = { { key = "7" } }, down = device_commands.LIGHTS.SEARCH_TILT, up = device_commands.LIGHTS.SEARCH_TILT, value_down = -1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Searchlight - retract (up)"), category = LIGHTS },
    { combos = { { key = "8" } }, down = device_commands.LIGHTS.SEARCH_TILT, up = device_commands.LIGHTS.SEARCH_TILT, value_down = 1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Searchlight - extend (down)"), category = LIGHTS },
    { combos = { { key = "9" } }, down = device_commands.LIGHTS.SEARCH_TURN, up = device_commands.LIGHTS.SEARCH_TURN, value_down = 1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Searchlight - left"), category = LIGHTS },
    { combos = { { key = "0" } }, down = device_commands.LIGHTS.SEARCH_TURN, up = device_commands.LIGHTS.SEARCH_TURN, value_down = -1, value_up = 0, cockpit_device_id = devices.LIGHTS, name = _("Searchlight - right"), category = LIGHTS },

    -- External (sling) cargo, keys as the UH-1H.
    { combos = { { key = "L", reformers = { "RCtrl", "RShift" } } }, down = iCommandExtCargoHook, name = _("External Cargo Hook"), category = CARGO },
    { combos = { { key = "K", reformers = { "RCtrl", "RShift" } } }, down = iCommandExternalCargoAutounhook, name = _("External Cargo Auto Unhook"), category = CARGO },
    { combos = { { key = "P", reformers = { "RCtrl", "RShift" } } }, down = iCommandExternalCargoIndicator, name = _("External Cargo Indicator"), category = CARGO },
}
