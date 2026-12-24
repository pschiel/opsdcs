-- Hosts: the supported aircraft (get_aircraft_type()).
--   dofile(LockOn_Options.script_path .. "host_defs.lua")
-- lamps: host cockpit args of unused lamps to light while smoke is on.
-- fallback: cockpit args used when the native smoke query is unavailable;
-- omit it to disable the fallback for that host.
local l39 = {
    lamps = {
        13,  -- front caution panel, reserved lamp (top left)
        354, -- rear caution panel, reserved lamp
    },
    fallback = {
        stand_alert = 250, -- STAND ALERT lamp: 1 = armament powered
        safety = 128,      -- trigger safety cover: -1 closed (up), 0 open (down)
    },
}

hosts = {
    ["L-39C"] = l39,
    ["L-39ZA"] = l39,
}
