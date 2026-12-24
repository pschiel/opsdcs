-- The Curtiss commands, for both keyboard/default.lua and joystick/default.lua, so every command can be bound on
-- every device. combos: the default keys (only the keyboard uses them). All go to the EFM (no cockpit_device_id).
-- Load it with the profile's environment (setfenv), see keyboard/default.lua: the iCommand constants are not global.
local FLIGHT, ENGINE = _("Curtiss Flight Control"), _("Curtiss Engine")

return {
    -- Flight controls from keys (EFM: held key moves the control, release centres it)
    -- (iCommandPlaneUpStart is DCS's "Aircraft Pitch Down", on the Up key)
    { combos = { { key = "Up" } }, down = iCommandPlaneUpStart, up = iCommandPlaneUpStop, name = _("Wheel forward (nose down)"), category = FLIGHT },
    { combos = { { key = "Down" } }, down = iCommandPlaneDownStart, up = iCommandPlaneDownStop, name = _("Wheel back (nose up)"), category = FLIGHT },
    { combos = { { key = "Left" } }, down = iCommandPlaneLeftStart, up = iCommandPlaneLeftStop, name = _("Roll left"), category = FLIGHT },
    { combos = { { key = "Right" } }, down = iCommandPlaneRightStart, up = iCommandPlaneRightStop, name = _("Roll right"), category = FLIGHT },
    { combos = { { key = "Z" } }, down = iCommandPlaneLeftRudderStart, up = iCommandPlaneLeftRudderStop, name = _("Rudder left"), category = FLIGHT },
    { combos = { { key = "X" } }, down = iCommandPlaneRightRudderStart, up = iCommandPlaneRightRudderStop, name = _("Rudder right"), category = FLIGHT },
    { combos = { { key = "W" } }, down = iCommandPlaneWheelBrakeOn, up = iCommandPlaneWheelBrakeOff, name = _("Cradle brakes (hold)"), category = FLIGHT },

    -- Throttle: hold to move, or steps of 10 %.
    { combos = { { key = "Num+" } }, down = iCommandThrottleIncrease, up = iCommandThrottleStop, name = _("Throttle up (hold)"), category = ENGINE },
    { combos = { { key = "Num-" } }, down = iCommandThrottleDecrease, up = iCommandThrottleStop, name = _("Throttle down (hold)"), category = ENGINE },
    { combos = { { key = "PageUp" } }, down = iCommandPlaneAUTIncreaseRegime, name = _("Throttle step up"), category = ENGINE },
    { combos = { { key = "PageDown" } }, down = iCommandPlaneAUTDecreaseRegime, name = _("Throttle step down"), category = ENGINE },
    -- Engine: keys as the FC3 profile (RShift) and the stock Auto Start/Stop (LWin).
    { combos = { { key = "Home", reformers = { "RShift" } }, { key = "Home", reformers = { "LWin" } } }, down = iCommandEnginesStart, name = _("Engine start"), category = ENGINE },
    { combos = { { key = "End", reformers = { "RShift" } }, { key = "End", reformers = { "LWin" } } }, down = iCommandEnginesStop, name = _("Engine stop"), category = ENGINE },
}
