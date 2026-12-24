-- Class: avLuaDevice
-- Optional terrain-map source for Displays/MFD/Pages/pixel_display.lua; not in device_init.lua.
-- Enable only one PX_* source at a time; Pixel_Pattern.lua writes the same parameters.

local Terrain = require("terrain")
local sensor_data = get_base_data()

local GRID_W = 80
local GRID_H = 80
local PIXELS = GRID_W * GRID_H
local CELL_SIZE_M = 100.0
local UPDATE_DT = 0.02
local LAND_COLOR_START = 5
local LAND_COLOR_END = 15
local LAND_HEIGHT_STEP_M = 20.0

make_default_activity(UPDATE_DT)

local pixel_handles = {}
local last_pixels = {}
for i = 1, PIXELS do
    pixel_handles[i] = get_param_handle(string.format("PX_%05d", i))
    last_pixels[i] = -1
end

local function set_pixel(index, value)
    if last_pixels[index] ~= value then
        pixel_handles[index]:set(value)
        last_pixels[index] = value
    end
end

local function get_own_map_point()
    local a, b, c = sensor_data.getSelfCoordinates()

    if type(a) == "table" then
        return a.x or a[1] or 0, a.z or a.y or a[3] or a[2] or 0
    end

    return a or 0, c or b or 0
end

local function clamp(value, min_value, max_value)
    if value < min_value then
        return min_value
    elseif value > max_value then
        return max_value
    end

    return value
end

local function land_height_to_color(height_m)
    local band = math.floor(math.max(height_m or 0, 0) / LAND_HEIGHT_STEP_M)
    return clamp(LAND_COLOR_START + band, LAND_COLOR_START, LAND_COLOR_END)
end

local function surface_to_color(surface_type, height_m)
    if surface_type == "land" then
        return land_height_to_color(height_m)
    elseif surface_type == "sea" then
        return 2 -- dark blue
    elseif surface_type == "river" then
        return 3 -- light blue
    elseif surface_type == "lake" then
        return 4 -- medium blue
    end

    return 1 -- gray: unknown/unmapped surface type
end

local function get_surface_color(map_x, map_y)
    local surface_type = Terrain.GetSurfaceType(map_x, map_y)
    local height_m = Terrain.GetHeight(map_x, map_y)
    return surface_to_color(surface_type, height_m)
end

function update()
    local center_x, center_y = get_own_map_point()
    local idx = 1

    for y = 1, GRID_H do
        local north_offset = ((GRID_H + 1) * 0.5 - y) * CELL_SIZE_M

        for x = 1, GRID_W do
            local east_offset = (x - (GRID_W + 1) * 0.5) * CELL_SIZE_M
            local map_x = center_x + north_offset
            local map_y = center_y + east_offset
            set_pixel(idx, get_surface_color(map_x, map_y))
            idx = idx + 1
        end
    end
end

need_to_be_closed = false
