-- Shared keyboard/joystick bindings; no default key or button assignments.
-- These go straight to their device (not through Systems/Sync.lua).
local function pulse(command, value, label, device)
    return {
        down = command, up = command, value_down = value, value_up = 0,
        cockpit_device_id = device or devices.FRONT_PANEL,
        name = _(label), category = _("Front Panel"),
    }
end

local function step(command, label)
    return {
        down = command, value_down = 1,
        cockpit_device_id = devices.FRONT_PANEL,
        name = _(label), category = _("Front Panel"),
    }
end

local function set(command, value, label, device)
    return {
        down = command, value_down = value,
        cockpit_device_id = device or devices.FRONT_PANEL,
        name = _(label), category = _("Front Panel"),
    }
end

return {
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.LEFT, -1, "Left MFD page previous"),
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.LEFT, 1, "Left MFD page next"),
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.CENTER, -1, "Center MFD page previous"),
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.CENTER, 1, "Center MFD page next"),
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.RIGHT, -1, "Right MFD page previous"),
    pulse(device_commands.FRONT_PANEL.MFD_PAGE.RIGHT, 1, "Right MFD page next"),
    pulse(device_commands.FRONT_PANEL.STATION_SELECT, -1, "Weapon station previous"),
    pulse(device_commands.FRONT_PANEL.STATION_SELECT, 1, "Weapon station next"),
    set(device_commands.FRONT_PANEL.LAUNCH_BAR_SWITCH, -1, "Launch bar switch - down"),
    set(device_commands.FRONT_PANEL.LAUNCH_BAR_SWITCH, 1, "Launch bar switch - up"),
    set(device_commands.FRONT_PANEL.HOOK_SWITCH, -1, "Hook switch - down"),
    set(device_commands.FRONT_PANEL.HOOK_SWITCH, 1, "Hook switch - up"),
    set(device_commands.WEAPONS.MASTER_ARM_SWITCH, 1, "Master arm switch - on", devices.WEAPONS),
    set(device_commands.WEAPONS.MASTER_ARM_SWITCH, -1, "Master arm switch - off", devices.WEAPONS),
    pulse(device_commands.ELECTRICS.BATTERY_TOGGLE, 1, "Battery - toggle", devices.ELECTRICS),
    pulse(device_commands.ELECTRICS.GENERATOR_TOGGLE, 1, "Generator - toggle", devices.ELECTRICS),
    pulse(device_commands.FRONT_PANEL.ENGINE_START_STOP, 1, "Engines start / stop - toggle"),
    pulse(device_commands.FRONT_PANEL.RADIO.UHF1.TX, 1, "UHF1 transmit select"),
    pulse(device_commands.FRONT_PANEL.RADIO.UHF2.TX, 1, "UHF2 transmit select"),
    pulse(device_commands.FRONT_PANEL.RADIO.UHF_GUARD.TX, 1, "UHF guard transmit select"),
    pulse(device_commands.FRONT_PANEL.RADIO.VHF_AM.TX, 1, "VHF AM transmit select"),
    pulse(device_commands.FRONT_PANEL.RADIO.VHF_FM.TX, 1, "VHF FM transmit select"),
    pulse(device_commands.FRONT_PANEL.RADIO.UHF2.POWER, 1, "UHF2 radio power - toggle"),
    pulse(device_commands.FRONT_PANEL.RADIO.UHF_GUARD.POWER, 1, "UHF guard radio power - toggle"),
    pulse(device_commands.FRONT_PANEL.RADIO.VHF_AM.POWER, 1, "VHF AM radio power - toggle"),
    pulse(device_commands.FRONT_PANEL.RADIO.VHF_FM.POWER, 1, "VHF FM radio power - toggle"),
    step(device_commands.FRONT_PANEL.RADIO.UHF2.PRESET_NEXT, "UHF2 radio preset - next"),
    step(device_commands.FRONT_PANEL.RADIO.VHF_AM.PRESET_NEXT, "VHF AM radio preset - next"),
    step(device_commands.FRONT_PANEL.RADIO.VHF_FM.PRESET_NEXT, "VHF FM radio preset - next"),
    pulse(device_commands.WEAPONS.JETTISON, 1, "Emergency jettison", devices.WEAPONS),
    step(device_commands.FRONT_PANEL.MIRROR_TILT_INCREASE, "Center mirror tilt increase"),
    step(device_commands.FRONT_PANEL.MIRROR_TILT_DECREASE, "Center mirror tilt decrease"),
    step(device_commands.FRONT_PANEL.MIRROR_YAW_INCREASE, "Side mirror yaw increase"),
    step(device_commands.FRONT_PANEL.MIRROR_YAW_DECREASE, "Side mirror yaw decrease"),
}
