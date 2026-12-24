dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

indicator_type = indicator_types.COMMON
-- Screenspace overlay in the cockpit view, external views and HUD-only view.
purposes = {
    render_purpose.SCREENSPACE_INSIDE_COCKPIT,
    render_purpose.SCREENSPACE_OUTSIDE_COCKPIT,
    render_purpose.HUD_ONLY_VIEW,
}

page_subsets = { [1] = LockOn_Options.script_path .. "Displays/Telemetry/indicator/Telemetry_page.lua" }
pages = { [1] = { 1 } }
init_pageID = 1

need_to_be_closed = true
