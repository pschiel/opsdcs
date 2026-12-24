-- Class: avLuaDevice
-- Steering wheel: with power, the logo on the horn and the 20 buttons around it glow; a button is lit while it is
-- pressed, except 5F (Wings.lua lights it while its tone plays) and 8PL1 (lit while its tone plays). P ENG's clickable
-- goes to Electrics.lua (startup sequence; so its light stays dim). The EFM turns the wheel.
-- Buttons that work other devices (FORWARD): 5F the wings, AUTO ROOF L/R the doors, P IND the hazard lights, 6RM KITT's
-- contacts report (Voice.lua). P IND and 6RM play a tone (FORWARD_TONES). 6RM lamps: red with power, yellow while the
-- report waits, green while KITT speaks it (KITT_VOICE_CONTACTS_STATE). The other forwarding buttons' lamps
-- are set by those devices (Wings.lua, Doors.lua, Lights.lua; P ENG and LIC PLATE: Electrics.lua, Lights.lua).
-- Own buttons:
--   SILENT MODE: steps KITT_SILENT_MODE through normal, no engine sound, no jet sound, neither (SILENT_MODES); the EFM
--   passes it to the sounder. Lamps: red with power, yellow without the engine sound, green without the jet sound.
--   TURBO BOOST: plays TURBO_TONE and counts the press in KITT_TURBO_BOOST_REQUEST: the EFM boosts at the angle of
--   the Trajectory Guide (EFM/src/fm/turbo.h). Lamps green with power, red while the boost runs
--   (KITT_TURBO_BOOST_STATE above 0, until KITT is on its wheels again).
--   SKI MODE: plays SKI_TONE and counts the press in KITT_SKI_MODE_REQUEST: the EFM drives on the two right wheels for a
--   while (EFM/src/fm/ski.h), KITT_EFM_SKI_DELAY s later. Lamps: red with power, yellow and green too from the press
--   until it ends (KITT_SKI_MODE_STATE above 0).
--   8PL1 (Passive Laser Restraint): plays LASER_TONE and shows the laser page on the left TV (KITT_TV_LEFT), the
--   wireframe on the right one (KITT_TV_RIGHT); the button is lit while the tone plays (LASER_TIME). Lamps: red with
--   power; green and yellow too after a press, until the power goes off.
--   P AUX: lamps red and yellow with power, green too in the flying mode (KITT_AIR_MODE, Wings.lua). The button steps
--   the screens of the text display in guidance mode (Navigation.lua).
-- The other buttons and the horn do nothing else yet.
--   KITT_HORN: 1 while the horn is pressed.
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local buttons = device_commands.WHEEL.BUTTONS
local lamps = arguments.WHEEL.LAMPS

-- SILENT MODE: KITT_SILENT_MODE in the order of the presses; engine / jet = that sound is off
local SILENT_MODES = { { engine = false, jet = false }, { engine = true, jet = false }, { engine = false, jet = true },
    { engine = true, jet = true } }
local TURBO_TONE = "dtmf_1_norm"
local SKI_TONE = "dtmf_1_norm"
-- Tones of buttons that work another device (FORWARD), played on press
local FORWARD_TONES = { P_IND = "dtmf_6_norm", ["6RM"] = "dtmf_2_norm" }
-- 8PL1: its tone and the seconds it plays (Sounds/Sources/make_dtmf.py)
local LASER_TONE, LASER_TIME = "dtmf_3_norm", 0.30
local TONES_AT = { 0.3, -0.25, 0.0 } -- metres from the driver's eyes (forward, up, right): the steering wheel
-- Subpage numbers by name: the position in Displays/TV/TV_page_list.lua
local PAGE = {}
for number, name in ipairs(dofile(LockOn_Options.script_path .. "Displays/TV/TV_page_list.lua")) do PAGE[name] = number end
local tv_left = get_param_handle("KITT_TV_LEFT") -- Center_Console.lua
local tv_right = get_param_handle("KITT_TV_RIGHT")

local horn = get_param_handle("KITT_HORN")
horn:set(0)
local silent = get_param_handle("KITT_SILENT_MODE") -- 0..3: index in SILENT_MODES minus 1; EFM, sounder
silent:set(0)

-- [command of a button] = argument of its light
local BUTTON_LIGHTS = {}
for name, command in pairs(buttons) do BUTTON_LIGHTS[command] = arguments.WHEEL.BUTTON_LIGHTS[name] end
-- Not lit while pressed: Wings.lua lights 5F while its tone plays, this device 8PL1 (both also for the key)
local LIT_BY_TARGET = { [buttons["5F"]] = true, [buttons["8PL1"]] = true }

-- Buttons that work another device: [command of a button] = { device, command }
local FORWARD = {
    [buttons["5F"]] = { device = devices.WINGS, command = device_commands.WINGS.TOGGLE },
    [buttons.AUTO_ROOF_L] = { device = devices.DOORS, command = device_commands.DOORS.DOOR_LEFT_TOGGLE },
    [buttons.AUTO_ROOF_R] = { device = devices.DOORS, command = device_commands.DOORS.DOOR_RIGHT_TOGGLE },
    [buttons.P_IND] = { device = devices.LIGHTS, command = device_commands.LIGHTS.HAZARD_TOGGLE },
    [buttons["6RM"]] = { device = devices.VOICE, command = device_commands.VOICE.CONTACTS }, -- contacts report
    [buttons.P_AUX] = { device = devices.NAVIGATION, command = device_commands.NAVIGATION.PAGE }, -- guidance screens
}

local turbo_request = get_param_handle("KITT_TURBO_BOOST_REQUEST") -- presses of TURBO BOOST, for the EFM
turbo_request:set(0)
local turbo_state = get_param_handle("KITT_TURBO_BOOST_STATE") -- EFM: 0 = idle, 1 launch, 2 boost, 3 coast, 4 road,
                                                                -- 5 armed

local ski_request = get_param_handle("KITT_SKI_MODE_REQUEST") -- presses of SKI MODE, for the EFM
ski_request:set(0)
local ski_state = get_param_handle("KITT_SKI_MODE_STATE") -- EFM: 0 = idle, 1 lift, 2 hold, 3 drop, 4 armed

local power = false
local ski_on = false -- the ski mode runs: yellow and green SKI MODE lamps
local ski_tone = nil
local turbo_on = false -- the boost runs: red TURBO BOOST lamp
local turbo_tone = nil
local laser_active = false -- pressed since the power came on: green and yellow lamps
local laser_until = nil    -- model time when the button 8PL1 goes back to dim, nil = not lit
local laser_tone = nil
local air_mode = get_param_handle("KITT_AIR_MODE") -- Wings.lua: 1 while the wings are fully open
local air_lamps_on = nil                            -- the last flying mode shown on the P AUX lamps
local forward_tones = {} -- [command of a button] = sound
-- 6RM: KITT's contacts report (Voice.lua): 0 = idle, 1 = waiting for it, 2 = speaking
local contacts_state = get_param_handle("KITT_VOICE_CONTACTS_STATE")
local contacts_shown = nil -- the last state on the 6RM lamps

function post_initialize()
    local host = create_sound_host("KITT_WHEEL_TONES", "3D", TONES_AT[1], TONES_AT[2], TONES_AT[3])
    turbo_tone = host:create_sound("KITT/DTMF/" .. TURBO_TONE)
    ski_tone = host:create_sound("KITT/DTMF/" .. SKI_TONE)
    laser_tone = host:create_sound("KITT/DTMF/" .. LASER_TONE)
    for name, tone in pairs(FORWARD_TONES) do forward_tones[buttons[name]] = host:create_sound("KITT/DTMF/" .. tone) end
end

-- Lamps of the own buttons (green, yellow, red)
local function silent_lamps()
    local mode = SILENT_MODES[math.floor(tools.read(silent, 0, 3) + 0.5) + 1]
    tools.set_lamps(lamps.SILENT_MODE, { power and mode.jet, power and mode.engine, power })
end
local function turbo_lamps()
    tools.set_lamps(lamps.TURBO_BOOST, { power, false, power and turbo_on })
end
local function ski_lamps()
    tools.set_lamps(lamps.SKI_MODE, { power and ski_on, power and ski_on, power })
end
local function laser_lamps()
    local active = power and laser_active
    tools.set_lamps(lamps["8PL1"], { active, active, power })
    tools.set(BUTTON_LIGHTS[buttons["8PL1"]],
        power and laser_until ~= nil and lights.WHEEL.BUTTON or power and lights.WHEEL.BUTTON_DIM or 0)
end
local function aux_lamps()
    air_lamps_on = tools.is_on(air_mode)
    tools.set_lamps(lamps.P_AUX, { power and air_lamps_on, power, power })
end
-- 6RM: red with power, yellow while the report waits, green while KITT speaks it
local function contacts_lamps()
    contacts_shown = math.floor(tools.read(contacts_state, 0, 2) + 0.5)
    tools.set_lamps(lamps["6RM"], { power and contacts_shown == 2, power and contacts_shown == 1, power })
end

function SetCommand(command, value)
    if command == device_commands.WHEEL.HORN then
        horn:set(value)
    elseif command == device_commands.POWER then
        power = value > 0
        laser_until, laser_active = nil, false
        tools.set(arguments.WHEEL.BUTTON_LIGHTS, power and lights.WHEEL.BUTTON_DIM or 0)
        tools.set(arguments.WHEEL.LOGO, power and lights.WHEEL.LOGO or 0)
        silent_lamps()
        turbo_lamps()
        ski_lamps()
        laser_lamps()
        aux_lamps()
        contacts_lamps()
    elseif BUTTON_LIGHTS[command] and power then
        -- A button: lit while it is pressed
        if not LIT_BY_TARGET[command] then
            tools.set(BUTTON_LIGHTS[command], value > 0 and lights.WHEEL.BUTTON or lights.WHEEL.BUTTON_DIM)
        end
        if value <= 0 then return end
        local forward = FORWARD[command]
        local target = forward and GetDevice(forward.device)
        if target then target:SetCommand(forward.command, 1) end
        if forward_tones[command] then forward_tones[command]:play_once() end
        if command == buttons.SILENT_MODE then
            silent:set((math.floor(tools.read(silent, 0, 3) + 0.5) + 1) % #SILENT_MODES)
            silent_lamps()
        elseif command == buttons.TURBO_BOOST then
            if turbo_tone then turbo_tone:play_once() end
            turbo_request:set(turbo_request:get() + 1)
        elseif command == buttons.SKI_MODE then
            if ski_tone then ski_tone:play_once() end
            ski_request:set(ski_request:get() + 1)
        elseif command == buttons["8PL1"] then
            if laser_tone then laser_tone:play_once() end
            tv_left:set(PAGE.laser)
            tv_right:set(PAGE.wireframe)
            laser_until, laser_active = get_model_time() + LASER_TIME, true
            laser_lamps()
        end
    end
end

-- For the timed lamp of 8PL1, the boost (TURBO BOOST), the ski mode (SKI MODE) and the flying mode (P AUX)
make_default_activity(0.05)

function update()
    local now = get_model_time()
    if tools.is_on(air_mode) ~= air_lamps_on then aux_lamps() end -- only on a change (the light test sets them too)
    if math.floor(tools.read(contacts_state, 0, 2) + 0.5) ~= contacts_shown then contacts_lamps() end
    local boosting = tools.read(turbo_state, 0, 5) > 0.5
    if boosting ~= turbo_on then -- only on a change
        turbo_on = boosting
        turbo_lamps()
    end
    local skiing = tools.read(ski_state, 0, 4) > 0.5
    if skiing ~= ski_on then -- only on a change
        ski_on = skiing
        ski_lamps()
    end
    if laser_until and now >= laser_until then
        laser_until = nil
        laser_lamps()
    end
end
