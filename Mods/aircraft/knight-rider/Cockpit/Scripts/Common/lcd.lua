-- Helpers for the LCD displays (MPH, kRPM, the number and the text display), used by Speedometer.lua, Tachometer.lua
-- and Navigation.lua. Displays/LCD/ draws them from the KITT_SHOW_* parameters.
--   local lcd = dofile(LockOn_Options.script_path .. "Common/lcd.lua")
--   local mph = lcd.display("MPH", 0, lcd.SENSOR)
-- Each display has three parameters, to set from the Export environment:
--   KITT_DISPLAY_<name>_ON: 1 = on (start), 0 = dark. KITT_DISPLAY_<name>_SOURCE: 0 = sensor, 1 = manual.
--   KITT_DISPLAY_<name>: the manual value; nothing overwrites it.
-- The device sets display.power when Electrics.lua sends POWER. During the light test (KITT_LIGHT_TEST, Electrics.lua)
-- all segments are on.
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

-- At the end of every text parameter: an empty cell in both fonts. DCS turns a text like "045" into a number, and "%s"
-- with a number crashes DCS. A parameter that was never set is also a number (0). Same in Displays/LCD/LCD_elements.lua.
local TEXT_END = "!"
local MARKS = "[.,:]" -- characters that share the cell of the character before them
local light_test = get_param_handle("KITT_LIGHT_TEST")

local lcd = { SENSOR = 0, MANUAL = 1 }

local Display = {}
Display.__index = Display

-- name: MPH, RPM, NUMBER or TEXT; start: manual value; source: lcd.SENSOR or lcd.MANUAL.
function lcd.display(name, start, source)
    local display = {
        enabled = get_param_handle("KITT_DISPLAY_" .. name .. "_ON"),
        source = get_param_handle("KITT_DISPLAY_" .. name .. "_SOURCE"),
        value = get_param_handle("KITT_DISPLAY_" .. name),
        power = false,
    }
    display.enabled:set(1)
    display.source:set(source)
    display.value:set(start)
    return setmetatable(display, Display)
end

-- True while the display is on and has power.
function Display:is_on()
    return self.power and tools.is_on(self.enabled)
end

-- True while the light test shows all segments.
function Display:testing()
    return self.power and tools.is_on(light_test)
end

-- What the display shows: blank while it is off, else the sensor value (live) or the manual value.
function Display:read(live)
    if not self:is_on() then return "" end
    if tools.read(self.source, 0, 1) < 0.5 then return live end
    local value = self.value:get()
    return value == nil and "" or value
end

-- Shows exactly length characters in KITT_SHOW_<field>. Characters that the fonts do not have become spaces.
function lcd.show(field, text, length)
    text = (tostring(text):gsub("[^ -_]", " ") .. string.rep(" ", length)):sub(1, length)
    get_param_handle("KITT_SHOW_" .. field):set(text .. TEXT_END)
end

-- Brightness of the fields of this display (light_defs.lua): the lit characters (KITT_SHOW_<field>_LIT, with power)
-- and the faint glow of all segments (KITT_SHOW_<field>_OFF, while the display is on).
function Display:glow(lit, unlit, ...)
    local glow = (self:is_on() or self:testing()) and unlit or 0
    for _, field in ipairs({ ... }) do
        get_param_handle("KITT_SHOW_" .. field .. "_LIT"):set(self.power and lit or 0)
        get_param_handle("KITT_SHOW_" .. field .. "_OFF"):set(glow)
    end
end

-- A number in format, or other text in capitals ("---").
function lcd.number_text(value, format)
    local number = tonumber(value)
    return number and string.format(format, number) or tostring(value):upper()
end

-- The characters and the marks (. , :), one character per cell each: a mark shares the cell of the character before.
function lcd.split_marks(text)
    local characters, marks = {}, {}
    for character in text:gmatch(".") do
        if character:find(MARKS) and #characters > 0 and marks[#characters] == " " then
            marks[#characters] = character
        else
            characters[#characters + 1] = character
            marks[#characters] = " "
        end
    end
    return table.concat(characters), table.concat(marks)
end

return lcd
