-- Device IDs (device_init.lua), also used by the Input files. Never renumber or reuse an ID: key bindings store it; a
-- removed device leaves a gap.
--   dofile(LockOn_Options.script_path .. "devices.lua")
devices = {
    INTERCOM = 1,
    UHF_RADIO = 2,
    SUSPENSION_TELEMETRY = 3,
    AUTOSTART = 4, -- stock Macro_handler.lua
    MISSION_OPTIONS = 5,
    DOORS = 6,
    LIGHTS = 7,
    COCKPIT_PANEL = 8,
    INSTRUMENTS = 9,
}
