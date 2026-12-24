-- TV camera 1: KITT::ccCamera1 (EFM/src/cockpit/camera.cpp) renders it into render target 5 (mfd4), drawn in the
-- cockpit so that its page keeps using render_target_5 (Camera_page.lua)
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")
indicator_type = indicator_types.COMMON
purposes = { render_purpose.GENERAL }
render_target_always = true
init_pageID = 1
page_subsets = { LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera1_page.lua" }
pages = { { 1 } }
