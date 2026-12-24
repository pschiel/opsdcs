-- Init script of both TVs. TV_left_init.lua and TV_right_init.lua set TV ("left" or "right") and load this file.
-- KITT::ccBakeIndicator (EFM/src/cockpit/bake_indicator.cpp) renders the page into the render target of the TV
-- (device_init.lua): left mfd0, right mfd1. The liveries put these textures on TV_Screen_Left and TV_Screen_Right.
-- Indicator schema: $OPSDCS_ROOT/skills/dcs-indicator/references/stubs/indicator.lua
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON
purposes = { render_purpose.BAKE } -- only into the render target
render_target_always = true        -- also in the outside views and the mirrors

page_subsets = { LockOn_Options.script_path .. "Displays/TV/TV_" .. TV .. "_pages.lua" }
pages = { { 1 } }
init_pageID = 1
