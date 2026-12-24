-- TEMPORARY test page, to tune the screens: thin border at the page edge, lines every 0.2 page units, center cross,
-- labels, corner marks.
return function(page, tv)
    local aspect = tv.aspect
    local GRID, LINE = { 90, 90, 90, 255 }, 0.006
    for x = -1, 1.001, 0.2 do
        tv.box(page, x - LINE / 2, -aspect, x + LINE / 2, aspect, GRID)
    end
    for y = 0, aspect, 0.2 do
        tv.box(page, -1, y - LINE / 2, 1, y + LINE / 2, GRID)
        tv.box(page, -1, -y - LINE / 2, 1, -y + LINE / 2, GRID)
    end
    local EDGE, CROSS = { 255, 255, 255, 255 }, { 255, 60, 40, 255 }
    tv.box(page, -1, aspect - 0.012, 1, aspect, EDGE)
    tv.box(page, -1, -aspect, 1, -aspect + 0.012, EDGE)
    tv.box(page, -1, -aspect, -0.988, aspect, EDGE)
    tv.box(page, 0.988, -aspect, 1, aspect, EDGE)
    tv.box(page, -0.15, -0.006, 0.15, 0.006, CROSS)
    tv.box(page, -0.006, -0.15, 0.006, 0.15, CROSS)
    for x = -0.8, 0.81, 0.4 do
        tv.label(page, string.format("%.1f", x), x, 0.06, 0.06, FONT_TV_WHITE)
    end
    for y = 0.4, aspect, 0.4 do
        tv.label(page, string.format("%.1f", y), 0.05, y, 0.06, FONT_TV_WHITE, "LeftCenter")
        tv.label(page, string.format("%.1f", -y), 0.05, -y, 0.06, FONT_TV_WHITE, "LeftCenter")
    end
    tv.label(page, "TL", -0.96, aspect - 0.07, 0.08, FONT_TV_WHITE, "LeftCenter")
    tv.label(page, "TR", 0.96, aspect - 0.07, 0.08, FONT_TV_WHITE, "RightCenter")
    tv.label(page, "BL", -0.96, -aspect + 0.07, 0.08, FONT_TV_WHITE, "LeftCenter")
    tv.label(page, "BR", 0.96, -aspect + 0.07, 0.08, FONT_TV_WHITE, "RightCenter")
    tv.label(page, string.format("ASPECT %.3f", aspect), 0, -0.25, 0.06, FONT_TV_WHITE)
end
