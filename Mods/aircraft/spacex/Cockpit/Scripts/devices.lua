-- Device IDs (device_init.lua), also used by the Input files. Never renumber or reuse an ID: key bindings store it; a
-- removed device leaves a gap.
--   dofile(LockOn_Options.script_path .. "devices.lua")
devices = {
    STAGING = 1,        -- avSimpleWeaponSystem (formerly TELEMETRY, which also staged)
    FLIGHT_PROGRAM = 2,
    TELEMETRY = 3,
}
