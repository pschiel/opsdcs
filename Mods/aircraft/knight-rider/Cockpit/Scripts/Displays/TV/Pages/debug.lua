-- Debug page (SYST on the center console): LINES lines of text from the string parameters KITT_DEBUG_1 to
-- KITT_DEBUG_<LINES>, from the top, for short outputs while working on a system. Set them from any device or Export:
--   get_param_handle("KITT_DEBUG_1"):set(string.format("SPEED %.1f", speed))
local LINES, HEIGHT = 10, 0.075 -- page units

return function(page, tv)
    local spacing = 2 * tv.aspect / (LINES + 1)
    for line = 1, LINES do
        local name = "KITT_DEBUG_" .. line
        get_param_handle(name):set(" ") -- a string before anyone writes it
        local text = CreateElement "ceStringPoly"
        text.name = "tv_debug_" .. line
        text.material = FONT_TV_WHITE
        text.stringdefs = { HEIGHT * GetScale(), HEIGHT * DS_DIGI_ASPECT * GetScale(), 0, 0 }
        text.alignment = "LeftCenter"
        text.init_pos = { -0.92, tv.aspect - line * spacing }
        text.formats = { "%s" }
        text.element_params = { TV_PAGE_PARAM, name }
        text.controllers = { { "parameter_in_range", 0, page - 0.1, page + 0.1 }, { "text_using_parameter", 1, 0 } }
        Add(text)
    end
end
