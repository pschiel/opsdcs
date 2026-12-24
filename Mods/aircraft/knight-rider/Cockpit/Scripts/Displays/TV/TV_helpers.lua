-- Helpers of the TV pages (Pages/*.lua), loaded by TV_pages.lua after TV_fonts.lua and SetScale(FOV). Coordinates in
-- page units: x = -1 (left) to 1 (right), y = -tv.aspect (bottom) to tv.aspect (top). Every element is gated on its
-- subpage (TV_PAGE_PARAM of the page wrapper); text sizes are glyph heights in page units.
local tv = {}
tv.aspect = GetAspect()

-- Shows element only on subpage page.
function tv.on_page(element, page)
    element.element_params = { TV_PAGE_PARAM }
    element.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 } }
    Add(element)
end

-- Centered lines of text. stringdefs are in metres: times GetScale().
function tv.text_lines(page, name, lines, height, font)
    local spacing = height * 1.35
    for index, line in ipairs(lines) do
        local text = CreateElement "ceStringPoly"
        text.name = "tv_" .. name .. "_" .. index
        text.material = font
        text.stringdefs = { height * GetScale(), height * DS_DIGI_ASPECT * GetScale(), 0, 0 }
        text.alignment = "CenterCenter"
        text.init_pos = { 0, ((#lines + 1) / 2 - index) * spacing }
        text.value = line
        tv.on_page(text, page)
    end
end

-- Solid rectangle from x1, y1 to x2, y2, color { r, g, b, a }.
local box_count = 0
function tv.box(page, x1, y1, x2, y2, color)
    box_count = box_count + 1
    local element = CreateElement "ceMeshPoly"
    element.name = "tv_box_" .. box_count
    element.material = MakeMaterial(nil, color)
    element.primitivetype = "triangles"
    element.vertices = { { x1, y2 }, { x1, y1 }, { x2, y1 }, { x2, y2 } }
    element.indices = default_box_indices
    tv.on_page(element, page)
end

-- One line of text at x, y; alignment as in ceStringPoly.
local label_count = 0
function tv.label(page, value, x, y, height, font, alignment)
    label_count = label_count + 1
    local text = CreateElement "ceStringPoly"
    text.name = "tv_label_" .. label_count
    text.material = font
    text.stringdefs = { height * GetScale(), height * DS_DIGI_ASPECT * GetScale(), 0, 0 }
    text.alignment = alignment or "CenterCenter"
    text.init_pos = { x, y }
    text.value = value
    tv.on_page(text, page)
end

-- Centered lines of text that zoom in with TV_ZOOM_PARAM (0 = ZOOM_START of the size, 1 = full size). There is no
-- scale controller: the text exists in ZOOM_STEPS + 1 sizes, each shown in its own range of the zoom.
local ZOOM_STEPS, ZOOM_START = 24, 0.1
function tv.zoom_lines(page, name, lines, height, font)
    local spacing = height * 1.35
    for step = 0, ZOOM_STEPS do
        local size = ZOOM_START + (1 - ZOOM_START) * step / ZOOM_STEPS
        local lower, upper = (step - 0.5) / ZOOM_STEPS, step == ZOOM_STEPS and 2 or (step + 0.5) / ZOOM_STEPS
        for index, line in ipairs(lines) do
            local text = CreateElement "ceStringPoly"
            text.name = "tv_" .. name .. "_" .. step .. "_" .. index
            text.material = font
            text.stringdefs = { size * height * GetScale(), size * height * DS_DIGI_ASPECT * GetScale(), 0, 0 }
            text.alignment = "CenterCenter"
            text.init_pos = { 0, size * ((#lines + 1) / 2 - index) * spacing }
            text.value = line
            text.element_params = { TV_PAGE_PARAM, TV_ZOOM_PARAM }
            text.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 },
                { "parameter_in_range", 1, lower, upper } }
            Add(text)
        end
    end
end

-- A list page (music, params): a header, lines lines and a status line, in the TV font, from the string parameters
-- <prefix>_HEADER, <prefix>_LINE_<n>, <prefix>_STATUS. <prefix>_CURSOR is the line of the selection: it is red, the
-- others white.
local LIST_HEIGHT = 0.075 -- page units: text height
local LIST_LEFT = -0.9    -- page units: left edge of the text
function tv.list(page, prefix, lines)
    local spacing = 2 * tv.aspect / (lines + 4)
    local count = 0
    -- A text from a string parameter; more: { param, lower, upper } shows it only in that range
    local function text(param, y, font, more)
        count = count + 1
        get_param_handle(param):set(" ") -- a string before the device writes it
        local element = CreateElement "ceStringPoly"
        element.name = "tv_list_" .. prefix .. "_" .. count
        element.material = font
        element.stringdefs = { LIST_HEIGHT * GetScale(), LIST_HEIGHT * DS_DIGI_ASPECT * GetScale(), 0, 0 }
        element.alignment = "LeftCenter"
        element.init_pos = { LIST_LEFT, y }
        element.formats = { "%s" }
        -- Complete lists first: DCS copies them on assignment, later changes would not count
        local params = { TV_PAGE_PARAM, param }
        local controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 }, { "text_using_parameter", 1, 0 } }
        if more then
            params[3] = more[1]
            controllers[3] = { "parameter_in_range", 2, more[2], more[3] }
        end
        element.element_params = params
        element.controllers = controllers
        Add(element)
    end

    text(prefix .. "_HEADER", tv.aspect - spacing, FONT_TV_RED)
    local cursor = prefix .. "_CURSOR"
    for line = 1, lines do
        local y = tv.aspect - (line + 1.5) * spacing
        local param = prefix .. "_LINE_" .. line
        -- White, or red while it is the selection
        text(param, y, FONT_TV_WHITE, { cursor, -1, line - 0.5 })
        text(param, y, FONT_TV_WHITE, { cursor, line + 0.5, 1000 })
        text(param, y, FONT_TV_RED, { cursor, line - 0.5, line + 0.5 })
    end
    text(prefix .. "_STATUS", -tv.aspect + spacing, FONT_TV_RED)
end

-- Render target of each TV camera (device_init.lua; 7 is the moving map)
local CAMERA_TARGETS = { 5, 6, 8 }

-- Picture of TV camera number (Sensors/Camera/device/Camera<n>.lua) over the whole page, mirrored left to right while
-- KITT_CAM<number>_MIRROR is 1 (texture state 1). It uses DCS's MFD material of the camera's render target
-- (render_target_<K>, CAMERA_TARGETS), not the plain texture mfd<K - 1>: the bake indicator (EFM/src/cockpit/
-- bake_indicator.cpp) finds the element by its name and gives it color or black and white, brightness and contrast
-- every frame. Without that it would be a washed-out gray.
function tv.camera(page, number)
    local picture = CreateElement "ceTexPoly"
    picture.name = "tv_camera_" .. number -- bake_indicator.cpp finds it by this name
    picture.material = "render_target_" .. CAMERA_TARGETS[number]
    picture.vertices = { { -1, tv.aspect }, { 1, tv.aspect }, { 1, -tv.aspect }, { -1, -tv.aspect } }
    picture.indices = { 0, 1, 2, 2, 3, 0 }
    picture.tex_coords = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
    picture.state_tex_coords = { { { 1, 0 }, { 0, 0 }, { 0, 1 }, { 1, 1 } } } -- 1: mirrored
    picture.element_params = { TV_PAGE_PARAM, string.format("KITT_CAM%d_MIRROR", number) }
    picture.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 },
        { "change_texture_state_using_parameter", 1 } }
    Add(picture)
end

return tv
