-- Helpers of the MFD pages (Pages/*.lua), loaded by MFD_pages.lua after SetScale(FOV). Every element is gated on its
-- page (MFD_PAGE_PARAM of the MFD's page subset).
local mfd = {}

-- Shows element only on page.
function mfd.on_page(element, page)
    element.element_params = { MFD_PAGE_PARAM }
    element.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 } }
    Add(element)
end

-- Text page: title (scale 2.5) top left, page number top right, separator line, 12 body lines (scale 1.9,
-- monospace, about 32 characters). Line text comes from <prefix>_LINE_1..12, written by the owning device through
-- Common/text_lines.lua.
--   mfd.text_page(page, "ELECTRIC", "DEBUG_MOD_ELECTRIC")
function mfd.text_page(page, title, prefix)
    local LEFT, RIGHT = -0.88, 0.88
    local TITLE_Y, SEPARATOR_Y, BODY_Y, PITCH = 0.84, 0.72, 0.60, 0.13
    local TITLE_SCALE, NUMBER_SCALE, BODY_SCALE = 2.5, 1.6, 1.9
    -- Monospace TTF: stock kneeboards use the bold cut (F-16C Cockpit/Scripts/KNEEBOARD/common.lua);
    -- the regular cut (Bazar/fonts/DejaVuLGCSansMono.ttf) draws thinner strokes. size is the
    -- rasterization size in pixels; stringdefs sets the size on the display.
    local font = MakeFont({ class = "ceUITTF", ttf = "DejaVuLGCSansMono.ttf", size = 32 }, { 0, 255, 0, 255 })
    local name = "debug_mod_text_page_" .. page .. "_"

    local function text(id, value, x, y, scale, alignment, parameter)
        local element = CreateElement "ceStringPoly"
        element.name = name .. id
        element.value = value or ""
        element.material = font
        -- {glyph height, glyph width, ...}; the monospace TTF needs width = 0.75 x height.
        element.stringdefs = { 0.008 * scale, 0.006 * scale, 0, 0 }
        element.alignment = alignment
        element.init_pos = { x, y, 0 }
        element.collimated = false
        if parameter then
            element.formats = { "%s" }
            element.element_params = { MFD_PAGE_PARAM, parameter }
            element.controllers = {
                { "parameter_in_range", 0, page - 0.1, page + 0.1 },
                { "text_using_parameter", 1, 0 },
            }
            Add(element)
        else
            mfd.on_page(element, page)
        end
    end

    text("title", title, LEFT, TITLE_Y, TITLE_SCALE, "LeftCenter")
    text("number", string.format("%d/%d", page, MFD_PAGE_COUNT), RIGHT, TITLE_Y, NUMBER_SCALE, "RightCenter")

    local separator = CreateElement "ceMeshPoly"
    separator.name = name .. "separator"
    separator.primitivetype = "triangles"
    separator.material = MakeMaterial(nil, { 0, 255, 0, 255 })
    separator.vertices = { { LEFT, SEPARATOR_Y + 0.006 }, { RIGHT, SEPARATOR_Y + 0.006 },
                           { RIGHT, SEPARATOR_Y - 0.006 }, { LEFT, SEPARATOR_Y - 0.006 } }
    separator.indices = { 0, 1, 2, 2, 3, 0 }
    mfd.on_page(separator, page)

    for i = 1, 12 do
        text("line_" .. i, nil, LEFT, BODY_Y - (i - 1) * PITCH, BODY_SCALE, "LeftCenter", prefix .. "_LINE_" .. i)
    end
end

-- Native picture page: the placeholder texture (Cockpit/Textures/build_radar_signatures.py) over the whole page, which
-- the EFM's radar_texture.cpp replaces with its picture. Returns a function for labels in the same font:
--   label(id, x, y, alignment, text) or label(id, x, y, alignment, nil, parameter, format).
--   local label = mfd.native_picture(page, "cockpit_debug-mod_air-radar-sa-signature.png")
function mfd.native_picture(page, texture)
    local name = "debug_mod_native_picture_" .. page .. "_"
    local picture = CreateElement "ceTexPoly"
    picture.name = name .. "texture"
    picture.material = MakeMaterial(LockOn_Options.script_path .. "../Textures/" .. texture, { 255, 255, 255, 255 })
    picture.vertices = { { -1, 1 }, { -1, -1 }, { 1, -1 }, { 1, 1 } }
    picture.indices = default_box_indices
    picture.tex_coords = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 1, 0 } }
    mfd.on_page(picture, page)

    local font = MakeFont({ class = "ceUITTF", ttf = "DejaVuLGCSansMono.ttf", size = 32 }, { 0, 255, 0, 255 })
    return function(id, x, y, alignment, value, parameter, format)
        local element = CreateElement "ceStringPoly"
        element.name = name .. id
        element.value = value or ""
        element.material = font
        element.stringdefs = { 0.008 * 2.0, 0.006 * 2.0, 0, 0 }
        element.alignment = alignment
        element.init_pos = { x, y, 0 }
        if parameter then
            element.formats = { format }
            element.element_params = { MFD_PAGE_PARAM, parameter }
            element.controllers = {
                { "parameter_in_range", 0, page - 0.1, page + 0.1 },
                { "text_using_parameter", 1, 0 },
            }
            Add(element)
        else
            mfd.on_page(element, page)
        end
        return element
    end
end

return mfd
