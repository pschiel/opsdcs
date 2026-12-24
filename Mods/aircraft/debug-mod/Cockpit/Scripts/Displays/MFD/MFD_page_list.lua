-- Pages of the three MFDs, in order: the position is the page number (DEBUG_MOD_MFD_L/C/R_PAGE, stepped by the front
-- panel switches C_Switch_1..3 in Systems/Front_Panel.lua, which finds its start pages here by name). Each name is a
-- file in Pages/.
return {
    "home",              -- text: Systems/Status_Pages.lua
    "electric",          -- text: Systems/Electrics.lua
    "intercom",          -- text: Systems/Status_Pages.lua
    "radios",            -- text: Systems/Front_Panel.lua
    "flight",            -- text: Systems/Status_Pages.lua
    "attitude",          -- text: Systems/Status_Pages.lua (ADI, compass)
    "weapons",           -- text: Systems/Weapons.lua
    "rwr",               -- text: Sensors/RWR.lua
    "radar",             -- text: Sensors/Radar.lua
    "panel",             -- text: Systems/Status_Pages.lua
    "sync",              -- text: Systems/Status_Pages.lua
    "suspension",        -- text: Systems/Suspension_Telemetry.lua
    "color_calibration", -- graphic tests
    "texture_test",
    "line_test",
    "clipping_test",
    "ground_radar",      -- pictures: EFM/src/cockpit/ground_radar.cpp, air_radar_pages.cpp (radar_texture.cpp)
    "air_radar_azel",
    "air_radar_sa",
    "air_radar_side",
}
