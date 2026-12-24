-- Fonts of the TV pages. DS-Digital in a texture atlas, built by Cockpit/Resources/Fonts/build_tv_font.py: 10 x 10
-- cells of 96 x 128 px for the codes 32 to 126, row by row, every character centered in its cell.
local TEXTURE = LockOn_Options.script_path .. "../Resources/IndicationTextures/ds_digi_font.dds"
local WIDTH, HEIGHT = 96, 128
local GRID, FIRST_CODE, LAST_CODE = 10, 32, 126 -- as in build_tv_font.py

local chars = {}
for code = FIRST_CODE, LAST_CODE do
    chars[#chars + 1] = { code, WIDTH, HEIGHT }
end

local DS_DIGI = {
    texture = TEXTURE,
    size = { GRID, GRID },
    resolution = { GRID * WIDTH, GRID * HEIGHT },
    default = { WIDTH, HEIGHT },
    chars = chars,
}

-- Glyph width per glyph height, for stringdefs
DS_DIGI_ASPECT = WIDTH / HEIGHT
-- Red orange of the TV messages in the series
FONT_TV_RED = MakeFont(DS_DIGI, { 235, 75, 40, 255 }, "KITT_TV_FONT_RED")
FONT_TV_WHITE = MakeFont(DS_DIGI, { 255, 255, 255, 255 }, "KITT_TV_FONT_WHITE")
