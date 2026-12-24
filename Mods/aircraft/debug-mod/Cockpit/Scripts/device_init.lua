-- device_init.lua: cockpit composition root; declares mainpanel, devices, indicators.
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/device-init.lua
-- Shares _G with sounds_init.lua and clickabledata.lua; mainpanel/device scripts do not.
log.info("[debug-mod] device_init.lua")

-- Dump globals (Debug Mod diagnostic only).
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("device_init", _G)

-- Load numeric cockpit device IDs (devices.X).
dofile(LockOn_Options.script_path .. "devices.lua")

-- MainPanel = {class_name, init_script}: device 0 binds the cockpit EDM to
-- mainpanel configuration and argument-driving gauges (not the other devices).
-- Defining it loads mainpanel_init.lua, sounds_init.lua and clickabledata.lua.
-- Config: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/mainpanel-init.lua
MainPanel = { "ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua" }

-- Devices: creators[id] = {class_name, device_script, linked_devices, command_event_file}
-- Runtime API: $OPSDCS_ROOT/skills/dcs-device/references/stubs/device.lua
creators = {
    [devices.LUA_DUMP] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Lua_Dump.lua" },
    [devices.ELECTRICS] = { "avSimpleElectricSystem", LockOn_Options.script_path .. "Systems/Electrics.lua" },
    -- Radio power wiring, power switches, transmit selection and PTT: EFM/src/cockpit/radio.cpp
    -- (device IDs hard-coded there). Presets: Common/radio_presets.lua.
    [devices.INTERCOM] = { "avIntercom", LockOn_Options.script_path .. "Radio/Intercom.lua" },
    [devices.UHF1_RADIO] = { "avUHF_ARC_164", LockOn_Options.script_path .. "Radio/UHF_Radio.lua" },
    [devices.UHF2_RADIO] = { "avUHF_ARC_164", LockOn_Options.script_path .. "Radio/UHF_Radio_2.lua" },
    [devices.UHF_GUARD_RADIO] = { "avUHF_ARC_164", LockOn_Options.script_path .. "Radio/UHF_Radio_guard.lua" },
    [devices.VHF_AM_RADIO] = { "avVHF_ARC_186", LockOn_Options.script_path .. "Radio/VHF_Radio.lua" },
    [devices.VHF_FM_RADIO] = { "avVHF_ARC_186", LockOn_Options.script_path .. "Radio/VHF_Radio_fm.lua" },
    [devices.FRONT_PANEL] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Front_Panel.lua" },
    [devices.RWR] = { "avSimpleRWR", LockOn_Options.script_path .. "Sensors/RWR.lua" },
    [devices.RADAR] = { "avSimpleRadar", LockOn_Options.script_path .. "Sensors/Radar.lua" },
    -- NVG with switch-on warm-up (V2); avNightVisionGoggles switches on instantly.
    [devices.NVG] = { "avNightVisionGogglesV2", LockOn_Options.script_path .. "Systems/NVG.lua" },
    [devices.WEAPONS] = { "avSimpleWeaponSystem", LockOn_Options.script_path .. "Systems/Weapons.lua" },
    -- Multicrew sync: native avLuaDevice with cockpit::avSyncable (EFM/src/cockpit/sync_device.cpp).
    [devices.SYNC] = { "DebugMod::avSyncDevice", LockOn_Options.script_path .. "Systems/Sync.lua" },
    -- 50 Hz gear/suspension CSV in Saved Games/DCS/Logs.
    [devices.SUSPENSION_TELEMETRY] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Suspension_Telemetry.lua" },
    -- Standby magnetic compass: drives left-wall gauge pointers (arguments.STANDBY_COMPASS).
    [devices.STANDBY_COMPASS] = { "avMechCompass", LockOn_Options.script_path .. "Systems/Standby_Compass.lua", {} },
    -- Engine-side hearing loss and faint/heartbeat sounds under G and wounds; no OXYGEN link.
    -- Without an OXYGEN device dcs.log has "devices_keeper::link_all: unable to find link source 'OXYGEN'
    -- for device 'HEARING'"; the device still works.
    [devices.HEARING] = { "avBasicHearingSensitivityInterface", nil, {} },
    -- Stock autostart: Engines Start/Stop run the sequences in Macro_sequencies.lua.
    [devices.AUTOSTART] = { "avLuaDevice", LockOn_Options.common_script_path .. "Macro_handler.lua" },
    -- Attitude indicator with flags, trim and test button: left-wall lower-row pointers (arguments.ADI).
    [devices.ADI] = { "avBaseIKP", LockOn_Options.script_path .. "Systems/ADI.lua" },
    -- MFD text pages HOME, INTERCOM, ATTITUDE, FRONT PANEL, SYNC, FLIGHT DATA (read-only).
    [devices.STATUS_PAGES] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Status_Pages.lua" },
}

-- Indicators: indicators[index] = {class_name, init_script, parent_device, geometry}
-- Three MFDs with one shared page set (Displays/MFD/MFD_pages.lua).
-- Init/pages: $OPSDCS_ROOT/skills/dcs-indicator/references/stubs/indicator.lua
indicators = {
    {
        "ccIndicator", LockOn_Options.script_path .. "Displays/MFD/MFD_left_init.lua", nil,
        {{"PNT_MFD_Left_CENTER", "PNT_MFD_Left_DOWN", "PNT_MFD_Left_RIGHT"}},
    },
    {
        "ccIndicator", LockOn_Options.script_path .. "Displays/MFD/MFD_center_init.lua", nil,
        {{"PNT_MFD_Center_CENTER", "PNT_MFD_Center_DOWN", "PNT_MFD_Center_RIGHT"}},
    },
    {
        "ccIndicator", LockOn_Options.script_path .. "Displays/MFD/MFD_right_init.lua", nil,
        {{"PNT_MFD_Right_CENTER", "PNT_MFD_Right_DOWN", "PNT_MFD_Right_RIGHT"}},
    },
}

-- Include stock kneeboard device after indicators: adds creators[devices.KNEEBOARD]
-- and appends ccKneeboard. Its target 4 (mfd3) replaces the cockpit EDM page
-- through Liveries/cockpit_debug-mod/default/description.lua (Kneeboard_Page).
-- Shift+P shows the 3D page when hidden.
dofile(LockOn_Options.common_script_path .. "KNEEBOARD/declare_kneeboard_device.lua")

-- Stock padlock view: adds creators[devices.PADLOCK] (avPadlock) and appends the
-- ccPadlock target marker, only when Options > Gameplay > Padlock is on
-- (LockOn_Options.flight.padlock). Bindings come from common_keyboard_binding.lua
-- (View Padlock category). Optional v_angle_shift is read from Cockpit/Scripts/config.lua.
dofile(LockOn_Options.common_script_path .. "PADLOCK/PADLOCK_declare.lua")
