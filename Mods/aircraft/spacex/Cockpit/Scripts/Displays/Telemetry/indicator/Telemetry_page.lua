-- SpaceX-stream-style booster telemetry bar at the bottom of the screen:
-- darkened band, 33-engine diagram (filled = running), SPEED / ALTITUDE and
-- LOX / CH4 bars. Screenspace units: y = -1..1 bottom..top, x = -aspect..aspect.
-- Params come from device/Telemetry.lua.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
SetCustomScale(1.0)

local aspect = LockOn_Options.screen.aspect
local left = -aspect
local white = { 255, 255, 255, 255 }
local band_mat = MakeMaterial("", { 18, 26, 52, 150 })
local white_mat = MakeMaterial("", white)
local track_mat = MakeMaterial("", { 70, 76, 92, 200 })
local fill_mat = MakeMaterial("", { 200, 200, 205, 255 })
local font = MakeFont({ class = "ceUITTF", ttf = "DejaVuLGCSansCondensed-Bold.ttf", size = 24 }, white)

local function add(element)
    element.screenspace = ScreenType.SCREENSPACE_TRUE
    element.use_mipfilter = true
    element.h_clip_relation = h_clip_relations.NULL
    Add(element)
end

local count = 0
local function name(prefix)
    count = count + 1
    return prefix .. count
end

local function mesh(vertices, indices, material, params, controllers)
    local element = CreateElement "ceMeshPoly"
    element.name = name("sh_mesh_")
    element.primitivetype = "triangles"
    element.vertices = vertices
    element.indices = indices
    element.material = material
    element.init_pos = { 0, 0, 0 }
    if params then
        element.element_params = params
        element.controllers = controllers
    end
    add(element)
end

local function rect(x0, y0, x1, y1, material, params, controllers)
    mesh({ { x0, y0 }, { x0, y1 }, { x1, y1 }, { x1, y0 } }, { 0, 1, 2, 0, 2, 3 }, material, params, controllers)
end

local function text(value, x, y, alignment, height, params, controllers, formats)
    local element = CreateElement "ceStringPoly"
    element.name = name("sh_text_")
    element.value = value
    element.material = font
    -- Screenspace glyphs render ~10x the stringdefs value in page units.
    element.stringdefs = { 0.1 * height, 0.075 * height, 0, 0 }
    element.alignment = alignment
    element.init_pos = { x, y, 0 }
    if params then
        element.element_params = params
        element.controllers = controllers
        element.formats = formats
    end
    add(element)
end

-- Darkened band over the bottom 22 % of the screen.
local band_top = -0.556
rect(-aspect, -1.0, aspect, band_top, band_mat)

-- Engine diagram: one dot per engine at its nozzle exit, seen from below, centred on the 3 centre engines.
-- Kept above the DCS status bar (bottom ~0.06 of the half-height).
local cx, cy, cluster = left + 0.246, -0.745, 0.16
-- Outer-ring pitch is about 1.3 m = 0.044 on screen; keep the diameter below it.
local engine_r, ring_w, segments = 0.018, 0.004, 24
-- Exit centres in EDM metres (Blender {x, y}), engines_nozzles order: build_booster_9.py INNER_EXITS, OUTER_EXITS.
local exits = {
    { -0.212, 0.606 }, { -0.165, -0.919 }, { 1.150, -0.183 },
    { -1.669, 1.294 }, { -2.157, -0.086 }, { -0.405, 2.148 }, { -1.714, -1.497 }, { 1.060, 2.120 },
    { -0.572, -2.415 }, { 2.235, 1.222 }, { 0.913, -2.486 }, { 2.672, -0.250 }, { 2.177, -1.618 },
    { 4.127, 1.198 }, { 3.608, 2.351 }, { 2.720, 3.232 }, { 1.534, 3.829 }, { 0.253, 4.071 },
    { -1.007, 3.849 }, { -2.208, 3.271 }, { -3.160, 2.359 }, { -3.805, 1.186 }, { -3.999, -0.108 },
    { -3.825, -1.438 }, { -3.175, -2.604 }, { -2.240, -3.557 }, { -1.066, -4.130 }, { 0.216, -4.312 },
    { 1.487, -4.090 }, { 2.700, -3.512 }, { 3.652, -2.612 }, { 4.238, -1.439 }, { 4.372, -0.121 },
}
local centre_x, centre_y = 0.258, -0.165 -- centroid of the 3 centre engines
local scale = 0.88 * cluster / 4.2
for n, p in ipairs(exits) do
    do
        local param = "SH_ENG_" .. n
        local ex = cx + scale * (p[1] - centre_x)
        local ey = cy - scale * (p[2] - centre_y)
        -- Hollow ring: always shown.
        local ring_v, ring_i = {}, {}
        for s = 0, segments - 1 do
            local t = 2 * math.pi * s / segments
            ring_v[#ring_v + 1] = { ex + engine_r * math.cos(t), ey + engine_r * math.sin(t) }
            ring_v[#ring_v + 1] = { ex + (engine_r - ring_w) * math.cos(t), ey + (engine_r - ring_w) * math.sin(t) }
            local a, b = 2 * s, 2 * ((s + 1) % segments)
            ring_i[#ring_i + 1] = a; ring_i[#ring_i + 1] = a + 1; ring_i[#ring_i + 1] = b
            ring_i[#ring_i + 1] = b; ring_i[#ring_i + 1] = a + 1; ring_i[#ring_i + 1] = b + 1
        end
        mesh(ring_v, ring_i, white_mat)
        -- Filled disc: shown while the engine runs.
        local disc_v, disc_i = { { ex, ey } }, {}
        for s = 0, segments - 1 do
            local t = 2 * math.pi * s / segments
            disc_v[#disc_v + 1] = { ex + engine_r * math.cos(t), ey + engine_r * math.sin(t) }
            disc_i[#disc_i + 1] = 0; disc_i[#disc_i + 1] = s + 1; disc_i[#disc_i + 1] = (s + 1) % segments + 1
        end
        mesh(disc_v, disc_i, white_mat, { param }, { { "parameter_in_range", 0, 0.5, 1.5 } })
    end
end

-- SPEED / ALTITUDE.
local label_x, value_x, unit_x = left + 0.52, left + 1.04, left + 1.075
local text_h = 0.05
text("SPEED", label_x, -0.634, "LeftCenter", text_h)
text("0", value_x, -0.634, "RightCenter", text_h, { "SH_SPEED_KMH" }, { { "text_using_parameter", 0, 0 } }, { "%.0f" })
text("KM/H", unit_x, -0.634, "LeftCenter", 0.036)
text("ALTITUDE", label_x, -0.716, "LeftCenter", text_h)
text("0", value_x, -0.716, "RightCenter", text_h, { "SH_ALT_KM" }, { { "text_using_parameter", 0, 0 } }, { "%.1f" })
text("KM", unit_x, -0.716, "LeftCenter", 0.036)

-- Right side mirrors the left: THRUST / THROTTLE block as far from the
-- centre as SPEED / ALTITUDE, dot widgets as far from the right border as
-- the engine diagram from the left one.
-- Left block: label at left+0.52 .. unit end ~left+1.145, so the right block
-- starts at aspect-1.145 (same free space either side of the clock).
local right_label = aspect - 1.20
local right_value, right_unit = right_label + (value_x - label_x), right_label + (unit_x - label_x)
text("THRUST", right_label, -0.634, "LeftCenter", text_h)
text("0", right_value, -0.634, "RightCenter", text_h, { "SH_THRUST_MN" }, { { "text_using_parameter", 0, 0 } }, { "%.0f" })
text("MN", right_unit, -0.634, "LeftCenter", 0.036)
text("THROTTLE", right_label, -0.716, "LeftCenter", text_h)
text("0", right_value, -0.716, "RightCenter", text_h, { "SH_THROTTLE_PCT" }, { { "text_using_parameter", 0, 0 } }, { "%.0f" })
text("%", right_unit, -0.716, "LeftCenter", 0.036)

local function ring(x, y, r, w)
    local v, i = {}, {}
    local n = 48
    for s = 0, n - 1 do
        local t = 2 * math.pi * s / n
        v[#v + 1] = { x + r * math.cos(t), y + r * math.sin(t) }
        v[#v + 1] = { x + (r - w) * math.cos(t), y + (r - w) * math.sin(t) }
        local a, b = 2 * s, 2 * ((s + 1) % n)
        i[#i + 1] = a; i[#i + 1] = a + 1; i[#i + 1] = b
        i[#i + 1] = b; i[#i + 1] = a + 1; i[#i + 1] = b + 1
    end
    mesh(v, i, white_mat)
end

-- Dot at the ring centre, moved by two params in -1..1 to the ring edge.
local function dot_widget(label, x, y, r, param_x, param_y)
    ring(x, y, r, 0.004)
    rect(x - r, y - 0.0015, x + r, y + 0.0015, track_mat) -- crosshair
    rect(x - 0.0015, y - r, x + 0.0015, y + r, track_mat)
    local d, n = 0.013, 20
    local v, i = { { x, y } }, {}
    for s = 0, n - 1 do
        local t = 2 * math.pi * s / n
        v[#v + 1] = { x + d * math.cos(t), y + d * math.sin(t) }
        i[#i + 1] = 0; i[#i + 1] = s + 1; i[#i + 1] = (s + 1) % n + 1
    end
    local travel = r - d
    mesh(v, i, white_mat, { param_x, param_y }, {
        { "move_left_right_using_parameter", 0, travel },
        { "move_up_down_using_parameter", 1, travel },
    })
    text(label, x, y - r - 0.03, "CenterCenter", 0.028)
end
-- Same outer margin as the engine diagram (~0.068 from the border), rings
-- 0.06 apart; the gimbal ring starts ~0.07 right of the THRUST units.
local ring_r, ring_gap, margin = 0.085, 0.06, 0.085
local rcs_x = aspect - margin - ring_r
local gimbal_x = rcs_x - 2 * ring_r - ring_gap
dot_widget("GIMBAL", gimbal_x, -0.73, ring_r, "SH_GIMBAL_X", "SH_GIMBAL_Y")
dot_widget("RCS", rcs_x, -0.73, ring_r, "SH_RCS_X", "SH_RCS_Y")

-- Centre: mission clock (string param from device/Telemetry.lua) and title.
text("T+00:00:00", 0, -0.70, "CenterCenter", 0.075, { "SH_CLOCK" }, { { "text_using_parameter", 0, 0 } }, { "%s" })
text("STARSHIP FLIGHT TEST", 0, -0.80, "CenterCenter", 0.032)

-- LOX / CH4: both follow the booster propellant fraction. 50 segments each,
-- segment i shown while fraction > i/50.
local bar_x0, bar_x1, bar_h, steps = left + 0.65, left + 1.21, 0.022, 50
for _, row in ipairs({ { "LOX", -0.80 }, { "CH4", -0.872 } }) do
    local y = row[2]
    text(row[1], label_x, y, "LeftCenter", 0.04)
    rect(bar_x0, y - bar_h / 2, bar_x1, y + bar_h / 2, track_mat)
    local step = (bar_x1 - bar_x0) / steps
    for i = 0, steps - 1 do
        rect(bar_x0 + i * step, y - bar_h / 2, bar_x0 + (i + 1) * step, y + bar_h / 2, fill_mat,
            { "SH_FUEL" }, { { "parameter_in_range", 0, (i + 0.5) / steps, 2.0 } })
    end
end
