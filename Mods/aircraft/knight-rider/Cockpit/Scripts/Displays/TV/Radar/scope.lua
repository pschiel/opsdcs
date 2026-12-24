-- Sweep and dots of the radar scope (the page: Pages/radar.lua; sizes: Radar/layout.lua). Systems/Center_Console.lua
-- loads it and calls update(now) while a TV shows the page. Dot positions are in parts of the ellipse's half axes
-- (-1..1, + right / ahead); the page scales them.
--   KITT_RADAR_SWEEP: angle of the sweep, rad, clockwise from ahead
--   KITT_RADAR_RANGE_INDEX: the range of the scope, index in layout.RANGES (zoom(), + and - on the keypad)
--   KITT_RADAR_DOT_<nn>_X, _Y, _LEVEL: aircraft nn (Sensors/radar_returns.lua, friendlies too); level 0 = not shown,
--   3 = just painted by the sweep, then 2 and 1 (layout.FADE)
local layout = dofile(LockOn_Options.script_path .. "Displays/TV/Radar/layout.lua")
local radar_returns = dofile(LockOn_Options.script_path .. "Sensors/radar_returns.lua")

local MILE = 1609.344      -- m
local UPDATE_TIME = 1 / 30 -- s between two updates of the sweep and the dot levels
local READ_TIME = 0.5      -- s between two reads of the radar returns

local M = {}

local sweep_param = get_param_handle("KITT_RADAR_SWEEP")
local range_param = get_param_handle("KITT_RADAR_RANGE_INDEX")
local range_index = layout.DEFAULT_RANGE
range_param:set(range_index)
local dots = {}
for n = 1, layout.DOTS do
    local prefix = string.format("KITT_RADAR_DOT_%02d_", n)
    dots[n] = { x = get_param_handle(prefix .. "X"), y = get_param_handle(prefix .. "Y"),
        level = get_param_handle(prefix .. "LEVEL") }
    dots[n].level:set(0)
end

local next_update, next_read = 0, 0
local shown = {} -- { x, y, angle (its direction, clockwise from ahead, rad) } of the aircraft inside the ellipse

local function read()
    shown = {}
    for _, a in ipairs(radar_returns.aircraft(true)) do
        local edge = a.range / MILE / layout.RANGES[range_index]
        if edge <= 1 and #shown < layout.DOTS then
            shown[#shown + 1] = { x = edge * math.sin(a.azimuth), y = edge * math.cos(a.azimuth),
                angle = a.azimuth % (2 * math.pi) }
        end
    end
end

-- Zoom: step -1 = in (shorter range), 1 = out. False at the end of the ranges.
function M.zoom(step)
    local next_index = range_index + step
    if not layout.RANGES[next_index] then return false end
    range_index = next_index
    range_param:set(range_index)
    next_read = 0 -- the dots at the new scale at once
    return true
end

function M.update(now)
    if now < next_update then return end
    next_update = now + UPDATE_TIME
    if now >= next_read then
        next_read = now + READ_TIME
        read()
    end
    local sweep = 2 * math.pi * ((now / layout.SWEEP_TIME) % 1)
    sweep_param:set(sweep)
    for n, dot in ipairs(dots) do
        local a = shown[n]
        if a then
            local since = ((sweep - a.angle) / (2 * math.pi)) % 1 -- part of a turn since the sweep passed it
            dot.x:set(a.x)
            dot.y:set(a.y)
            dot.level:set(since < layout.FADE[1] and 3 or since < layout.FADE[2] and 2 or 1)
        else
            dot.level:set(0)
        end
    end
end

return M
