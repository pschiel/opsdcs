-- Commands of the devices, grouped by the device that gets them; also used by the Input files. Never change an ID: key
-- bindings store it.
--   dofile(LockOn_Options.script_path .. "command_defs.lua")
device_commands = {
    DOORS = {
        LEFT_TOGGLE = 3001,  -- opens or closes the left cab door (arg 38)
        RIGHT_TOGGLE = 3002, -- opens or closes the right cab door (arg 600)
    },
    -- Lights.lua. Toggles: any value. Moves: 1 / -1 while the key is held, 0 on release.
    LIGHTS = {
        POSITION_TOGGLE = 3011,  -- position lights (left red, right green, tail white)
        ANTICOLL_TOGGLE = 3012,  -- red beacons and white strobe
        LANDING_TOGGLE = 3013,   -- landing light on/off
        LANDING_TILT = 3014,     -- landing light: 1 extend (down), -1 retract
        SEARCH_TOGGLE = 3015,    -- searchlight on/off
        SEARCH_TILT = 3016,      -- searchlight: 1 down, -1 up
        SEARCH_TURN = 3017,      -- searchlight: 1 left, -1 right
    },
}
