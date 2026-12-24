-- Device IDs (device_init.lua), also used by the Input files, comm.lua and EFM/src/cockpit/radio.cpp (radio IDs).
-- Never renumber or reuse an ID: key bindings store it; a removed device leaves a gap (10, 11).
--   dofile(LockOn_Options.script_path .. "devices.lua")
devices = {
    LUA_DUMP = 1,
    ELECTRICS = 2,             -- avSimpleElectricSystem
    INTERCOM = 3,
    UHF1_RADIO = 4,
    FRONT_PANEL = 5,
    RWR = 6,                   -- avSimpleRWR
    RADAR = 7,                 -- avSimpleRadar
    NVG = 8,
    KNEEBOARD = 9,             -- stock KNEEBOARD/declare_kneeboard_device.lua reads this name
    WEAPONS = 12,              -- avSimpleWeaponSystem
    SYNC = 13,                 -- DebugMod::avSyncDevice (EFM)
    SUSPENSION_TELEMETRY = 14,
    PADLOCK = 15,              -- stock PADLOCK/PADLOCK_declare.lua reads this name
    STANDBY_COMPASS = 16,      -- avMechCompass
    HEARING = 17,              -- avBasicHearingSensitivityInterface
    AUTOSTART = 18,            -- stock Macro_handler.lua
    ADI = 19,                  -- avBaseIKP
    STATUS_PAGES = 20,
    UHF2_RADIO = 21,
    VHF_AM_RADIO = 22,
    VHF_FM_RADIO = 23,
    UHF_GUARD_RADIO = 24,
}
