-- Device IDs (device_init.lua), also used by the Input files. Never renumber or reuse an ID: key bindings store it; a
-- removed device leaves a gap.
--   dofile(LockOn_Options.script_path .. "devices.lua")
devices = {
    CARPET_ANIMATION = 1,
    WEAPONS = 2,     -- avSimpleWeaponSystem
    TV = 3,
    ATARI = 4,
    RWR = 5,         -- avSimpleRWR
    CAMERA = 6,      -- FlyingCarpet::avCamera (EFM)
    MOVING_MAP = 7,  -- FlyingCarpet::avMap (EFM)
    RADAR = 8,       -- avSimpleRadar
    LINK16 = 9,
    INTERCOM = 10,
    UHF_RADIO = 11,
    KNEEBOARD = 100, -- stock KNEEBOARD/declare_kneeboard_device.lua reads this name (its default ID)
}
