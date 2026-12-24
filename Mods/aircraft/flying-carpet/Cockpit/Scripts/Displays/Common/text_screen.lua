-- Atari-style text screen for indicator pages: a 40 x 24 character grid on a blue
-- playfield inside a black border, drawn with the Atari font atlas
-- (Cockpit/Resources/IndicationTextures/atari_font.dds, built by
-- Cockpit/Resources/Fonts/build_atari_font.py).
--
-- local screen = dofile(LockOn_Options.script_path .. "Displays/Common/text_screen.lua")()
-- screen:clear()                          -- border + playfield
-- screen:print(1, 1, "READY")             -- static text at column, row (0-based)
-- screen:print_param(1, 3, "MY_PARAM")    -- live text from a string/number parameter
-- screen:print_rows("MY_LINE_", true)     -- live rows from MY_LINE_1 .. MY_LINE_<rows>; true adds phosphor bleed
-- screen:cursor(1, 2)                     -- solid block cursor
-- Live text can show a cursor with character 127, the atlas's solid block glyph.
-- screen:crt("FLICKER", "ROLL")           -- scanlines, vignette, flicker and rolling band
-- screen:crt("FLICKER", "ROLL", {scanlines = false}) -- the same without scanlines
-- screen:scanlines()                      -- scanlines alone (respects the gate)
-- screen:power_off_mask("TV_POWER")       -- black page while the parameter is 0
--
-- Options (all optional): cols, rows, inset_x, inset_y (playfield share of the page),
-- background, foreground, border (RGBA), gate = {parameter, value} to show the
-- elements only while the parameter equals value (multi-page indicators).
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")

local FONT_TEXTURE = LockOn_Options.script_path .. "../Resources/IndicationTextures/atari_font.dds"
local VIGNETTE_TEXTURE = LockOn_Options.script_path .. "../Resources/IndicationTextures/crt_vignette.png"

-- Font atlas: 16 x 16 cells of 64 px, cell index = character code.
local function font_description()
    local chars = {}
    for code = 0, 255 do
        chars[code + 1] = { code, 64, 64 }
    end
    return {
        texture = FONT_TEXTURE,
        size = { 16, 16 },
        resolution = { 1024, 1024 },
        default = { 64, 64 },
        chars = chars,
    }
end

-- Colors of the Atari 800 XL boot screen (byteace emulator, antic.js).
local ATARI_BLUE = { 0, 81, 129, 255 }
local ATARI_LIGHT_BLUE = { 96, 183, 231, 255 }
local BLACK = { 0, 0, 0, 255 }

local Screen = {}
Screen.__index = Screen

local element_count = 0
local function next_name(prefix)
    element_count = element_count + 1
    return prefix .. "_" .. element_count
end

-- Position of a cell's top-left corner.
function Screen:cell_origin(col, row)
    return -self.half_width + col * self.cell_width, self.half_height - row * self.cell_height
end

-- Adds an element, applying the optional page gate before its own controllers.
-- bindings = {{parameter, {{controller_name, extra_args...}, ...}}, ...}; the
-- parameter index is inserted after each controller name.
function Screen:add(element, bindings)
    local params, ctrls = {}, {}
    if self.gate then
        params[#params + 1] = self.gate[1]
        ctrls[#ctrls + 1] = { "parameter_in_range", #params - 1, self.gate[2] - 0.1, self.gate[2] + 0.1 }
    end
    for _, binding in ipairs(bindings or {}) do
        params[#params + 1] = binding[1]
        for _, controller in ipairs(binding[2]) do
            local copy = { controller[1], #params - 1 }
            for i = 2, #controller do copy[#copy + 1] = controller[i] end
            ctrls[#ctrls + 1] = copy
        end
    end
    if #params > 0 then
        element.element_params = params
        element.controllers = ctrls
    end
    Add(element)
    return element
end

function Screen:quad(rgba, x0, y0, x1, y1)
    local quad = CreateElement "ceMeshPoly"
    quad.name = next_name("text_screen_quad")
    quad.material = MakeMaterial(nil, rgba)
    quad.primitivetype = "triangles"
    quad.vertices = { { x0, y1 }, { x0, y0 }, { x1, y0 }, { x1, y1 } }
    quad.indices = default_box_indices
    return self:add(quad)
end

-- Black border over the whole page, then the blue playfield.
function Screen:clear()
    local aspect = GetAspect()
    self:quad(self.border, -1, -aspect, 1, aspect)
    self:quad(self.background, -self.half_width, -self.half_height, self.half_width, self.half_height)
end

function Screen:text_element(col, row)
    local text = CreateElement "ceStringPoly"
    text.name = next_name("text_screen_text")
    text.material = self.font
    text.stringdefs = { self.cell_height * GetScale(), self.cell_width * GetScale(), 0, 0 }
    text.alignment = "LeftCenter"
    local x, y = self:cell_origin(col, row)
    text.init_pos = { x, y - 0.5 * self.cell_height, 0 }
    return text
end

-- Static text starting at a cell (0-based column and row).
function Screen:print(col, row, value)
    local text = self:text_element(col, row)
    text.value = value
    return self:add(text)
end

-- Live text from a cockpit parameter, formatted with format (default "%s").
-- font and dx (horizontal offset) are used by the phosphor bleed copies.
function Screen:print_param(col, row, parameter, format, font, dx)
    local text = self:text_element(col, row)
    text.value = ""
    text.formats = { format or "%s" }
    if font then text.material = font end
    if dx then text.init_pos[1] = text.init_pos[1] + dx end
    return self:add(text, { { parameter, { { "text_using_parameter", 0 } } } })
end

-- One live text line per row from string parameters prefix .. 1 .. prefix .. rows.
-- With bleed, faint copies offset left and right make the glyphs smear like a CRT.
function Screen:print_rows(prefix, bleed)
    local pixel = self.cell_width / 8
    for row = 0, self.rows - 1 do
        if bleed then
            for _, dx in ipairs({ -0.5 * pixel, 0.6 * pixel }) do
                self:print_param(0, row, prefix .. (row + 1), nil, self.bleed_font, dx)
            end
        end
        self:print_param(0, row, prefix .. (row + 1))
    end
end

-- Scanlines between the Atari's 192 pixel rows. One line per two Atari pixel rows:
-- denser lines alias against the render target pixels and come out uneven.
function Screen:scanlines()
    local pixel_rows = self.rows * 4
    local pixel_height = 2 * self.half_height / pixel_rows
    local gap = 0.5 * pixel_height

    local lines = CreateElement "ceMeshPoly"
    lines.name = next_name("text_screen_scanlines")
    lines.material = MakeMaterial(nil, { 0, 0, 0, 25 })
    lines.primitivetype = "triangles"
    -- Element fields copy assigned tables: build the lists first, then assign.
    local vertices, indices = {}, {}
    for i = 1, pixel_rows do
        local y0 = self.half_height - i * pixel_height
        local base = #vertices
        vertices[base + 1] = { -1, y0 + gap }
        vertices[base + 2] = { -1, y0 }
        vertices[base + 3] = { 1, y0 }
        vertices[base + 4] = { 1, y0 + gap }
        for _, index in ipairs(default_box_indices) do
            indices[#indices + 1] = base + index
        end
    end
    lines.vertices = vertices
    lines.indices = indices
    self:add(lines)
end

-- Old-TV overlay; call after the content and before power_off_mask.
-- Scanlines (unless options.scanlines is false), a rolling bright band whose phase
-- (0..1) comes from roll_parameter, a vignette and a black flicker layer whose
-- opacity comes from flicker_parameter. Either parameter may be nil.
function Screen:crt(flicker_parameter, roll_parameter, options)
    local aspect = GetAspect()
    if not (options and options.scanlines == false) then self:scanlines() end

    if roll_parameter then
        -- Starts just above the page and travels to just below it. Move-controller
        -- offsets are in metres (page units * GetScale()), so the gain is scaled.
        local band = 0.35 * aspect
        local travel = 2 * aspect + band
        local top = aspect + band
        local quad = CreateElement "ceMeshPoly"
        quad.name = next_name("text_screen_roll")
        quad.material = MakeMaterial(nil, { 255, 255, 255, 9 })
        quad.primitivetype = "triangles"
        quad.vertices = { { -1, top }, { -1, top - band }, { 1, top - band }, { 1, top } }
        quad.indices = default_box_indices
        self:add(quad, { { roll_parameter, { { "move_up_down_using_parameter", -travel * GetScale() } } } })
    end

    local vignette = CreateElement "ceTexPoly"
    vignette.name = next_name("text_screen_vignette")
    vignette.material = MakeMaterial(VIGNETTE_TEXTURE, { 255, 255, 255, 255 })
    vignette.vertices = { { -1, aspect }, { -1, -aspect }, { 1, -aspect }, { 1, aspect } }
    vignette.indices = default_box_indices
    vignette.tex_coords = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 1, 0 } }
    self:add(vignette)

    if flicker_parameter then
        local flicker = CreateElement "ceMeshPoly"
        flicker.name = next_name("text_screen_flicker")
        flicker.material = MakeMaterial(nil, BLACK)
        flicker.primitivetype = "triangles"
        flicker.vertices = { { -1, aspect }, { -1, -aspect }, { 1, -aspect }, { 1, aspect } }
        flicker.indices = default_box_indices
        self:add(flicker, { { flicker_parameter, { { "opacity_using_parameter" } } } })
    end
end

-- Solid block cursor in the text color.
function Screen:cursor(col, row)
    local x, y = self:cell_origin(col, row)
    return self:quad(self.foreground, x, y - self.cell_height, x + self.cell_width, y)
end

-- Black over the whole page while the parameter is 0 (display off). Call last.
function Screen:power_off_mask(parameter)
    local aspect = GetAspect()
    local mask = CreateElement "ceMeshPoly"
    mask.name = next_name("text_screen_power_off")
    mask.material = MakeMaterial(nil, BLACK)
    mask.primitivetype = "triangles"
    mask.vertices = { { -1, aspect }, { -1, -aspect }, { 1, -aspect }, { 1, aspect } }
    mask.indices = default_box_indices
    return self:add(mask, { { parameter, { { "parameter_in_range", -0.1, 0.1 } } } })
end

return function(options)
    options = options or {}
    SetScale(FOV)

    local self = setmetatable({}, Screen)
    self.cols = options.cols or 40
    self.rows = options.rows or 24
    self.gate = options.gate
    self.background = options.background or ATARI_BLUE
    self.foreground = options.foreground or ATARI_LIGHT_BLUE
    self.border = options.border or BLACK

    -- Page bounds: x -1..1, y -A..A. The playfield is centered inside the border.
    local aspect = GetAspect()
    self.half_width = options.inset_x or 0.84
    self.half_height = aspect * (options.inset_y or 0.82)
    self.cell_width = 2 * self.half_width / self.cols
    self.cell_height = 2 * self.half_height / self.rows
    self.font = MakeFont(font_description(), self.foreground)
    local fg = self.foreground
    self.bleed_font = MakeFont(font_description(), { fg[1], fg[2], fg[3], 70 })
    return self
end
