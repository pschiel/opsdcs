-- TEMPORARY test page: color bars (white, yellow, cyan, green, magenta, red, blue), then 8 gray steps from white to
-- black.
return function(page, tv)
    local aspect = tv.aspect
    local BARS = { { 255, 255, 255 }, { 255, 255, 0 }, { 0, 255, 255 }, { 0, 255, 0 }, { 255, 0, 255 }, { 255, 0, 0 },
        { 0, 0, 255 } }
    for index, color in ipairs(BARS) do
        local x = -1 + (index - 1) * 2 / #BARS
        tv.box(page, x, -aspect / 3, x + 2 / #BARS, aspect, { color[1], color[2], color[3], 255 })
    end
    for step = 0, 7 do
        local gray = math.floor(255 * (1 - step / 7) + 0.5)
        tv.box(page, -1 + step * 0.25, -aspect, -1 + (step + 1) * 0.25, -aspect / 3, { gray, gray, gray, 255 })
    end
end
