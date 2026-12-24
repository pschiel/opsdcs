-- The KITT commands of the controls, for both keyboard/default.lua and joystick/default.lua, so every command can be
-- bound on every device. combos: the default keys (only the keyboard uses them). Needs devices.lua and command_defs.lua.
--   local kitt = dofile(folder .. "../commands.lua")
local SYSTEMS, LIGHTS, BODY = _("KITT Systems"), _("KITT Lights"), _("KITT Doors and Windows")
local DRIVING = _("KITT Driving")
local WHEEL, CENTER, ROOF = _("KITT Steering Wheel"), _("KITT Center Console"), _("KITT Roof Console")
local MUSIC = _("KITT Music Player")

-- A key with the command of a clickable point also moves that point. It needs up and value_up: otherwise, the point
-- stays pressed, and DCS ignores the next press (door handles, window switches, horn).
local list = {
    { down = device_commands.GEAR_SELECTOR.STEP, value_down = 1, cockpit_device_id = devices.GEAR_SELECTOR, name = _("Gear - forward (1 > 2 > D > N > R)"), category = DRIVING },
    { down = device_commands.GEAR_SELECTOR.STEP, value_down = -1, cockpit_device_id = devices.GEAR_SELECTOR, name = _("Gear - back (R > N > D > 2 > 1)"), category = DRIVING },
    { combos = { { key = "Home", reformers = { "RShift" } } }, down = device_commands.EFM.ENGINE_START_STOP, value_down = 1, name = _("Engine - start/stop"), category = DRIVING }, -- no cockpit_device_id: the EFM gets it
    { combos = { { key = "Space" } }, down = device_commands.EFM.HANDBRAKE, up = device_commands.EFM.HANDBRAKE, value_down = 1, value_up = 0, name = _("Handbrake (hold)"), category = DRIVING }, -- the EFM gets it
    { down = device_commands.WHEEL.HORN, up = device_commands.WHEEL.HORN, value_down = 1, value_up = 0, cockpit_device_id = devices.WHEEL, name = _("Horn (hold)"), category = DRIVING },
    { down = device_commands.ELECTRICS.POWER, up = device_commands.ELECTRICS.POWER, value_down = 1, value_up = 0, cockpit_device_id = devices.ELECTRICS, name = _("Power - on/off"), category = SYSTEMS },
    { combos = { { key = "O" } }, down = device_commands.WHEEL.BUTTONS.P_ENG, up = device_commands.WHEEL.BUTTONS.P_ENG, value_down = 1, value_up = 0, cockpit_device_id = devices.ELECTRICS, name = _("P ENG - startup sequence"), category = SYSTEMS },
    { combos = { { key = "1" } }, down = device_commands.DRIVE.BUTTONS.AUTO, up = device_commands.DRIVE.BUTTONS.AUTO, value_down = 1, value_up = 0, cockpit_device_id = devices.DRIVE, name = _("Auto Cruise - on/off"), category = DRIVING },
    { combos = { { key = "2" } }, down = device_commands.DRIVE.BUTTONS.NORM, up = device_commands.DRIVE.BUTTONS.NORM, value_down = 1, value_up = 0, cockpit_device_id = devices.DRIVE, name = _("Normal Cruise - on/off"), category = DRIVING },
    { combos = { { key = "3" } }, down = device_commands.DRIVE.BUTTONS.PURSUIT, up = device_commands.DRIVE.BUTTONS.PURSUIT, value_down = 1, value_up = 0, cockpit_device_id = devices.DRIVE, name = _("Pursuit - on/off"), category = DRIVING },

    { combos = { { key = "S", reformers = { "LAlt" } } }, down = device_commands.SCANNER.TOGGLE, value_down = 1, cockpit_device_id = devices.SCANNER, name = _("Scanner - on/off"), category = SYSTEMS },
    { combos = { { key = "S", reformers = { "LAlt", "LShift" } } }, down = device_commands.SCANNER.SOUND_TOGGLE, value_down = 1, cockpit_device_id = devices.SCANNER, name = _("Scanner sound - on/off"), category = SYSTEMS },
    { down = device_commands.SCANNER.RESET, value_down = 1, cockpit_device_id = devices.SCANNER, name = _("Scanner - reset (start over)"), category = SYSTEMS },
    { combos = { { key = "=", reformers = { "LAlt" } } }, down = device_commands.SCANNER.SPEED_CHANGE, value_down = 1, cockpit_device_id = devices.SCANNER, name = _("Scanner - faster"), category = SYSTEMS },
    { combos = { { key = "-", reformers = { "LAlt" } } }, down = device_commands.SCANNER.SPEED_CHANGE, value_down = -1, cockpit_device_id = devices.SCANNER, name = _("Scanner - slower"), category = SYSTEMS },
    { combos = { { key = "W", reformers = { "LAlt" } } }, down = device_commands.WIPERS.NEXT, value_down = 1, cockpit_device_id = devices.WIPERS, name = _("Wipers - interval/continuous/off"), category = SYSTEMS },
    { down = device_commands.WHEEL.BUTTONS["8PL1"], up = device_commands.WHEEL.BUTTONS["8PL1"], value_down = 1, value_up = 0, cockpit_device_id = devices.WHEEL, name = _("Passive Laser Restraint (PL1)"), category = WHEEL },
    { combos = { { key = "T", reformers = { "LAlt" } } }, down = device_commands.WHEEL.BUTTONS.TURBO_BOOST, up = device_commands.WHEEL.BUTTONS.TURBO_BOOST, value_down = 1, value_up = 0, cockpit_device_id = devices.WHEEL, name = _("Turbo Boost"), category = WHEEL },
    { combos = { { key = "R", reformers = { "LAlt" } } }, down = device_commands.WHEEL.BUTTONS["6RM"], up = device_commands.WHEEL.BUTTONS["6RM"], value_down = 1, value_up = 0, cockpit_device_id = devices.WHEEL, name = _("Contacts report (6RM)"), category = WHEEL },
    { down = device_commands.CHASE_CAMERA.TOGGLE, value_down = 1, cockpit_device_id = devices.CHASE_CAMERA, name = _("Chase camera - on/off (F2/F1)"), category = SYSTEMS },
    -- Trailer ramp (Cockpit/Scripts/Systems/Trailer_Ramp.lua): only with the mission script Scripts/kitt-ramp.lua
    { down = device_commands.TRAILER_RAMP.TOGGLE, value_down = 1, cockpit_device_id = devices.TRAILER_RAMP, name = _("Trailer ramp - open/close"), category = SYSTEMS },
    { down = device_commands.TRAILER_RAMP.AUTO, value_down = 1, cockpit_device_id = devices.TRAILER_RAMP, name = _("Trailer ramp - automatic on/off"), category = SYSTEMS },
    -- Music player (Cockpit/Scripts/Systems/Music_Player.lua): no control in the cockpit, only these bindings
    { down = device_commands.MUSIC_PLAYER.VOLUME, value_down = 1, cockpit_device_id = devices.MUSIC_PLAYER, name = _("Music - volume up"), category = MUSIC },
    { down = device_commands.MUSIC_PLAYER.VOLUME, value_down = -1, cockpit_device_id = devices.MUSIC_PLAYER, name = _("Music - volume down"), category = MUSIC },
    { combos = { { key = "V", reformers = { "LAlt" } } }, down = device_commands.ROOF_CONSOLE.BUTTONS.RED, up = device_commands.ROOF_CONSOLE.BUTTONS.RED, value_down = 1, value_up = 0, cockpit_device_id = devices.ROOF_CONSOLE, name = _("Voice Projection"), category = ROOF },
    { combos = { { key = "G", reformers = { "LAlt" } } }, down = device_commands.ROOF_CONSOLE.BUTTONS.WHITE, up = device_commands.ROOF_CONSOLE.BUTTONS.WHITE, value_down = 1, value_up = 0, cockpit_device_id = devices.ROOF_CONSOLE, name = _("Trajectory Guide"), category = ROOF },
    { combos = { { key = "Num+" } }, down = device_commands.CENTER_CONSOLE.KEYS.PLUS, up = device_commands.CENTER_CONSOLE.KEYS.PLUS, value_down = 1, value_up = 0, cockpit_device_id = devices.CENTER_CONSOLE, name = _("Keypad +"), category = CENTER },
    { combos = { { key = "Num-" } }, down = device_commands.CENTER_CONSOLE.KEYS.MINUS, up = device_commands.CENTER_CONSOLE.KEYS.MINUS, value_down = 1, value_up = 0, cockpit_device_id = devices.CENTER_CONSOLE, name = _("Keypad -"), category = CENTER },
    { combos = { { key = "NumEnter" } }, down = device_commands.CENTER_CONSOLE.KEYS.OK, up = device_commands.CENTER_CONSOLE.KEYS.OK, value_down = 1, value_up = 0, cockpit_device_id = devices.CENTER_CONSOLE, name = _("Keypad OK"), category = CENTER },
    { combos = { { key = "W", reformers = { "LAlt", "LShift" } } }, down = device_commands.WINGS.TOGGLE, value_down = 1, cockpit_device_id = devices.WINGS, name = _("Wings - open/close"), category = SYSTEMS },

    { combos = { { key = "J" } }, down = device_commands.LIGHTS.HEADLIGHTS_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Headlights - on/off"), category = LIGHTS },
    { combos = { { key = "K" } }, down = device_commands.LIGHTS.FRONT_LIGHTS_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Fog lights - on/off"), category = LIGHTS },
    { combos = { { key = "Q", reformers = { "LAlt" } } }, down = device_commands.LIGHTS.TURN_LEFT_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Turn signal left - on/off"), category = LIGHTS },
    { combos = { { key = "E", reformers = { "LAlt" } } }, down = device_commands.LIGHTS.TURN_RIGHT_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Turn signal right - on/off"), category = LIGHTS },
    { combos = { { key = "X", reformers = { "LAlt" } } }, down = device_commands.LIGHTS.HAZARD_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Hazard lights - on/off"), category = LIGHTS },
    { down = device_commands.LIGHTS.DOME_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Dome light - off/auto/on"), category = LIGHTS },
    { down = device_commands.ELECTRICS.LIGHT_TEST_TOGGLE, value_down = 1, cockpit_device_id = devices.ELECTRICS, name = _("Light test - on/off"), category = LIGHTS },
    { down = device_commands.LIGHTS.FOOTWELL_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Footwell lights - on/off"), category = LIGHTS },
    { combos = { { key = "U", reformers = { "LAlt" } } }, down = device_commands.LIGHTS.UNDERGLOW_TOGGLE, value_down = 1, cockpit_device_id = devices.LIGHTS, name = _("Underglow (SPM) - on/off"), category = LIGHTS },

    { combos = { { key = "C", reformers = { "LCtrl" } } }, down = device_commands.DOORS.DOOR_LEFT_TOGGLE, up = device_commands.DOORS.DOOR_LEFT_TOGGLE, value_down = 1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Left door - open/close"), category = BODY },
    { combos = { { key = "D", reformers = { "LAlt" } } }, down = device_commands.DOORS.WINDOW_LEFT_MOVE, up = device_commands.DOORS.WINDOW_LEFT_MOVE, value_down = 1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Left window - down (hold)"), category = BODY },
    { combos = { { key = "D", reformers = { "LAlt", "LShift" } } }, down = device_commands.DOORS.WINDOW_LEFT_MOVE, up = device_commands.DOORS.WINDOW_LEFT_MOVE, value_down = -1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Left window - up (hold)"), category = BODY },
    { combos = { { key = "C", reformers = { "LCtrl", "LShift" } } }, down = device_commands.DOORS.DOOR_RIGHT_TOGGLE, up = device_commands.DOORS.DOOR_RIGHT_TOGGLE, value_down = 1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Right door - open/close"), category = BODY },
    { combos = { { key = "A", reformers = { "LAlt" } } }, down = device_commands.DOORS.WINDOW_RIGHT_MOVE, up = device_commands.DOORS.WINDOW_RIGHT_MOVE, value_down = 1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Right window - down (hold)"), category = BODY },
    { combos = { { key = "A", reformers = { "LAlt", "LShift" } } }, down = device_commands.DOORS.WINDOW_RIGHT_MOVE, up = device_commands.DOORS.WINDOW_RIGHT_MOVE, value_down = -1, value_up = 0, cockpit_device_id = devices.DOORS, name = _("Right window - up (hold)"), category = BODY },
    -- Mirrors (Cockpit/Scripts/Systems/Mirrors.lua): move while held
    { down = device_commands.MIRRORS.LEFT_MOVE_UP_DOWN, up = device_commands.MIRRORS.LEFT_MOVE_UP_DOWN, value_down = 1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Left mirror - up (hold)"), category = BODY },
    { down = device_commands.MIRRORS.LEFT_MOVE_UP_DOWN, up = device_commands.MIRRORS.LEFT_MOVE_UP_DOWN, value_down = -1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Left mirror - down (hold)"), category = BODY },
    { down = device_commands.MIRRORS.LEFT_MOVE_LEFT_RIGHT, up = device_commands.MIRRORS.LEFT_MOVE_LEFT_RIGHT, value_down = -1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Left mirror - left (hold)"), category = BODY },
    { down = device_commands.MIRRORS.LEFT_MOVE_LEFT_RIGHT, up = device_commands.MIRRORS.LEFT_MOVE_LEFT_RIGHT, value_down = 1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Left mirror - right (hold)"), category = BODY },
    { down = device_commands.MIRRORS.RIGHT_MOVE_UP_DOWN, up = device_commands.MIRRORS.RIGHT_MOVE_UP_DOWN, value_down = 1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Right mirror - up (hold)"), category = BODY },
    { down = device_commands.MIRRORS.RIGHT_MOVE_UP_DOWN, up = device_commands.MIRRORS.RIGHT_MOVE_UP_DOWN, value_down = -1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Right mirror - down (hold)"), category = BODY },
    { down = device_commands.MIRRORS.RIGHT_MOVE_LEFT_RIGHT, up = device_commands.MIRRORS.RIGHT_MOVE_LEFT_RIGHT, value_down = -1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Right mirror - left (hold)"), category = BODY },
    { down = device_commands.MIRRORS.RIGHT_MOVE_LEFT_RIGHT, up = device_commands.MIRRORS.RIGHT_MOVE_LEFT_RIGHT, value_down = 1, value_up = 0, cockpit_device_id = devices.MIRRORS, name = _("Right mirror - right (hold)"), category = BODY },
}

-- Every other button of the steering wheel, the center console (buttons and keypad) and the roof console, without a
-- default key: press and release, like its clickable point
local NAMES = {
    QUESTION = "?", QUESTION_1 = "? (red)", WHITE = "TRAJECTORY GUIDE", RED = "VOICE PROJECTION", HASH = "#", DOT = ".",
    MINUS = "-", PLUS = "+", CENTER = "Reset to center", CLEAR = "CL (clear)", OK = "OK (return)",
}
local bound = {}
for index = 1, #list do
    local entry = list[index]
    bound[tostring(entry.cockpit_device_id) .. ":" .. tostring(entry.down)] = true
end
local function add_buttons(device, commands, prefix, category, skip)
    local keys = {}
    for key in pairs(commands) do keys[#keys + 1] = key end
    table.sort(keys)
    for index = 1, #keys do
        local key = keys[index]
        local command = commands[key]
        if not bound[tostring(device) .. ":" .. tostring(command)] and not (skip and skip[key]) then
            list[#list + 1] = { down = command, up = command, value_down = 1, value_up = 0, cockpit_device_id = device,
                name = _(prefix .. (NAMES[key] or key:gsub("_", " "))), category = category }
        end
    end
end
add_buttons(devices.WHEEL, device_commands.WHEEL.BUTTONS, "Wheel - ", WHEEL, { P_ENG = true }) -- P ENG: Electrics
add_buttons(devices.CENTER_CONSOLE, device_commands.CENTER_CONSOLE.BUTTONS, "Center console - ", CENTER)
add_buttons(devices.CENTER_CONSOLE, device_commands.CENTER_CONSOLE.KEYS, "Keypad ", CENTER)
add_buttons(devices.ROOF_CONSOLE, device_commands.ROOF_CONSOLE.BUTTONS, "Roof console - ", ROOF)

return list