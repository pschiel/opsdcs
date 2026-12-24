-- The LCDs, each in its region of the page (LCD_layout.lua, written by Shapes/Sources/build_kitt_displays.py).
-- Parameters: Displays/LCD/LCD_elements.lua, Common/lcd.lua.
dofile(LockOn_Options.common_script_path .. "elements_defs.lua")
local panels = dofile(LockOn_Options.script_path .. "Displays/LCD/LCD_layout.lua")
local add = dofile(LockOn_Options.script_path .. "Displays/LCD/LCD_elements.lua")
SetScale(METERS)

-- Black behind everything: the quads add the page to the dashboard, so black adds nothing.
local background = CreateElement "ceMeshPoly"
background.name = "lcd_background"
background.material = MakeMaterial(nil, { 0, 0, 0, 255 })
background.primitivetype = "triangles"
background.vertices = { { -0.1, 0.1 }, { -0.1, -0.1 }, { 0.1, -0.1 }, { 0.1, 0.1 } } -- the whole page
background.indices = default_box_indices
Add(background)

add(panels.mph, { name = "MPH", kind = "NUMBERS", x = 1105.8, y = 499, off = "888" })
add(panels.number, { name = "NUMBER", kind = "NUMBERS", x = 313.8, y = 860, off = "88#", marks = true })
add(panels.number, { name = "TENTHS", kind = "NUMBERS", x = 657.8, y = 860, off = "8" }) -- 20 px after the decimal point
add(panels.text, { name = "TEXT", kind = "TEXT", x = 1044.65, y = 820, off = "##########", marks = true })
add(panels.rpm, { name = "RPM", kind = "NUMBERS", x = 644.8, y = 1594, off = "88" })
