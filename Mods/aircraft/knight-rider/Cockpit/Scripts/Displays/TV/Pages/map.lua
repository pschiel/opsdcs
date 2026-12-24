-- Moving map (Displays/Moving_Map: render target 7, the runtime texture mfd6) over the whole page, north up, with a
-- small cross at its centre, and KITT's route over it (Displays/Moving_Map/route.lua: KITT_ROUTE_*) with a box at its
-- end, and KITT as a small side view from the Trajectory Guide (KITT_MAP_KITT_*, Displays/Moving_Map/control.lua: where
-- KITT is, turned to its heading, mirrored heading west). Keys on the center console: Displays/Moving_Map/control.lua,
-- OK, CL and A: route.lua.
local CROSS, LINE = 0.04, 0.004 -- page units: half length and width of the centre cross
local CROSS_COLOR = { 255, 60, 40, 255 }
local ROUTE_WIDTH = 0.12        -- line width (as on the wireframe page; DCS draws it much thinner than page units)
local ROUTE_COLOR = { 230, 20, 20, 255 }
local TARGET = 0.025            -- page units: half size of the box at the end of the route
local LINES = 300               -- as route.lua
-- KITT: the Trajectory Guide's side view (Pages/trajectory.lua), the car this long; turned about the car's middle
local KITT_TEXTURE = LockOn_Options.script_path .. "../Resources/IndicationTextures/trajectory_kitt.png"
local KITT_SIZE = { 528, 219 }  -- px, with the glow
local KITT_MIDDLE = { 264, 110 } -- px: the middle of the car
local KITT_LENGTH_PX = 401       -- px: the car without the glow
local KITT_LENGTH = 0.27        -- page units

return function(page, tv)
    local picture = CreateElement "ceTexPoly"
    picture.name = "tv_map"
    picture.material = MakeMaterial("mfd6", { 255, 255, 255, 255 })
    picture.vertices = { { -1, tv.aspect }, { 1, tv.aspect }, { 1, -tv.aspect }, { -1, -tv.aspect } }
    picture.indices = { 0, 1, 2, 2, 3, 0 }
    picture.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
    tv.on_page(picture, page)

    -- Route: LINES pieces, piece n shown while KITT_ROUTE_COUNT reaches it
    local route_material = MakeMaterial(nil, ROUTE_COLOR)
    for n = 1, LINES do
        local p = string.format("KITT_ROUTE_%03d", n)
        local line = CreateElement "ceSimpleLineObject"
        line.name = string.format("tv_map_route_%03d", n)
        line.material = route_material
        line.width = ROUTE_WIDTH * GetScale()
        line.vertices = { { 0, 0 }, { 0, 0 } }
        line.element_params = { TV_PAGE_PARAM, "KITT_ROUTE_COUNT", p .. "_X1", p .. "_Y1", p .. "_X2", p .. "_Y2" }
        line.controllers = {
            { "parameter_in_range", 0, page - 0.1, page + 0.1 },
            { "parameter_in_range", 1, n - 0.5, 100000 },
            { "line_object_set_point_using_parameters", 0, 2, 3, GetScale(), GetScale() },
            { "line_object_set_point_using_parameters", 1, 4, 5, GetScale(), GetScale() },
        }
        Add(line)
    end
    -- The end of the route: a hollow box
    local box = CreateElement "ceMeshPoly"
    box.name = "tv_map_route_target"
    box.material = route_material
    box.primitivetype = "triangles"
    local o, i = TARGET, TARGET - 2 * LINE
    box.vertices = { { -o, o }, { o, o }, { o, -o }, { -o, -o }, { -i, i }, { i, i }, { i, -i }, { -i, -i } }
    box.indices = { 0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7 }
    box.element_params = { TV_PAGE_PARAM, "KITT_ROUTE_COUNT", "KITT_ROUTE_TARGET_X", "KITT_ROUTE_TARGET_Y" }
    box.controllers = {
        { "parameter_in_range", 0, page - 0.1, page + 0.1 },
        { "parameter_in_range", 1, 0.5, 100000 },
        { "move_left_right_using_parameter", 2, GetScale() },
        { "move_up_down_using_parameter", 3, GetScale() },
    }
    Add(box)

    tv.box(page, -CROSS, -LINE / 2, CROSS, LINE / 2, CROSS_COLOR)
    tv.box(page, -LINE / 2, -CROSS, LINE / 2, CROSS, CROSS_COLOR)

    -- KITT, over the cross: once as drawn (heading east) and once mirrored (heading west)
    local k = KITT_LENGTH / KITT_LENGTH_PX
    local left, right = -KITT_MIDDLE[1] * k, (KITT_SIZE[1] - KITT_MIDDLE[1]) * k
    local top, bottom = KITT_MIDDLE[2] * k, -(KITT_SIZE[2] - KITT_MIDDLE[2]) * k
    local kitt_material = MakeMaterial(KITT_TEXTURE, { 255, 255, 255, 255 })
    for mirror = 0, 1 do
        local car = CreateElement "ceTexPoly"
        car.name = "tv_map_kitt_" .. mirror
        car.material = kitt_material
        car.vertices = { { left, top }, { right, top }, { right, bottom }, { left, bottom } }
        car.indices = { 0, 1, 2, 2, 3, 0 }
        car.tex_coords = mirror == 0 and { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
            or { { 1, 0 }, { 0, 0 }, { 0, 1 }, { 1, 1 } }
        car.element_params = { TV_PAGE_PARAM, "KITT_MAP_KITT_MIRROR", "KITT_MAP_KITT_X", "KITT_MAP_KITT_Y",
            "KITT_MAP_KITT_ROTATION" }
        car.controllers = {
            { "parameter_in_range", 0, page - 0.1, page + 0.1 },
            { "parameter_in_range", 1, mirror - 0.5, mirror + 0.5 },
            { "move_left_right_using_parameter", 2, GetScale() },
            { "move_up_down_using_parameter", 3, GetScale() },
            { "rotate_using_parameter", 4, 1 },
        }
        Add(car)
    end

end
