-- Class: avLuaDevice
-- Optional animated-pattern source for Displays/MFD/Pages/pixel_display.lua; not in device_init.lua.
-- Uses one parameter per pixel and one controller per palette color.

make_default_activity(0.02)

local GRID_W = 80
local GRID_H = 80
local PIXELS = GRID_W * GRID_H

local t = 0.0
local dt = 0.02

local pixel_handles = {}
for i = 1, PIXELS do
    pixel_handles[i] = get_param_handle(string.format("PX_%05d", i))
end

local PALETTE_COLORS = 15

-- vibe coded animated rings, stripes, and palette bands using the indicator's 0..15 values.
local function value_for_cell(x, y, time_s)
    local nx = (x - 1) / (GRID_W - 1)
    local ny = (y - 1) / (GRID_H - 1)

    local cx = 0.5 + 0.30 * math.sin(time_s * 0.8)
    local cy = 0.5 + 0.30 * math.cos(time_s * 1.1)
    local dx = nx - cx
    local dy = ny - cy
    local r = math.sqrt(dx * dx + dy * dy)

    local wave = 0.5 + 0.5 * math.sin(18.0 * r - time_s * 4.0)
    local stripe = 0.5 + 0.5 * math.sin((nx * 18.0 - ny * 13.0) * math.pi + time_s * 2.0)
    local checker = ((x + y + math.floor(time_s * 4.0)) % 2 == 0) and 1 or 0
    local angle = math.atan2(dy, dx)

    if wave < 0.18 and stripe < 0.35 then
        return 0 -- black gaps
    end

    local band = math.floor((wave * 9.0 + stripe * 4.0 + checker * 2.0 + time_s * 1.7) % PALETTE_COLORS) + 1
    local spoke = math.floor(((angle + math.pi) / (2.0 * math.pi)) * PALETTE_COLORS) + 1

    if checker == 1 and wave > 0.62 then
        return band
    end

    if stripe > 0.64 then
        return spoke
    end

    if wave > 0.42 then
        return math.floor((band + spoke) * 0.5)
    end

    return 0 -- black
end

function update()
    t = t + dt

    local idx = 1
    for y = 1, GRID_H do
        for x = 1, GRID_W do
            pixel_handles[idx]:set(value_for_cell(x, y, t))
            idx = idx + 1
        end
    end
end

need_to_be_closed = false
