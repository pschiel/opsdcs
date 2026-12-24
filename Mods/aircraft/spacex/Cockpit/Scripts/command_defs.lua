-- Commands of the devices, grouped by the device that gets them; also used by the Input files. Never change an ID: key
-- bindings store it.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
-- The EFM gets stock input commands only: iCommandPlaneAutopilot (62, flight program engage/abort, counted in
-- SH_ST_ENGAGE for the flight program, Systems/FlightPrograms/) and iCommandLeft/RightEngineStart, iCommandEnginesStart (engine rings).
device_commands = {
    STAGING = {
        SEPARATE = 10001, -- key J: ship separation (outside the usual 3000-3999 range; kept, key bindings store it)
    },
}
