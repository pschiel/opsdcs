-- Hosts: only listed aircraft (get_aircraft_type()) receive the overlay.
-- Position in metres, rotations in radians. shape defaults to the clipboard.
--   dofile(LockOn_Options.script_path .. "host_defs.lua")
hosts = {
    DebugMod = {
        yaw = math.rad(-10),   -- left +, right -
        pitch = math.rad(18), -- tilt up +, down -
        roll = math.rad(0),   -- counterclockwise +, clockwise -
        x = 1.64,             -- forward +, back -
        y = -1.67,            -- up +, down -
        z = -0.77,            -- right +, left -
    },
    ["AH-64D_BLK_II"] = {
        yaw = math.rad(-80),  -- left +, right -
        pitch = math.rad(0), -- tilt up +, down -
        roll = math.rad(-2), -- counterclockwise +, clockwise -
        x = 0.35,            -- forward +, back -
        y = -0.385,          -- up +, down -
        z = -0.52,           -- right +, left -
    },
    AJS37 = {
        shape = "Kneeboard_Toilet_Roll",
        yaw = math.rad(-80),   -- left +, right -
        pitch = math.rad(0), -- tilt up +, down -
        roll = math.rad(0),  -- counterclockwise +, clockwise -
        x = 0.10,            -- forward +, back -
        y = -0.25,           -- up +, down -
        z = -0.30,           -- right +, left -
    },
}
