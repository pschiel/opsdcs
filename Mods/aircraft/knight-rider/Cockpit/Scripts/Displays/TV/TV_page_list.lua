-- Subpages of both TVs, in order: the position is the page number (KITT_TV_LEFT, KITT_TV_RIGHT; on the center console
-- "# <number> OK" and MODE, Systems/Center_Console.lua). Each name is a file in Pages/. Center_Console.lua finds its
-- special pages here by name, so the order can change freely.
return {
    "camera1",   -- TV camera 1, the rear by default (Sensors/Camera/device/Camera1.lua)
    "camera2",   -- TV camera 2, the front view by default (Sensors/Camera/device/Camera2.lua)
    "camera3",   -- TV camera 3, the IR front view by default (Sensors/Camera/device/Camera3.lua)
    "map",       -- moving map (Displays/Moving_Map, EFM/src/cockpit/moving_map.cpp)
    "radar",     -- radar scope: KITT's air contacts (Radar/scope.lua)
    "debug",     -- 10 lines of text from KITT_DEBUG_1 to KITT_DEBUG_10 (SYST)
    "grid",      -- TEMPORARY test page: grid, to tune the screens
    "bars",      -- TEMPORARY test page: color bars and gray steps
    "laser",     -- PASSIVE LASER RESTRAINT SYSTEM ACTIVATED, zooming in
    "wireframe", -- KITT's rotating wireframe (Wireframe/projection.lua)
    "trajectory", -- TRAJECTORY GUIDE (roof console), + and - set the angle (Trajectory/guide.lua)
    "music",     -- music player: the playlist (Systems/Music_Player.lua; DATA on the roof console)
    "params",    -- tuning values by category, changed live (Params/params.lua)
}
