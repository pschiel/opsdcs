-- Draws one LCD display on the LCD page (LCD_page.lua). Positions are in pixels of the dashboard image (4096 px);
-- panel (LCD_layout.lua) turns them into metres.
--   local add = dofile(LockOn_Options.script_path .. "Displays/LCD/LCD_elements.lua")
--   add(panels.mph, { name = "MPH", kind = "NUMBERS", x = 1105.8, y = 499, off = "888" })
-- x: left edge of the first cell, y: middle of the cells, off: all segments, one character per cell.
-- marks = true: a second text in the same place, for the marks (. , :) that belong to the cell before them.
-- Everything is additive: it only adds light to the painted segments. Common/lcd.lua sets the parameters:
--   KITT_SHOW_<name>, KITT_SHOW_<name>_MARKS: text, one character per cell, then TEXT_END: never a number
--   KITT_SHOW_<name>_OFF: opacity of all segments, KITT_SHOW_<name>_LIT: opacity of the lit characters
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
dofile(LockOn_Options.script_path .. "Displays/LCD/LCD_fonts.lua")
-- At the end of every text parameter: an empty cell in both fonts. DCS turns a text like "045" into a number, and "%s"
-- with a number crashes DCS. A parameter that was never set is also a number (0). Same in Common/lcd.lua.
local TEXT_END = "!"

-- Font and size of one cell in pixels
local KINDS = {
    NUMBERS = { font = FONT_NUMBERS, width = 108, height = 136 },
    TEXT = { font = FONT_TEXT, width = 73.67, height = 84 },
}

return function(panel, display)
    local kind = KINDS[display.kind]

    -- One text element of this display
    local function text(name)
        local element = CreateElement "ceStringPoly"
        element.name = "kitt_" .. display.name .. "_" .. name
        element.material = kind.font
        element.stringdefs = { kind.height * panel.dy, kind.width * panel.dx, 0, 0 }
        element.alignment = "LeftCenter"
        element.init_pos = { (display.x - panel.x) * panel.dx, (panel.y - display.y) * panel.dy, 0 }
        element.additive_alpha = true
        element.use_mipfilter = true
        element.z_enabled = false -- baked into the render target: no depth test
        return element
    end

    -- All segments, faint
    local off = text("off")
    off.value = display.off
    off.element_params = { "KITT_SHOW_" .. display.name .. "_OFF" }
    off.controllers = { { "opacity_using_parameter", 0 } }
    Add(off)

    -- The lit characters, and the marks in their own text
    for _, suffix in ipairs(display.marks and { "", "_MARKS" } or { "" }) do
        get_param_handle("KITT_SHOW_" .. display.name .. suffix):set(TEXT_END) -- safe before the devices set it
        local lit = text("lit" .. suffix)
        lit.formats = { "%s" }
        lit.element_params = { "KITT_SHOW_" .. display.name .. suffix, "KITT_SHOW_" .. display.name .. "_LIT" }
        lit.controllers = { { "text_using_parameter", 0, 0 }, { "opacity_using_parameter", 1 } }
        Add(lit)
    end
end
