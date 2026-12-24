-- Page of a camera indicator (Camera1_page.lua, Camera2_page.lua): a tiny quad with the camera's own render target
-- while the camera is active. DCS renders a camera target only while something draws with its render_target_K
-- material; the TV pages show the picture through mfdN (tv.camera in Displays/TV/TV_helpers.lua).
--   dofile(LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera_page.lua")("render_target_5", "KITT_CAM1_ACTIVE")
return function(material, active)
    dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
    SetScale(FOV)
    local SIZE = 0.001
    local picture = CreateElement "ceTexPoly"
    picture.name = "camera_render_target"
    picture.vertices = { { -SIZE, SIZE }, { SIZE, SIZE }, { SIZE, -SIZE }, { -SIZE, -SIZE } }
    picture.indices = { 0, 1, 2, 2, 3, 0 }
    picture.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
    picture.material = material
    picture.element_params = { active }
    picture.controllers = { { "parameter_in_range", 0, 0.9, 1.1 } }
    Add(picture)
end
