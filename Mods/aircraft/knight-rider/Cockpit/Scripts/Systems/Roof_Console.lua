-- Class: avLuaDevice
-- Roof console: its buttons and labels, and the bars STRUCTURAL INTEGRITY, CPU TEMP and LASER CHARGE with their lamps.
-- With power, the buttons and labels glow dim and the 3 yellow lamps of each bar are on (lamps: each lamp separately
-- controllable); a button is lit while it is pressed and plays its tone (BUTTON_TONES). SCAN, RESET and SELECT work the
-- scanner, TRAJECTORY GUIDE (WHITE) opens its page on the active TV, VOICE PROJECTION (RED) lets KITT speak (Voice.lua)
-- (DEVICE_BUTTONS), RUN, STOP, FWD and REW work the music player (Music_Player.lua) and DATA opens its page on the
-- active TV; the other buttons do nothing else yet.
-- Labels (LABELS), lit with power: KNIGHT 2000 always, SCANNING while the scanner runs, RESET SCAN while all its lamps
-- are on at the start (Scanner.lua); the others dim.
-- STRUCTURAL INTEGRITY shows KITT_INTEGRITY (EFM: damage, 1 = intact); CPU TEMP and LASER CHARGE show fixed cells for
-- now (FIXED_CELLS). During the light test (KITT_LIGHT_TEST) Electrics.lua sets the bars and labels.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

-- Bars without a source yet: lit cells of 24
local FIXED_CELLS = { CPU_TEMP = 4, LASER_CHARGE = 0 }

local integrity = get_param_handle("KITT_INTEGRITY") -- EFM
local light_test = get_param_handle("KITT_LIGHT_TEST") -- Electrics.lua
local scanner = get_param_handle("KITT_SCANNER")       -- Scanner.lua: 1 = running
local scanner_reset = get_param_handle("KITT_SCANNER_RESET")

-- [command of a button] = argument of its light
local BUTTON_LIGHTS = {}
for name, command in pairs(device_commands.ROOF_CONSOLE.BUTTONS) do
    BUTTON_LIGHTS[command] = arguments.ROOF_CONSOLE.BUTTON_LIGHTS[name]
end
-- Buttons that work another device: [command of the button] = { device, command for it }
local DEVICE_BUTTONS = {
    [device_commands.ROOF_CONSOLE.BUTTONS.SCAN] = { devices.SCANNER, device_commands.SCANNER.TOGGLE },
    [device_commands.ROOF_CONSOLE.BUTTONS.RESET] = { devices.SCANNER, device_commands.SCANNER.RESET },
    [device_commands.ROOF_CONSOLE.BUTTONS.SELECT] = { devices.SCANNER, device_commands.SCANNER.SOUND_TOGGLE },
    [device_commands.ROOF_CONSOLE.BUTTONS.WHITE] = { devices.CENTER_CONSOLE,
        device_commands.CENTER_CONSOLE.TRAJECTORY_GUIDE },
    [device_commands.ROOF_CONSOLE.BUTTONS.RED] = { devices.VOICE, device_commands.VOICE.PROJECTION }, -- VOICE PROJECTION
    -- Music player (Music_Player.lua)
    [device_commands.ROOF_CONSOLE.BUTTONS.RUN] = { devices.MUSIC_PLAYER, device_commands.MUSIC_PLAYER.PLAY },
    [device_commands.ROOF_CONSOLE.BUTTONS.STOP] = { devices.MUSIC_PLAYER, device_commands.MUSIC_PLAYER.STOP },
    [device_commands.ROOF_CONSOLE.BUTTONS.FWD] = { devices.MUSIC_PLAYER, device_commands.MUSIC_PLAYER.NEXT },
    [device_commands.ROOF_CONSOLE.BUTTONS.REW] = { devices.MUSIC_PLAYER, device_commands.MUSIC_PLAYER.PREVIOUS },
    [device_commands.ROOF_CONSOLE.BUTTONS.DATA] = { devices.CENTER_CONSOLE, device_commands.CENTER_CONSOLE.MUSIC_PAGE },
}
-- Tone of each button when it is pressed (Sounds/sdef/KITT/DTMF), at the roof console
local BUTTON_TONES = {
    SCAN = "dtmf_3_norm", RESET = "dtmf_1_norm", SELECT = "dtmf_2_norm",
    STOP = "dtmf_4_norm", REW = "dtmf_5_norm", COMM = "dtmf_6_norm", TEST = "dtmf_7_norm", FWD = "dtmf_8_norm",
    DATA = "dtmf_9_norm", RUN = "dtmf_0_norm", WHITE = "dtmf_star_norm",
    -- RED = "dtmf_hash_norm", -- VOICE PROJECTION: silent for now, KITT's voice follows (Voice.lua)
}
local TONES_AT = { 0.35, 0.3, 0.385 } -- metres from the driver's eyes (forward, up, right): the roof console
-- Labels that light up, with power: [label] = function that returns true while it is lit
local LABELS = {
    KNIGHT_2000 = function() return true end,
    SCANNING = function() return math.floor(tools.read(scanner, 0, 3) + 0.5) == 1 end,
    RESET_SCAN = function() return tools.is_on(scanner_reset) end,
}

local power = false
local label_values = {} -- [label] = value written last
local tones = {}        -- [command of a button] = sound

function post_initialize()
    local host = create_sound_host("KITT_ROOF_TONES", "3D", TONES_AT[1], TONES_AT[2], TONES_AT[3])
    for name, tone in pairs(BUTTON_TONES) do
        tones[device_commands.ROOF_CONSOLE.BUTTONS[name]] = host:create_sound("KITT/DTMF/" .. tone)
    end
end
-- [bar name] = { left, middle, right }: true = on (from the driver's left)
local lamps = {}
for name in pairs(arguments.ROOF_CONSOLE.BAR_LAMPS) do lamps[name] = { true, true, true } end

-- Every label: lit, dim or dark; writes only changes
local function show_labels()
    local light = lights.ROOF_CONSOLE
    for name, argument in pairs(arguments.ROOF_CONSOLE.LABEL_LIGHTS) do
        local value = power and (LABELS[name] and LABELS[name]() and light.LABEL or light.LABEL_DIM) or 0
        if value ~= label_values[name] then
            label_values[name] = value
            tools.set(argument, value)
        end
    end
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        tools.set(arguments.ROOF_CONSOLE.BUTTON_LIGHTS, power and lights.ROOF_CONSOLE.BUTTON_DIM or 0)
        for name, argument in pairs(arguments.ROOF_CONSOLE.BAR_LAMPS) do
            tools.set_lamps(argument, power and lamps[name] or {})
        end
        if not power then tools.set(arguments.ROOF_CONSOLE.BARS, 0) end
        show_labels()
    elseif BUTTON_LIGHTS[command] and power then
        -- A button: lit while it is pressed; a button of DEVICE_BUTTONS also works its device when pressed
        local light = lights.ROOF_CONSOLE
        tools.set(BUTTON_LIGHTS[command], value > 0 and light.BUTTON or light.BUTTON_DIM)
        if value > 0 and tones[command] then tones[command]:play_once() end
        local target = DEVICE_BUTTONS[command]
        local target_device = value > 0 and target and GetDevice(target[1])
        if target_device then target_device:SetCommand(target[2], 1) end
    end
end

make_default_activity(0.05)

function update()
    if not power or tools.is_on(light_test) then return end
    show_labels()
    tools.set(arguments.ROOF_CONSOLE.BARS.STRUCTURAL_INTEGRITY, tools.read(integrity, 0, 1))
    for name, count in pairs(FIXED_CELLS) do tools.set(arguments.ROOF_CONSOLE.BARS[name], count / 24) end
end
