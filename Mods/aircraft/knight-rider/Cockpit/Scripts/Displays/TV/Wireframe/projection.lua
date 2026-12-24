-- Projection of KITT's rotating wireframe (the page: Pages/wireframe.lua), as in the series. Systems/Center_Console.lua
-- loads it and calls update(now) while a TV shows the page. Lines: model.lua (Shapes/Sources/build_kitt_wireframe.py).
--   KITT_WF_<n>_X1, _Y1, _X2, _Y2: both ends of line n on the page (page units, x = -1..1), for Pages/wireframe.lua
-- The car turns about its vertical axis (a turntable); the camera looks at it from a little above, with perspective.
local data = dofile(LockOn_Options.script_path .. "Displays/TV/Wireframe/model.lua")

local TURN_TIME = 9.3         -- s per turn; negative turns the other way
local ELEVATION = math.rad(0)  -- the camera above the car: 0 = from the side, at the height of the car's middle
local DISTANCE = 6.0          -- m from the camera to the middle of the car
local FOCAL = 2.05            -- larger = larger car: half its length is about 2.5 * FOCAL / DISTANCE page units
local OFFSET_Y = -0.05        -- page units: the car a little below the middle
local UPDATE_TIME = 1 / 30    -- s between two updates

local M = {}

-- Middle of the car: center of the points
local min, max = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
for _, p in ipairs(data.points) do
    for i = 1, 3 do
        if p[i] < min[i] then min[i] = p[i] end
        if p[i] > max[i] then max[i] = p[i] end
    end
end
local center = { (min[1] + max[1]) / 2, (min[2] + max[2]) / 2, (min[3] + max[3]) / 2 }

M.count = #data.edges
local handles = {}
for n = 1, M.count do
    local name = string.format("KITT_WF_%03d", n)
    handles[n] = { get_param_handle(name .. "_X1"), get_param_handle(name .. "_Y1"),
        get_param_handle(name .. "_X2"), get_param_handle(name .. "_Y2") }
end

local next_update = 0
local projected = {}

function M.update(now)
    if now < next_update then return end
    next_update = now + UPDATE_TIME
    local yaw = 2 * math.pi * now / TURN_TIME
    local cy, sy = math.cos(yaw), math.sin(yaw)
    local ce, se = math.cos(ELEVATION), math.sin(ELEVATION)
    for i, p in ipairs(data.points) do
        local x, y, z = p[1] - center[1], p[2] - center[2], p[3] - center[3]
        -- Turntable (about +Z), then the camera: on +Y looking towards -Y, tilted down by ELEVATION
        local xr = x * cy - y * sy
        local yr = x * sy + y * cy
        local u = -xr                   -- right on the screen
        local v = z * ce - yr * se      -- up on the screen
        local w = yr * ce + z * se      -- towards the camera
        local scale = FOCAL / (DISTANCE - w)
        projected[i] = { u * scale, v * scale + OFFSET_Y }
    end
    for n, edge in ipairs(data.edges) do
        local a, b, h = projected[edge[1]], projected[edge[2]], handles[n]
        h[1]:set(a[1])
        h[2]:set(a[2])
        h[3]:set(b[1])
        h[4]:set(b[2])
    end
end

return M
