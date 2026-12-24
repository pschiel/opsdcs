-- Radar scope of the TV (Pages/radar.lua draws it, Radar/scope.lua moves the sweep and the dots): a top-down view
-- (PPI), KITT in the middle, ahead up; across = miles to the right, up = miles ahead. The ellipse is the range at the
-- selected edge in every direction (its two half axes are drawn with their own scales). Shared by both, so they agree.
-- + and - on the keypad (Systems/Center_Console.lua) step through RANGES: KITT_RADAR_RANGE_INDEX.
return {
    RANGES = { 5, 10, 25, 50, 100 }, -- miles at the ellipse
    DEFAULT_RANGE = 3,           -- index in RANGES at the mission start
    DIVISIONS = 5,               -- grid lines divide each half axis into this many parts; the scales label all but the edge
    DOTS = 12,                   -- most aircraft on the scope at once
    SWEEP_TIME = 3.0,            -- s per turn of the sweep (clockwise from ahead)
    -- Dot brightness after the sweep passed it, as part of a turn: up to each limit, level 3, 2, else 1
    FADE = { 0.25, 0.6 },
}
