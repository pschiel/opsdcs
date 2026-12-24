-- Moving map: FlyingCarpet::ccMap renders the map into render target 2
-- (material render_target_2); the TV screen page shows it on channel 2.
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON

-- No direct cockpit draw: the TV screen page consumes the render target.
purposes = { render_purpose.BAKE }

render_target_always = true

init_pageID = 1
page_subsets = {
    LockOn_Options.script_path .. "Displays/Moving_Map/indicator/Moving_Map_page.lua",
}
pages = {
    { 1 },
}
