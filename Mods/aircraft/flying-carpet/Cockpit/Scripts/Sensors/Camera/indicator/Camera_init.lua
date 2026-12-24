-- Camera: FlyingCarpet::ccCamera renders the camera into render target 3
-- (runtime texture mfd2); the TV screen page shows it on channels 3, 4 and 5.
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON

-- Drawn in the cockpit so its page keeps using render_target_3: DCS refreshes the
-- camera target only while something draws with that material. The page is a
-- tiny quad; the picture itself reaches the TV through mfd2.
purposes = { render_purpose.GENERAL }

render_target_always = true

init_pageID = 1
page_subsets = {
    LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera_page.lua",
}
pages = {
    { 1 },
}
