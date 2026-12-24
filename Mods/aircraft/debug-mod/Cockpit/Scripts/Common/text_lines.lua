-- Publisher side of the MFD text pages (Displays/MFD/MFD_helpers.lua mfd.text_page draws them).
-- A page owns string parameters <PREFIX>_LINE_1 .. _LINE_12; the font is monospace, so
-- row() pads labels to a fixed column.
--   local text = dofile(LockOn_Options.script_path .. "Common/text_lines.lua")
--   local page = text.page("DEBUG_MOD_ELECTRIC")
--   page.set({ text.row("BATT", "ON"), text.row("DC BUS 1", "28.0 V") })
local text = { LINES = 12, WIDTH = 32 }

function text.page(prefix)
    local handles = {}
    for i = 1, text.LINES do
        handles[i] = get_param_handle(prefix .. "_LINE_" .. i)
    end
    return {
        -- Writes lines 1..n and blanks the rest. A string of digits only can turn into a
        -- number parameter, so every line carries a label. A formatted negative zero
        -- ("-0", "-0.0") loses its sign, so values near zero do not flicker.
        set = function(lines)
            for i = 1, text.LINES do
                local line = (lines[i] or " "):gsub("%-(0%.?0*)%f[^%d%.]", "%1")
                handles[i]:set(line)
            end
        end,
    }
end

-- "LABEL       value": label padded to 11 characters.
function text.row(label, value)
    return string.format("%-11s %s", label, tostring(value))
end

function text.on_off(on)
    return on and "ON" or "OFF"
end

return text
