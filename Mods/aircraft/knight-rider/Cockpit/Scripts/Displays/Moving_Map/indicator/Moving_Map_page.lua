-- Own page of the native map indicator: its render target over the whole page while KITT_MAP_ACTIVE is set (as in the
-- Flying Carpet).
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local aspect = GetAspect()
local picture = CreateElement "ceTexPoly"
picture.name = "map_render_target"
picture.vertices = { { -1, aspect }, { 1, aspect }, { 1, -aspect }, { -1, -aspect } }
picture.indices = { 0, 1, 2, 2, 3, 0 }
picture.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
picture.material = "render_target_7"
picture.collimated = false
picture.element_params = { "KITT_MAP_ACTIVE" }
picture.controllers = { { "parameter_in_range", 0, 0.9, 1.1 } }
Add(picture)
