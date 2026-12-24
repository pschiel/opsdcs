-- Channels of the TV, in order: the position is the channel number (TV_CHANNEL, the upper dial). Channel 0 has no
-- page: static only (Pages/static.lua). Each name is a file in Pages/, except browser and discord: one window capture
-- element (Pages/capture.lua) serves both. device/TV.lua finds its channels here by name.
return {
    "atari",          -- 1 Atari 800 XL text screen (Systems/Atari.lua)
    "moving_map",     -- 2 moving map, runtime texture mfd1 (render target 2)
    "flir_camera",    -- 3 camera, FLIR pod preset, runtime texture mfd2 (render target 3)
    "forward_camera", -- 4 camera, forward preset
    "fixed_camera",   -- 5 camera, fixed world preset
    "sendepause",     -- 6 test picture
    "dvd",            -- 7 bouncing DVD logo
    "browser",        -- 8 window capture: Browser (static until a frame is live)
    "discord",        -- 9 window capture: Discord
}
