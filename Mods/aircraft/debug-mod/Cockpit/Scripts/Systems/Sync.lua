-- Class: DebugMod::avSyncDevice (native avLuaDevice, EFM/src/cockpit/sync_device.cpp)
-- Multicrew sync: shares cockpit commands and parameters between all crew seats. Library: Common/sync.lua.
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
local sync = dofile(LockOn_Options.script_path .. "Common/sync.lua")
local panel = device_commands.FRONT_PANEL
local radio = panel.RADIO
local electrics = device_commands.ELECTRICS

-- sync.commands(device, command) runs a command on device on every crew seat. Each seat runs it exactly once.
-- Every front-panel clickable with device = devices.SYNC (clickabledata.lua) needs its command here.
sync.commands(devices.FRONT_PANEL,
    panel.STATION_SELECT,
    panel.MIRROR_TILT,
    panel.MIRROR_YAW,
    panel.MFD_PAGE.LEFT,
    panel.MFD_PAGE.CENTER,
    panel.MFD_PAGE.RIGHT,
    radio.UHF1.POWER,
    radio.UHF2.POWER,
    radio.UHF_GUARD.POWER,
    radio.VHF_AM.POWER,
    radio.VHF_FM.POWER,
    radio.UHF1.TX,
    radio.UHF2.TX,
    radio.UHF_GUARD.TX,
    radio.VHF_AM.TX,
    radio.VHF_FM.TX,
    radio.UHF1.PRESET,
    radio.UHF2.PRESET,
    radio.VHF_AM.PRESET,
    radio.VHF_FM.PRESET,
    panel.GROUND_INTERCOM_TOGGLE,
    panel.GROUND_INTERCOM_ON,
    panel.RADIOS_ON,
    panel.CANOPY_KNOB)
sync.commands(devices.ELECTRICS, electrics.BATTERY_TOGGLE, electrics.GENERATOR_TOGGLE,
    electrics.BATTERY_ON, electrics.GENERATOR_ON)
sync.commands(devices.WEAPONS, device_commands.WEAPONS.MASTER_ARM_SWITCH)

-- sync.input(command, name, min, max, steps) shares the input of the client with aircraft control as a parameter on every crew seat.
-- Stick and pedals need none: DCS relays them (EFM ED_FM_FC3_*, base_gauge_* in mainpanel_init.lua).
sync.input(2004, "DEBUG_MOD_THROTTLE_AXIS", -1, 1, 201) -- throttle axis (iCommandPlaneThrustCommon)

sync.start()

need_to_be_closed = false
