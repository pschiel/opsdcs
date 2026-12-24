-- KITT's rotating wireframe. Systems/Center_Console.lua computes both ends of every line while a TV shows this page
-- (Wireframe/projection.lua: KITT_WF_<n>_X1, _Y1, _X2, _Y2 in page units); the lines: Wireframe/model.lua.
local COLORS = { { 105, 135, 255 }, { 255, 70, 50 } } -- 1 = body (blue), 2 = interior (red)
local WIDTH = 0.1 -- page units

return function(page, tv)
    local data = dofile(LockOn_Options.script_path .. "Displays/TV/Wireframe/model.lua")
    local materials = {}
    for color, rgb in ipairs(COLORS) do
        materials[color] = MakeMaterial(nil, { rgb[1], rgb[2], rgb[3], 255 })
    end
    for n, edge in ipairs(data.edges) do
        local p = string.format("KITT_WF_%03d", n)
        local line = CreateElement "ceSimpleLineObject"
        line.name = string.format("tv_wireframe_%03d", n)
        line.material = materials[edge[3]]
        line.width = WIDTH * GetScale()
        line.vertices = { { 0, 0 }, { 0, 0 } }
        line.element_params = { TV_PAGE_PARAM, p .. "_X1", p .. "_Y1", p .. "_X2", p .. "_Y2" }
        line.controllers = {
            { "parameter_in_range", 0, page - 0.1, page + 0.1 },
            { "line_object_set_point_using_parameters", 0, 1, 2, GetScale(), GetScale() },
            { "line_object_set_point_using_parameters", 1, 3, 4, GetScale(), GetScale() },
        }
        Add(line)
    end
end
