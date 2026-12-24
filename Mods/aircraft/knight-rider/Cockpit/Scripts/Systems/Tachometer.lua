-- Class: avLuaDevice
-- Tachometer: the kRPM display, its label and the red arc of lamps.
--   kRPM display (Common/lcd.lua): KITT_DISPLAY_RPM_ON, _SOURCE (0 = sensor: KITT_ENGINE_RPM from the EFM, 1 = manual),
--   KITT_DISPLAY_RPM in hundreds (4500 rpm = 45)
--   Lights with power: the label kRPM (lit while the display is on, else dim) and the red arc: the RPM up to ROW_MAX,
--   all cells unlit at 0. During the light test (KITT_LIGHT_TEST) Electrics.lua sets the arc.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")
local lcd = dofile(LockOn_Options.script_path .. "Common/lcd.lua")

local ROW_MAX = 8000 -- rpm: the arc is full

local display = lcd.display("RPM", 0, lcd.SENSOR)
local rpm = get_param_handle("KITT_ENGINE_RPM") -- EFM
local light_test = get_param_handle("KITT_LIGHT_TEST") -- Electrics.lua
local label = nil -- value of the label, written when it changes

function SetCommand(command, value)
    if command == device_commands.POWER then
        display.power = value > 0
        if not display.power then tools.set(arguments.TACHOMETER.ROW, 0) end
    end
end

-- The display follows the RPM every frame; the label follows the power and KITT_DISPLAY_RPM_ON
make_default_activity(0.012)

function update()
    local value = display.power and (display:is_on() and lights.TACHOMETER.LABEL or lights.TACHOMETER.LABEL_DIM) or 0
    if value ~= label then
        label = value
        tools.set(arguments.TACHOMETER.LABEL, value)
    end
    if display:testing() then
        lcd.show("RPM", "88", 2)
    else
        local hundreds = math.min(99, math.floor(tools.read(rpm, 0, 9999) / 100 + 0.5))
        lcd.show("RPM", lcd.number_text(display:read(hundreds), "%02.0f"), 2)
    end
    display:glow(lights.TACHOMETER.LCD, lights.TACHOMETER.LCD_UNLIT, "RPM")
    if display.power and not tools.is_on(light_test) then
        tools.set(arguments.TACHOMETER.ROW, tools.read(rpm, 0, ROW_MAX) / ROW_MAX)
    end
end
