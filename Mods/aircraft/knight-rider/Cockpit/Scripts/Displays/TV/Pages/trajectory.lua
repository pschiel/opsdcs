-- TRAJECTORY GUIDE (button on the roof console): the chart, and KITT's silhouette with its rear end on the chart
-- origin, turned to the line of the selected angle (Trajectory/guide.lua: KITT_TRAJECTORY_ROTATION; + and - on the
-- keypad, Systems/Center_Console.lua). The chart keeps its proportions, so the lines keep their angles; the page
-- around it has the chart's white.
-- Textures: Cockpit/Resources/IndicationTextures/trajectory_guide.png, trajectory_kitt.png (build_trajectory_guide.py,
-- which also prints the pixel numbers below).
local TEXTURES = LockOn_Options.script_path .. "../Resources/IndicationTextures/"
local CHART_SIZE = { 1274, 827 }      -- px
local CHART_ORIGIN = { 128.5, 799 }   -- px: where the lines start
local MARGIN = { 221, 220, 226, 255 } -- the white of the chart
local KITT_SIZE = { 528, 219 }        -- px, with the glow
local KITT_PIVOT = { 64, 161 }        -- px: rear end of the car at the bottom of the wheels
local KITT_LENGTH = 401               -- px: the car without the glow
local CAR_LENGTH = 0.23               -- of the chart width, as in the series

local function quad(name, material, left, bottom, right, top)
    local element = CreateElement "ceTexPoly"
    element.name = name
    element.material = MakeMaterial(TEXTURES .. material, { 255, 255, 255, 255 })
    element.vertices = { { left, top }, { right, top }, { right, bottom }, { left, bottom } }
    element.indices = { 0, 1, 2, 2, 3, 0 }
    element.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
    return element
end

return function(page, tv)
    tv.box(page, -1, -tv.aspect, 1, tv.aspect, MARGIN)

    -- Chart: as large as fits, centered; scale = page units per px
    local scale = math.min(2 / CHART_SIZE[1], 2 * tv.aspect / CHART_SIZE[2])
    local half_width, half_height = CHART_SIZE[1] * scale / 2, CHART_SIZE[2] * scale / 2
    tv.on_page(quad("tv_trajectory_chart", "trajectory_guide.png", -half_width, -half_height, half_width, half_height),
        page)

    -- KITT: vertices around the pivot, which sits on the chart origin
    local k = CAR_LENGTH * CHART_SIZE[1] * scale / KITT_LENGTH
    local kitt = quad("tv_trajectory_kitt", "trajectory_kitt.png", -KITT_PIVOT[1] * k,
        -(KITT_SIZE[2] - KITT_PIVOT[2]) * k, (KITT_SIZE[1] - KITT_PIVOT[1]) * k, KITT_PIVOT[2] * k)
    kitt.init_pos = { -half_width + CHART_ORIGIN[1] * scale, half_height - CHART_ORIGIN[2] * scale }
    kitt.element_params = { TV_PAGE_PARAM, "KITT_TRAJECTORY_ROTATION" }
    kitt.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 }, { "rotate_using_parameter", 1, 1 } }
    Add(kitt)
end
