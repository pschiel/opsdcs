-- Fonts of the LCD displays, for LCD_elements.lua: the faint glow of all segments and the lit characters. The segments
-- themselves are painted on the dashboard (build_kitt_textures.py).
-- The textures are built by Cockpit/Resources/Fonts/build_segment_fonts.py. One cell is one position of the display.
-- The marks (. , :) have their own cells, see LCD_elements.lua. "8" and "#" show all segments, "#" also the marks.
local TEXTURES = LockOn_Options.script_path .. "../Resources/IndicationTextures/"
-- font_cells: per atlas the grid and the character codes of its cells, written by build_segment_fonts.py.
dofile(LockOn_Options.script_path .. "Displays/LCD/LCD_font_cells.lua")

-- Square grid of 256 px cells holding only the font's own characters (no lowercase letters).
local function segment_font(name)
    local cells = font_cells[name]
    local chars = {}
    for index, code in ipairs(cells.codes) do
        chars[index] = { code, 256, 256 }
    end
    return {
        texture = TEXTURES .. name .. ".dds",
        size = { cells.grid, cells.grid },
        resolution = { cells.grid * 256, cells.grid * 256 },
        default = { 256, 256 },
        chars = chars,
    }
end

local segment7 = segment_font("segment7_font")
local segment14 = segment_font("segment14_font")

-- Warm colors, as the former direct indicators looked in DCS: there the bright red became orange and the turquoise
-- almost white. The LCD page (Displays/LCD/) keeps the colors as they are, so they are set here.
FONT_NUMBERS = MakeFont(segment7, { 255, 35, 20, 255 }, "KITT_FONT_NUMBERS")
FONT_TEXT = MakeFont(segment14, { 95, 240, 234, 255 }, "KITT_FONT_TEXT") -- like GUIDANCE, lighter
