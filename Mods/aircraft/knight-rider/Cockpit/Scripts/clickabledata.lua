-- Clickable points. Their connectors PNT_<name>: Shapes/Sources/build_kitt_controls.py
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "clickable_defs.lua")

elements = {}

local HANDLE_SPEED = 8 -- door handles, full movements per second

-- Tooltips that are not just the key with spaces
local HINTS = {
    QUESTION = "?", QUESTION_1 = "? (red)", WHITE = "TRAJECTORY GUIDE", RED = "VOICE PROJECTION",
    HASH = "#", DOT = ".", MINUS = "-", PLUS = "+", CENTER = "Reset to center", CLEAR = "CL (clear)", OK = "OK (return)",
}

-- A group of buttons: point PNT_<prefix><key>, command and argument with the same key in their groups
local function buttons(device, prefix, commands, args, hint_prefix)
    for key, command in pairs(commands) do
        local hint = (hint_prefix or "") .. (HINTS[key] or key:gsub("_", " "))
        elements["PNT_" .. prefix .. key] = clickable.button(hint, device, command, args[key])
    end
end

buttons(devices.WHEEL, "WHEEL_", device_commands.WHEEL.BUTTONS, arguments.WHEEL.BUTTONS)
buttons(devices.CENTER_CONSOLE, "CENTER_", device_commands.CENTER_CONSOLE.BUTTONS, arguments.CENTER_CONSOLE.BUTTONS)
buttons(devices.CENTER_CONSOLE, "KEY_", device_commands.CENTER_CONSOLE.KEYS, arguments.CENTER_CONSOLE.KEYS, "Keypad ")
buttons(devices.ROOF_CONSOLE, "ROOF_", device_commands.ROOF_CONSOLE.BUTTONS, arguments.ROOF_CONSOLE.BUTTONS)
buttons(devices.DRIVE, "MODE_", device_commands.DRIVE.BUTTONS, arguments.DRIVE.BUTTONS)

-- Buttons whose device plays a tone (Roof_Console.lua, Center_Console.lua TV_BUTTONS): no click
for key in pairs(device_commands.ROOF_CONSOLE.BUTTONS) do elements["PNT_ROOF_" .. key].sound = { { -2, -2 } } end
for _, key in ipairs({ "D", "C", "B", "QUESTION", "A", "D1", "C1", "B1", "QUESTION_1", "R1" }) do
    elements["PNT_CENTER_" .. key].sound = { { -2, -2 } }
end

-- P ENG starts the startup sequence in Electrics.lua, which plays its own tones: no click
elements["PNT_WHEEL_P_ENG"] =
    clickable.button("P ENG", devices.ELECTRICS, device_commands.WHEEL.BUTTONS.P_ENG, arguments.WHEEL.BUTTONS.P_ENG)
elements["PNT_WHEEL_P_ENG"].sound = { { -2, -2 } }

elements["PNT_MODE_POWER"] =
    clickable.button("POWER", devices.ELECTRICS, device_commands.ELECTRICS.POWER, arguments.ELECTRICS.POWER_BUTTON)
elements["PNT_HORN"] = clickable.button("Horn", devices.WHEEL, device_commands.WHEEL.HORN, arguments.WHEEL.HORN)
elements["PNT_DOOR_LEFT"] = clickable.button("Left door", devices.DOORS, device_commands.DOORS.DOOR_LEFT_TOGGLE,
    arguments.DOORS.HANDLE_L, HANDLE_SPEED)
elements["PNT_DOOR_RIGHT"] = clickable.button("Right door", devices.DOORS, device_commands.DOORS.DOOR_RIGHT_TOGGLE,
    arguments.DOORS.HANDLE_R, HANDLE_SPEED)
elements["PNT_WINDOW_LEFT"] = clickable.spring_switch("Left window: down / up", devices.DOORS,
    device_commands.DOORS.WINDOW_LEFT_MOVE, arguments.DOORS.WINDOW_SWITCH_L)
elements["PNT_WINDOW_RIGHT"] = clickable.spring_switch("Right window: down / up", devices.DOORS,
    device_commands.DOORS.WINDOW_RIGHT_MOVE, arguments.DOORS.WINDOW_SWITCH_R)
elements["PNT_MIRROR_LEFT"] = clickable.lever_2("Left mirror: left/right (LMB drag, wheel) / up/down (RMB drag)",
    devices.MIRRORS, device_commands.MIRRORS.LEFT_ADJUST, device_commands.MIRRORS.LEFT_UP_DOWN,
    arguments.MIRRORS.SWITCH_LEFT)
elements["PNT_MIRROR_RIGHT"] = clickable.lever_2("Right mirror: left/right (LMB drag, wheel) / up/down (RMB drag)",
    devices.MIRRORS, device_commands.MIRRORS.RIGHT_ADJUST, device_commands.MIRRORS.RIGHT_UP_DOWN,
    arguments.MIRRORS.SWITCH_RIGHT)

-- Left click back (down to 1), right click forward (up to R). From the front: R N D 2 1
elements["PNT_GEAR"] = {
    class = { class_type.TUMB, class_type.TUMB },
    hint = "Gear: R / N / D / 2 / 1",
    device = devices.GEAR_SELECTOR,
    action = { device_commands.GEAR_SELECTOR.GEAR, device_commands.GEAR_SELECTOR.GEAR },
    arg = { arguments.GEAR_SELECTOR.LEVER, arguments.GEAR_SELECTOR.LEVER },
    arg_value = { 0.5, -0.5 },
    arg_lim = { { -1, 1 }, { -1, 1 } },
    cycle = false,
    animated = { true, true },
    animation_speed = { 6, 6 },
    use_OBB = true,
    updatable = true,
}
