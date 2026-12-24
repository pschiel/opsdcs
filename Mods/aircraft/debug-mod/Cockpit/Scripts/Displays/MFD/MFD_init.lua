-- Settings of all three MFDs; MFD_left_init.lua, MFD_center_init.lua and MFD_right_init.lua load it, then set their
-- viewport and page subset. Each MFD shows the shared page set (MFD_pages.lua) through one page subset.
dofile(LockOn_Options.common_script_path .. "devices_defs.lua")

-- Standard cockpit indicator type, drawn in the general cockpit view.
indicator_type = indicator_types.COMMON
purposes = { render_purpose.GENERAL }

-- Line shader settings for the line test page (Pages/line_test.lua).
shaderLineParamsUpdatable = true
shaderLineDefaultThickness = 1.0
shaderLineDefaultFuzziness = 0.0
shaderLineDrawAsWire = false
shaderLineUseSpecularPass = false

-- Monitor export: update_screenspace_diplacement, try_find_assigned_viewport.
dofile(LockOn_Options.common_script_path .. "ViewportHandling.lua")

-- One indicator page holds the whole page set: every page stays loaded, gated on the MFD's page parameter.
pages = { { 1 } }
init_pageID = 1
