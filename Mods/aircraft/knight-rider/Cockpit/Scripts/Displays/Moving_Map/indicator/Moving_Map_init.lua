-- Moving map: KITT::ccMap (EFM/src/cockpit/moving_map.cpp) renders the map into render target 7 (mfd6); the TV page
-- Displays/TV/Pages/map.lua shows it.
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON
purposes = { render_purpose.BAKE } -- no direct cockpit draw: the TV page uses the render target
render_target_always = true

init_pageID = 1
page_subsets = { LockOn_Options.script_path .. "Displays/Moving_Map/indicator/Moving_Map_page.lua" }
pages = { { 1 } }
