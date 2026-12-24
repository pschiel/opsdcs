-- Optional 80x80 pixel page for Systems/Pixel_Pattern.lua or Systems/Pixel_Terrain_Map.lua; not in MFD_page_list.lua.
-- Attach to an indicator init script when testing a screen.
-- This test page also requires MFD_OPACITY and PMFD_TEST_PAGE parameters.

dofile(LockOn_Options.common_script_path.."elements_defs.lua")
SetScale(FOV)

-- grid size. affects performance a lot.
local GRID_W = 80
local GRID_H = 80

-- pixel palette. one controller check per color, also affects performance quite a bit.
local PIXEL_PALETTE = {
    {0.10, 0.10, 0.10}, -- 1 dark gray
    {0.45, 0.45, 0.45}, -- 2 gray
    {1.00, 1.00, 1.00}, -- 3 white
    {0.95, 0.00, 0.00}, -- 4 red
    {0.45, 0.00, 0.00}, -- 5 dark red
    {1.00, 0.45, 0.00}, -- 6 orange
    {1.00, 0.90, 0.15}, -- 7 yellow
    {0.00, 0.85, 0.00}, -- 8 green
    {0.00, 0.35, 0.00}, -- 9 dark green
    {0.00, 0.85, 0.85}, -- 10 cyan
    {0.00, 0.15, 0.85}, -- 11 blue
    {0.45, 0.00, 0.85}, -- 12 purple
    {0.35, 0.16, 0.05}, -- 13 brown
    {0.80, 0.55, 0.32}, -- 14 tan
    {1.00, 0.45, 0.70}, -- 15 pink
}

local BLACK_MAT = MakeMaterial(nil, {0, 0, 0, 255})

local xmin = -0.95
local xmax = 0.95
local ymin = -0.95
local ymax = 0.95

local dx = (xmax - xmin) / GRID_W
local dy = (ymax - ymin) / GRID_H

-- parent element
local bg = CreateElement "ceSimple"
bg.name = "bg"
bg.element_params = {"MFD_OPACITY", "PMFD_TEST_PAGE"}
bg.controllers = {
    {"opacity_using_parameter", 0},
    {"parameter_in_range", 1, 0.9, 1.1},
}
Add(bg)

-- one element per pixel
for y = 0, GRID_H - 1 do
    for x = 0, GRID_W - 1 do
        local idx = y * GRID_W + x + 1
        local p = string.format("PX_%05d", idx)

        local x0 = xmin + x * dx
        local y0 = ymax - y * dy
        local x1 = x0 + dx
        local y1 = y0 - dy

        local px = CreateElement "ceMeshPoly"
        px.name = "pixel_" .. idx
        px.primitivetype = "triangles"
        px.material = BLACK_MAT
        px.vertices = {
            {x0, y0, 0},
            {x1, y0, 0},
            {x1, y1, 0},
            {x0, y1, 0},
        }
        px.indices = {0, 1, 2, 2, 3, 0}
        px.collimated = false
        px.parent_element = bg.name
        px.element_params = {p}
        local controllers = {}

        -- colors: one controller check per color
        for color_idx, color in ipairs(PIXEL_PALETTE) do
            controllers[#controllers + 1] = {
                "change_color_when_parameter_equal_to_number",
                0,
                color_idx,
                color[1],
                color[2],
                color[3],
            }
        end
        px.controllers = controllers
        Add(px)
    end
end
