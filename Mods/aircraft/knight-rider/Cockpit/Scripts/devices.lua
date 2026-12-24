-- Device IDs (device_init.lua), also used by the Input files. Never renumber or reuse an ID: key bindings store
-- it; a removed device leaves a gap (7, 9, 10, 21).
--   dofile(LockOn_Options.script_path .. "devices.lua")
devices = {
    SCANNER = 1,
    WIPERS = 2,
    MIRRORS = 3,
    WINGS = 4,
    DOORS = 5,
    LIGHTS = 6,
    VOICE = 8,
    ELECTRICS = 11, -- avSimpleElectricSystem
    DRIVE = 12,
    SENSORS = 13,
    SPEEDOMETER = 14,
    TACHOMETER = 15,
    NAVIGATION = 16,
    GEAR_SELECTOR = 17, -- formerly ENGINE, with the same gear keys
    CENTER_CONSOLE = 18,
    ROOF_CONSOLE = 19,
    WHEEL = 20,
    CAMERA_1 = 22, -- KITT::avCamera1 (EFM)
    CAMERA_2 = 23, -- KITT::avCamera2 (EFM)
    EFM_SETTINGS = 24, -- writes the EFM's tuning values (efm_settings.lua)
    RADAR = 25,        -- avSimpleRadar: air contacts for KITT's contacts report
    MOVING_MAP = 26,   -- KITT::avMap (EFM): the moving map of the TVs
    MUSIC_PLAYER = 27, -- music from a folder, played by the EFM
    AUTO_CRUISE = 28,  -- flies KITT in the air while AUTO is the drive mode
    CHASE_CAMERA = 29, -- the key of the chase camera (hook Scripts/kitt-cam-chase.lua)
    CAMERA_3 = 30,     -- KITT::avCamera3 (EFM)
    TRAILER_RAMP = 31, -- the keys of the trailer ramp (mission script Scripts/kitt-ramp.lua)
}
