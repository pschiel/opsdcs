-- Own page of the native camera indicator: a tiny quad with render_target_3 at the
-- screen centre while CAM_ACTIVE is set, which keeps DCS rendering the camera
-- target. Too small to see; the TV screen page shows the picture.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetScale(FOV)

local SIZE = 0.001
local picture = CreateElement "ceTexPoly"
picture.name = "camera_render_target"
picture.vertices = { { -SIZE, SIZE }, { SIZE, SIZE }, { SIZE, -SIZE }, { -SIZE, -SIZE } }
picture.indices = { 0, 1, 2, 2, 3, 0 }
picture.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
picture.material = "render_target_3"
picture.collimated = false
picture.element_params = { "CAM_ACTIVE" }
picture.controllers = { { "parameter_in_range", 0, 0.9, 1.1 } }
Add(picture)
