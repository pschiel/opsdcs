-- All LCDs on one page: KITT::ccBakeIndicator (EFM) bakes it into render target 3 (mfd2), the quads of the LCDs in
-- both models show their regions of it (Shapes/Sources/build_kitt_displays.py, add_lcds). The liveries map mfd2.
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON
purposes = { render_purpose.BAKE } -- only into the render target
render_target_always = true        -- also in the outside views and the mirrors
geometry = { Width = 0.2, Height = 0.2 } -- square page, metres: LCD_HALF in build_kitt_displays.py

page_subsets = { LockOn_Options.script_path .. "Displays/LCD/LCD_page.lua" }
pages = { { 1 } }
init_pageID = 1
