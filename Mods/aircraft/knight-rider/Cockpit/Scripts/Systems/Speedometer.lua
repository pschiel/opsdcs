-- Class: avLuaDevice
-- Speedometer: the MPH display, its label and the red lamp row above it.
--   MPH display (Common/lcd.lua): KITT_DISPLAY_MPH_ON, _SOURCE (0 = sensor: KITT_SPEED_MPH, 1 = manual), KITT_DISPLAY_MPH
--   Lights with power: the label MPH (lit while the display is on, else dim), the red lamp row: the speed up to ROW_MAX,
--   all lamps unlit at 0, and the 3 yellow SPEED lamps (lamps: each lamp separately controllable). During the light test
--   (KITT_LIGHT_TEST) Electrics.lua sets the row and the lamps.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")
local lcd = dofile(LockOn_Options.script_path .. "Common/lcd.lua")

local ROW_MAX = 200 -- mph: the row is full, as printed above it

local mph = lcd.display("MPH", 0, lcd.SENSOR)
local speed = get_param_handle("KITT_SPEED_MPH") -- EFM: speed of the wheels
local light_test = get_param_handle("KITT_LIGHT_TEST") -- Electrics.lua
local label = nil -- value of the label, written when it changes
local lamps = { true, true, true } -- the yellow SPEED lamps from the driver's left: true = on

function SetCommand(command, value)
    if command == device_commands.POWER then
        mph.power = value > 0
        tools.set_lamps(arguments.SPEEDOMETER.LAMPS, mph.power and lamps or {})
        if not mph.power then tools.set(arguments.SPEEDOMETER.ROW, 0) end
    end
end

-- The display follows the speed every frame; the label follows the power and KITT_DISPLAY_MPH_ON
make_default_activity(0.012)

function update()
    local value = mph.power and (mph:is_on() and lights.SPEEDOMETER.LABEL or lights.SPEEDOMETER.LABEL_DIM) or 0
    if value ~= label then
        label = value
        tools.set(arguments.SPEEDOMETER.LABEL, value)
    end
    if mph:testing() then
        lcd.show("MPH", "888", 3)
    else
        lcd.show("MPH", lcd.number_text(mph:read(math.floor(tools.read(speed, 0, 999) + 0.5)), "%03.0f"), 3)
    end
    mph:glow(lights.SPEEDOMETER.LCD, lights.SPEEDOMETER.LCD_UNLIT, "MPH")
    if mph.power and not tools.is_on(light_test) then
        tools.set(arguments.SPEEDOMETER.ROW, tools.read(speed, 0, ROW_MAX) / ROW_MAX)
    end
end
