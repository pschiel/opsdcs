-- TV screen page, baked into the indicator's render target by FlyingCarpet::ccBakeIndicator.
-- Indicator schema: $OPSDCS_ROOT/skills/dcs-indicator/references/stubs/indicator.lua
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON

-- Bake only: no direct cockpit/screenspace draw.
purposes = { render_purpose.BAKE }

-- Keep the target updating in external views.
render_target_always = true

page_subsets = {
    LockOn_Options.script_path .. "Displays/TV/indicator/TV_pages.lua",
}

pages = {
    { 1 },
}

init_pageID = 1
