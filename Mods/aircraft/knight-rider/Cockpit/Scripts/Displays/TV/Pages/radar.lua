-- Radar scope, oldschool as in the series: a top-down view (PPI) in a blue ellipse with a green grid, KITT in the
-- middle and ahead up; the scales at the top (miles left and right) and the right (miles ahead and behind); a white
-- sweep turning clockwise with a fading trail, and the aircraft of KITT's radar as white dots that light up when the
-- sweep passes them. Ranges in miles (+ and - on the keypad zoom): Radar/layout.lua; the sweep and the dots move by
-- Radar/scope.lua (Systems/Center_Console.lua, while a TV shows this page).
local CENTER = { -0.08, -0.07 }  -- page units: the middle of the ellipse
local HALF_WIDTH = 0.74          -- page units, half axis across
local TOP_ROOM = 0.2             -- page units above the ellipse: the azimuth scale
local RING, LINE = 0.014, 0.007  -- page units: ellipse and grid line widths
local SWEEP_WIDTH = 0.011        -- page units: the bright bar
local TRAIL = math.rad(60)       -- the fading trail behind the sweep ...
local TRAIL_STEPS = 20           -- ... in this many wedges
local TRAIL_ALPHA = 110          -- of the wedge right behind the bar, down to 0 at the end
local DOT, GLOW = 0.022, 0.05    -- page units: radius of a dot and of its glow
local LABEL = 0.065              -- page units: text height
local SEGMENTS = 96              -- of the ellipse
local CLIP_LEVEL = 3             -- stencil level inside the ellipse: the sweep is cut at its edge
local BACKGROUND = { 8, 10, 12, 255 }
local GREEN = { 60, 220, 70, 255 }
local BLUE = { 120, 200, 255, 255 }
local WHITE = { 255, 255, 255, 255 }
local DOT_ALPHA = { 90, 170, 255 }  -- dot level 1, 2, 3
local GLOW_ALPHA = { 20, 45, 90 }

return function(page, tv)
    local layout = dofile(LockOn_Options.script_path .. "Displays/TV/Radar/layout.lua")
    local cx, cy = CENTER[1], CENTER[2]
    local a = HALF_WIDTH
    -- Half axis up: the ellipse leaves TOP_ROOM for the scale at the top, and a small margin at the bottom
    local b = math.min(tv.aspect - TOP_ROOM - cy, tv.aspect + cy - 0.04)
    local count = 0
    local materials = {}
    local function material(color)
        local key = table.concat(color, ",")
        materials[key] = materials[key] or MakeMaterial(nil, color)
        return materials[key]
    end
    -- A mesh on this page; extra: more fields (params and controllers after the page's, clipping)
    local function mesh(vertices, indices, color, extra)
        count = count + 1
        local element = CreateElement "ceMeshPoly"
        element.name = "tv_radar_" .. count
        element.material = material(color)
        element.primitivetype = "triangles"
        element.vertices = vertices
        element.indices = indices
        extra = extra or {}
        local params, controllers = { TV_PAGE_PARAM }, { { "parameter_in_range", 0, page - 0.1, page + 0.1 } }
        for _, p in ipairs(extra.params or {}) do params[#params + 1] = p end
        for _, c in ipairs(extra.controllers or {}) do controllers[#controllers + 1] = c end
        element.element_params, element.controllers = params, controllers
        for _, field in ipairs({ "init_pos", "h_clip_relation", "level", "isvisible" }) do
            if extra[field] ~= nil then element[field] = extra[field] end
        end
        Add(element)
    end
    -- Grid line k of the divisions (-DIVISIONS..DIVISIONS, 0 = the middle) across and up
    local function x_of(k) return cx + k / layout.DIVISIONS * a end
    local function y_of(k) return cy + k / layout.DIVISIONS * b end
    local inner = layout.DIVISIONS - 1
    -- Ellipse outline points: half axes plus d
    local function ellipse(d, i)
        local t = 2 * math.pi * i / SEGMENTS
        return { cx + (a + d) * math.sin(t), cy + (b + d) * math.cos(t) }
    end

    tv.box(page, -1, -tv.aspect, 1, tv.aspect, BACKGROUND)

    -- Grid: the divisions, inside the ellipse
    for k = -inner, inner do
        local x = x_of(k)
        local h = b * math.sqrt(math.max(0, 1 - ((x - cx) / a) ^ 2))
        tv.box(page, x - LINE / 2, cy - h, x + LINE / 2, cy + h, GREEN)
        local y = y_of(k)
        local w = a * math.sqrt(math.max(0, 1 - ((y - cy) / b) ^ 2))
        tv.box(page, cx - w, y - LINE / 2, cx + w, y + LINE / 2, GREEN)
    end

    -- Mask: the inside of the ellipse gets CLIP_LEVEL (invisible), the sweep is drawn only there
    local fill, fill_indices = { { cx, cy } }, {}
    for i = 0, SEGMENTS do
        fill[#fill + 1] = ellipse(0, i)
        if i > 0 then
            for _, k in ipairs({ 0, i, i + 1 }) do fill_indices[#fill_indices + 1] = k end
        end
    end
    mesh(fill, fill_indices, { 0, 0, 0, 255 },
        { h_clip_relation = h_clip_relations.REWRITE_LEVEL, level = CLIP_LEVEL, isvisible = false })

    -- Sweep: a fading trail of wedges behind a bright bar, all turned by KITT_RADAR_SWEEP (clockwise from ahead) and
    -- long enough for the whole ellipse; the mask cuts them at its edge
    local length = math.max(a, b) * 1.05
    local turn = { params = { "KITT_RADAR_SWEEP" }, controllers = { { "rotate_using_parameter", 1, -1 } },
        init_pos = { cx, cy }, h_clip_relation = h_clip_relations.COMPARE, level = CLIP_LEVEL }
    local step = TRAIL / TRAIL_STEPS
    for k = 1, TRAIL_STEPS do
        local t1, t2 = -(k - 1) * step, -k * step
        local alpha = math.floor(TRAIL_ALPHA * (1 - (k - 1) / TRAIL_STEPS) + 0.5)
        mesh({ { 0, 0 }, { length * math.sin(t1), length * math.cos(t1) }, { length * math.sin(t2), length * math.cos(t2) } },
            { 0, 1, 2 }, { 255, 255, 255, alpha }, turn)
    end
    local half = SWEEP_WIDTH / 2
    mesh({ { -half, 0 }, { -half, length }, { half, length }, { half, 0 } }, default_box_indices, WHITE, turn)

    -- Ellipse: a ring of quads, over the sweep
    local ring, ring_indices = {}, {}
    for i = 0, SEGMENTS do
        ring[#ring + 1] = ellipse(-RING / 2, i)
        ring[#ring + 1] = ellipse(RING / 2, i)
        if i > 0 then
            local p = 2 * (i - 1)
            for _, k in ipairs({ p, p + 1, p + 3, p, p + 3, p + 2 }) do ring_indices[#ring_indices + 1] = k end
        end
    end
    mesh(ring, ring_indices, BLUE)

    -- Scales: miles left and right over the ellipse, ahead and behind right of it (absolute, as in the series); one
    -- set per range, shown while KITT_RADAR_RANGE_INDEX has its index
    local function label(value, x, y, alignment, index)
        count = count + 1
        local text = CreateElement "ceStringPoly"
        text.name = "tv_radar_" .. count
        text.material = FONT_TV_WHITE
        text.stringdefs = { LABEL * GetScale(), LABEL * DS_DIGI_ASPECT * GetScale(), 0, 0 }
        text.alignment = alignment
        text.init_pos = { x, y }
        text.value = value
        text.element_params = { TV_PAGE_PARAM, "KITT_RADAR_RANGE_INDEX" }
        text.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 },
            { "parameter_in_range", 1, index - 0.1, index + 0.1 } }
        Add(text)
    end
    for index, range in ipairs(layout.RANGES) do
        for k = -inner, inner do
            local value = string.format("%g", range * math.abs(k) / layout.DIVISIONS)
            label(value, x_of(k), cy + b + TOP_ROOM / 2, "CenterCenter", index)
            label(value, cx + a + 0.06, y_of(k), "LeftCenter", index)
        end
    end
    -- Dots: a disc with a glow, one element per brightness level, moved to KITT_RADAR_DOT_<nn>_X, _Y
    local function disc(radius)
        local v, ix = { { 0, 0 } }, {}
        for i = 0, 15 do
            local t = 2 * math.pi * i / 16
            v[#v + 1] = { radius * math.sin(t), radius * math.cos(t) }
            for _, k in ipairs({ 0, i + 1, (i + 1) % 16 + 1 }) do ix[#ix + 1] = k end
        end
        return v, ix
    end
    local glow_v, glow_i = disc(GLOW)
    local dot_v, dot_i = disc(DOT)
    for n = 1, layout.DOTS do
        local prefix = string.format("KITT_RADAR_DOT_%02d_", n)
        for level = 1, 3 do
            local extra = { params = { prefix .. "LEVEL", prefix .. "X", prefix .. "Y" }, init_pos = { cx, cy },
                controllers = { { "parameter_in_range", 1, level - 0.5, level + 0.5 },
                    { "move_left_right_using_parameter", 2, a * GetScale() },
                    { "move_up_down_using_parameter", 3, b * GetScale() } } }
            mesh(glow_v, glow_i, { 255, 255, 255, GLOW_ALPHA[level] }, extra)
            mesh(dot_v, dot_i, { 255, 255, 255, DOT_ALPHA[level] }, extra)
        end
    end
end
