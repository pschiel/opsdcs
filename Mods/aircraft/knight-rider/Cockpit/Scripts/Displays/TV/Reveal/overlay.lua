-- Checkerboard reveal over a TV page, as in the series (Reveal/animation.lua drives it). A fixed grid of black cells;
-- the black area is a rectangle around an end point near the bottom (END_X, END_Y), with a checkerboard band FRINGE
-- cells deep at its edge (Chebyshev rings around the end cell). TV_REVEAL_MODE_PARAM: 1 = in (the black area shrinks
-- into the end point and reveals the page), 2 = out (the page shrinks into it, black closes in from outside), else off.
-- TV_REVEAL_PARAM: progress 1 (start) .. 0 (end); in: 1 = all black, 0 = all open; out: 1 = all open, 0 = all black.
-- Called by TV_pages.lua after all subpages, so it lies on top of them.
local COLS, ROWS = 22, 18    -- cells across and down
local END_X, END_Y = 0.5, 0.83 -- end point: part of the width from the left, of the height from the top
local FRINGE = 3             -- depth of the checkerboard band, cells
local OVERLAP = 0.02         -- part of a cell each quad reaches into its neighbours: no seams

return function(tv)
    local aspect = tv.aspect
    local w, h = 2 / COLS, 2 * aspect / ROWS
    local end_col = math.floor(END_X * COLS)
    local end_row = math.floor(END_Y * ROWS)
    local rings = 0 -- the largest ring
    for col = 0, COLS - 1 do
        for row = 0, ROWS - 1 do
            rings = math.max(rings, math.abs(col - end_col), math.abs(row - end_row))
        end
    end
    -- Progress p as the edge ring R: R = -0.5 at p = 0, all rings plus the band at p = 1
    local span = rings + FRINGE + 1
    local function progress(ring) return (ring + 0.5) / span end

    local material = MakeMaterial(nil, { 0, 0, 0, 255 })
    local count = 0
    local function cell(col, row, mode, lower, upper)
        count = count + 1
        local x1 = -1 + col * w - OVERLAP * w
        local x2 = -1 + (col + 1) * w + OVERLAP * w
        local y1 = aspect - (row + 1) * h - OVERLAP * h
        local y2 = aspect - row * h + OVERLAP * h
        local element = CreateElement "ceMeshPoly"
        element.name = "tv_reveal_" .. count
        element.material = material
        element.primitivetype = "triangles"
        element.vertices = { { x1, y2 }, { x1, y1 }, { x2, y1 }, { x2, y2 } }
        element.indices = default_box_indices
        element.element_params = { TV_REVEAL_MODE_PARAM, TV_REVEAL_PARAM }
        element.controllers = { { "parameter_in_range", 0, mode - 0.5, mode + 0.5 },
            { "parameter_in_range", 1, lower, upper } }
        Add(element)
    end

    for col = 0, COLS - 1 do
        for row = 0, ROWS - 1 do
            local ring = math.max(math.abs(col - end_col), math.abs(row - end_row))
            local checker = (col + row) % 2 == 0 -- black in the band
            -- In: black while the edge ring is outside this cell (checker cells) or the band too (the others)
            cell(col, row, 1, progress(ring + (checker and 0 or FRINGE)), 2)
            -- Out: black once the open area has shrunk inside this cell (the others) or its band (checker cells)
            cell(col, row, 2, -1, progress(ring + (checker and FRINGE or 0)))
        end
    end
end
