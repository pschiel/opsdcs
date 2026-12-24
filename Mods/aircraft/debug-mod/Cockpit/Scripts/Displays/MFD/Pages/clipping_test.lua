-- Clipping masks, drawn in the order of the Add calls. BASE is the display level, BASE + 1
-- the window level; each MFD has its own pair (MFD_CLIP_LEVEL, set by its page subset).
-- Result: red and yellow are cut only at the display edge, green shows only outside the
-- window, cyan only inside it.
return function(page, mfd)
    local BASE = MFD_CLIP_LEVEL
    local DISPLAY, WINDOW, SYMBOL = 0.6, 0.4, 0.14 -- half sizes
    local corner = { -DISPLAY, DISPLAY, 0 }        -- window centre: top left display corner

    local function square(name, half, pos, rgba, relation, level, visible)
        local element = CreateElement "ceMeshPoly"
        element.name = "clip_" .. name
        element.primitivetype = "triangles"
        element.vertices = { { -half, half }, { -half, -half }, { half, -half }, { half, half } }
        element.indices = default_box_indices
        element.init_pos = pos
        element.material = MakeMaterial(nil, rgba)
        element.h_clip_relation = relation
        element.level = level
        element.isvisible = visible ~= false
        mfd.on_page(element, page)
    end

    local clip = h_clip_relations

    -- Display area: level = BASE on all its pixels. Masks are drawn grey here to show them;
    -- set isvisible = false on real masks.
    square("display", DISPLAY, { 0, 0, 0 }, { 8, 8, 8, 255 }, clip.REWRITE_LEVEL, BASE)

    -- Red: inside the display only. The window below comes later and does not affect it.
    square("before_window", SYMBOL, { -0.6, 0.2, 0 }, { 255, 0, 0, 255 }, clip.COMPARE, BASE)

    -- Window: BASE -> BASE + 1 where it overlaps the display; its part outside is not drawn.
    square("window", WINDOW, corner, { 40, 40, 40, 128 }, clip.INCREASE_IF_LEVEL, BASE)

    -- Green: BASE = display without the window (occultation). Cyan: BASE + 1 = window only.
    square("outside_window", SYMBOL, { -0.2, 0.2, 0 }, { 0, 255, 0, 255 }, clip.COMPARE, BASE)
    square("inside_window", SYMBOL, { -0.2, 0.6, 0 }, { 0, 255, 255, 255 }, clip.COMPARE, BASE + 1)

    -- Remove the window: same shape and position, its raised level, BASE + 1 -> BASE.
    square("remove_window", WINDOW, corner, { 0, 0, 0, 255 }, clip.DECREASE_IF_LEVEL, BASE + 1, false)

    -- Yellow: inside the display only, over the removed window.
    square("after_window", SYMBOL, corner, { 255, 255, 0, 255 }, clip.COMPARE, BASE)
end
