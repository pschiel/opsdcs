-- Class: avSimpleElectricSystem
-- Electric system: the POWER button switches the battery; it is off at a cold start. A hot start (ground or air) runs
-- P ENG at once: power, engine, startup sequence (HOT_STARTS). With power, Electrics switches the
-- devices on one after another (POWER_UP, the power-up sequence): each gets device_commands.POWER (1 or 0) and sets its
-- own lights.
--   KITT_POWER: 1 while the bus has power. KITT_POWER_BUS: voltage of DC bus 1 (power_bus_handle of avSimpleRWR and
--   avSimpleRadar, if they come). KITT_BATTERY_CHARGE: 0..1, a simple model (CHARGE_*); shown by CAPACITY STATUS.
--   KITT_LIGHT_TEST: 1 = light test, with power (it ends when the power goes off). Electrics sets the lights in TEST to
--   their test values and puts the old values back afterwards, so a light that a device changes during the test (drive
--   mode, SYST. RDY) gets its old value back. The LCDs and the voice box read the parameter themselves. The light test
--   key toggles it; Export can set it too.
-- The POWER button plays POWER_TONE.
-- Own lights: the lamp of the POWER button and the glow of all bars, lamp rows and lamp groups, both on with power.
-- The lamps above P ENG (P_ENG_LAMPS) follow the startup sequence: red with power (ready), then yellow with IGNITORS
-- and green with P2/P4; after it they show what runs: red with power, yellow while the drive engine turns
-- (KITT_ENGINE_RPM), green while the jet turns (KITT_JET_N1, EFM/src/fm/jet.h). In the air with jet only
-- (KITT_JET_ONLY) the drive engine stops: red and green. Back to red when everything stops.
-- With power, the buttons beside the voice box glow dim; Lights.lua turns on the parking lights. The EFM starts the
-- engine only with power and stops it when the power goes off.
-- P ENG on the steering wheel starts everything, or stops the engine while it turns (KITT_ENGINE_RPM above 0, or jet
-- only): it switches the power on if it is off, starts the engine once the power is on (ENGINE_START_STOP to the
-- EFM) and TONES_DELAY later the startup sequence (STARTUP), as in the series, once per engine run: one tone after
-- another lights the four startup lamps above the voice box, then the buttons beside it in pairs. They stay lit until
-- P ENG stops the engine, the engine stops otherwise or the power goes off; then the next P ENG plays the sequence
-- again, also while the engine still spins down after P ENG stopped it (it starts again then).
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local STARTUP_TONES = true -- false: the startup sequence lights its lamps without the tones
local MIN_VOLTS = 20 -- the bus counts as powered above this
-- KITT_BATTERY_CHARGE (CAPACITY STATUS, 0 = empty, 1 = full): at the start, and per minute with power without the
-- engine (drain) and with the engine running (charge)
local CHARGE_START, CHARGE_DRAIN, CHARGE_RATE = 0.9, 0.005, 0.02
local TONES_DELAY = 0.3 -- seconds from P ENG (engine start) to the first startup tone
-- Startup sequence: seconds after P ENG, DTMF tone (Sounds/sdef/KITT/DTMF, measured from the series with
-- Sounds/Sources/find_tones.py) and the lamps it lights
local STARTUP_LAMPS, VOICE_BUTTONS = arguments.STARTUP_LIGHTS, arguments.VOICE.BUTTON_LIGHTS
local STARTUP = {
    { time = 0.00, tone = "dtmf_0_short", lamps = { STARTUP_LAMPS.POWER }, value = lights.STARTUP },
    { time = 0.35, tone = "dtmf_8_short", lamps = { STARTUP_LAMPS.FUEL_ON }, value = lights.STARTUP },
    { time = 0.70, tone = "dtmf_5_short", lamps = { STARTUP_LAMPS.MIN_RPM }, value = lights.STARTUP },
    { time = 1.05, tone = "dtmf_1_norm", lamps = { STARTUP_LAMPS.IGNITORS }, value = lights.STARTUP, p_eng = 2 },
    { time = 1.40, tone = "dtmf_6_short", lamps = { VOICE_BUTTONS.AIR, VOICE_BUTTONS.S1 }, value = lights.VOICE.BUTTON },
    { time = 1.75, tone = "dtmf_8_short", lamps = { VOICE_BUTTONS.OIL, VOICE_BUTTONS.S2 }, value = lights.VOICE.BUTTON },
    { time = 2.10, tone = "dtmf_4_short", lamps = { VOICE_BUTTONS.P1, VOICE_BUTTONS.P3 }, value = lights.VOICE.BUTTON },
    { time = 2.45, tone = "dtmf_2_norm", lamps = { VOICE_BUTTONS.P2, VOICE_BUTTONS.P4 }, value = lights.VOICE.BUTTON,
        p_eng = 3 },
}
-- Lamps above P ENG on the steering wheel: with power red (1); p_eng in STARTUP: from that step on red and yellow
-- (2, with IGNITORS), all three (3, with P2 and P4)
local P_ENG_LAMPS = arguments.WHEEL.LAMPS.P_ENG
local POWER_TONE = "dtmf_1_norm" -- the POWER button
local TONES_AT = { 0.6, -0.3, 0.385 } -- metres from the driver's eyes (forward, up, right): the middle of the dashboard
-- The devices that need power: seconds after the power comes on until each one gets it
local POWER_UP = {
    [devices.LIGHTS] = 0,
    [devices.WHEEL] = 0,
    [devices.CENTER_CONSOLE] = 0,
    [devices.ROOF_CONSOLE] = 0,
    [devices.DRIVE] = 0.1,
    [devices.TACHOMETER] = 0.1,
    [devices.SPEEDOMETER] = 0.2,
    [devices.SENSORS] = 0.2,
    [devices.NAVIGATION] = 0.2,
    [devices.VOICE] = 0.3,
    [devices.MUSIC_PLAYER] = 0.3,
    [devices.AUTO_CRUISE] = 0,
}
-- Light test: each group of arguments and its value during the test. Bars and lamp groups: 1 = all cells.
local TEST = {
    { group = arguments.WHEEL.BUTTON_LIGHTS, value = lights.WHEEL.BUTTON },
    { group = arguments.WHEEL.LAMPS, value = 1 },
    { group = arguments.CENTER_CONSOLE.BUTTON_LIGHTS, value = lights.CENTER_CONSOLE.BUTTON },
    { group = arguments.CENTER_CONSOLE.KEY_LIGHTS, value = lights.CENTER_CONSOLE.KEY },
    { group = arguments.ROOF_CONSOLE.BUTTON_LIGHTS, value = lights.ROOF_CONSOLE.BUTTON },
    { group = arguments.ROOF_CONSOLE.LABEL_LIGHTS, value = lights.ROOF_CONSOLE.LABEL },
    { group = arguments.ROOF_CONSOLE.BARS, value = 1 },
    { group = arguments.ROOF_CONSOLE.BAR_LAMPS, value = 1 },
    { group = arguments.DRIVE.BUTTON_LIGHTS, value = lights.BUTTON },
    { group = arguments.DRIVE.CRUISE_LIGHTS, value = lights.DRIVE.CRUISE },
    { group = arguments.STARTUP_LIGHTS, value = lights.STARTUP },
    { group = arguments.VOICE.BUTTON_LIGHTS, value = lights.VOICE.BUTTON },
    { group = arguments.SPEEDOMETER, value = 1 }, -- label, lamp row, lamps
    { group = arguments.TACHOMETER, value = 1 },  -- label, arc
    { group = { arguments.NAVIGATION.ROW, arguments.NAVIGATION.LAMPS_NUMBER, arguments.NAVIGATION.LAMPS_MESSAGE,
        arguments.NAVIGATION.LAMPS_GUIDANCE }, value = 1 },
    { group = arguments.NAVIGATION.LABEL_GUIDANCE, value = lights.NAVIGATION.GUIDANCE },
    { group = arguments.NAVIGATION.LABEL_SYST_RDY, value = lights.NAVIGATION.SYST_RDY },
    { group = arguments.SENSORS.BARS, value = 1 },
    { group = arguments.SENSORS.BAR_LAMPS, value = 1 },
}

local device = GetSelf() --[[@as avSimpleElectricSystem]]
local power = get_param_handle("KITT_POWER")
local bus = get_param_handle("KITT_POWER_BUS")
local light_test = get_param_handle("KITT_LIGHT_TEST")
local engine_rpm = get_param_handle("KITT_ENGINE_RPM") -- EFM
local jet_n1 = get_param_handle("KITT_JET_N1")        -- EFM
local jet_only = get_param_handle("KITT_JET_ONLY")    -- EFM
local JET_TURNING = 0.05 -- N1 above this: the jet turns (green lamp)
local charge = get_param_handle("KITT_BATTERY_CHARGE")
charge:set(CHARGE_START)
power:set(0)
light_test:set(0)

local battery = false
local power_since = nil -- model time when the power came on, nil = no power
local powered = {}      -- [device id] = true: the device got POWER 1
local saved = nil       -- [argument] = value before the light test, nil = no test
local start_engine = false -- P ENG: start the engine as soon as the power is on
local hot_lamps = false    -- hot start: show the startup lamps in their end state as soon as the power is on
local power_tone = nil

-- Lamps above P ENG: 0 = off, 1 = red, 2 = red and yellow, 3 = all three
local function p_eng_lamps(count)
    tools.set_lamps(P_ENG_LAMPS, { count >= 3, count >= 2, count >= 1 }) -- green, yellow, red: red comes first
end

-- The engine runs: the drive engine turns, or jet only in the air
local function running_now() return tools.read(engine_rpm, 0, math.huge) > 0 or tools.is_on(jet_only) end

-- Calls fn(argument) for an argument number or every number in a group
local function each(group, fn)
    if type(group) == "table" then
        for _, member in pairs(group) do each(member, fn) end
    else
        fn(group)
    end
end

-- Light test on: remember the values, set the test values. Off: put the values back.
local function test(on)
    if on then
        saved = {}
        local panel = GetDevice(0)
        for _, entry in ipairs(TEST) do
            each(entry.group, function(argument)
                saved[argument] = panel and panel:get_argument_value(argument) or 0
                tools.set(argument, entry.value)
            end)
        end
    else
        for argument, value in pairs(saved or {}) do tools.set(argument, value) end
        saved = nil
    end
end

-- Own lights, on with power
local function show(on)
    tools.set(arguments.ELECTRICS.POWER_LIGHT, on and lights.BUTTON or 0)
    tools.set(arguments.ELECTRICS.DASH_BRIGHTNESS, on and lights.ELECTRICS.DASH_BRIGHTNESS or 0)
end

-- Start type (LockOn_Options.init_conditions.birth_place, also in KITT_BIRTH_PLACE for checking): at a hot start on the
-- ground or in the air (HOT_STARTS) the power is on and the startup lamps show their end state, without tones (the EFM
-- runs the engine from the start, like the A-4E-C); a cold start has everything off
local HOT_STARTS = { GROUND_HOT = true, AIR_HOT = true }
local init = LockOn_Options.init_conditions
local birth_place = init and init.birth_place or ""
get_param_handle("KITT_BIRTH_PLACE"):set(tostring(birth_place) .. " ") -- text, not a number

function post_initialize()
    device:DC_Battery_on(false)
    local host = create_sound_host("KITT_STARTUP_TONES", "3D", TONES_AT[1], TONES_AT[2], TONES_AT[3])
    for _, step in ipairs(STARTUP) do step.sound = host:create_sound("KITT/DTMF/" .. step.tone) end
    power_tone = host:create_sound("KITT/DTMF/" .. POWER_TONE)
    if HOT_STARTS[birth_place] then
        battery = true
        device:DC_Battery_on(true)
        hot_lamps = true -- the startup lamps once the power is on (update)
    end
end

-- Startup sequence: the steps that are due since P ENG (step = the next one, started = model time of P ENG)
local step, started = 1, nil
local function startup(since)
    while STARTUP[step] and since >= STARTUP[step].time do
        local current = STARTUP[step]
        if STARTUP_TONES and current.sound then current.sound:play_once() end
        for _, lamp in ipairs(current.lamps) do tools.set(lamp, current.value) end
        if current.p_eng then p_eng_lamps(current.p_eng) end
        step = step + 1
    end
end

-- Startup sequence back to the start, its lamps off; dim: the voice box buttons glow dim (with power)
local function reset_startup(dim)
    step, started = 1, nil
    for _, done in ipairs(STARTUP) do
        for _, lamp in ipairs(done.lamps) do tools.set(lamp, 0) end
    end
    if dim then tools.set(VOICE_BUTTONS, lights.VOICE.BUTTON_DIM) end
    p_eng_lamps(dim and 1 or 0)
end
local engine_running = false -- KITT_ENGINE_RPM above 0 at the last update
local stopping = false       -- P ENG has stopped the engine and it still spins down

function SetCommand(command, value)
    if value <= 0 then return end
    if command == device_commands.ELECTRICS.POWER then
        if power_tone then power_tone:play_once() end
        battery = not battery
        device:DC_Battery_on(battery)
    elseif command == device_commands.ELECTRICS.LIGHT_TEST_TOGGLE and power_since then
        tools.toggle(light_test)
    elseif command == device_commands.WHEEL.BUTTONS.P_ENG then
        -- The P ENG clickable sends its command here (clickabledata.lua). Engine turning: it stops it (or starts it
        -- again while it stops). Else power, engine, startup sequence.
        if running_now() then
            -- start/stop, not the key's toggle: a track replays this command and the replayed P ENG sends it again
            dispatch_action(nil, device_commands.EFM.ENGINE_START_STOP,
                stopping and engine_actions.START or engine_actions.STOP)
            if stopping then
                -- Pressed again while it spins down: the EFM starts it again, so the startup sequence plays again
                stopping = false
                started = get_model_time() + TONES_DELAY
            else
                stopping = true
                reset_startup(true) -- the startup lamps go off at once, not only when the RPM reaches 0
            end
            return
        end
        if not battery then
            battery = true
            device:DC_Battery_on(true)
        end
        start_engine = true -- sent with power: the EFM starts only then
        started = started or get_model_time() + TONES_DELAY
    end
end

local UPDATE_TIME = 0.02 -- s
make_default_activity(UPDATE_TIME)

function update()
    local volts = device:get_DC_Bus_1_voltage()
    local on = volts > MIN_VOLTS
    bus:set(volts)
    power:set(on and 1 or 0)

    -- Battery: charges while the engine runs, drains with power without it
    local per_minute = running_now() and CHARGE_RATE or on and -CHARGE_DRAIN or 0
    charge:set(tools.clamp(tools.read(charge, 0, 1) + per_minute * UPDATE_TIME / 60, 0, 1))

    -- Power comes on: own lights now, each device after its delay
    if on and not power_since then
        power_since = get_model_time()
        show(true)
        tools.set(VOICE_BUTTONS, lights.VOICE.BUTTON_DIM)
        p_eng_lamps(1)
    end
    local all_powered = on
    if on then
        if start_engine then
            start_engine = false
            dispatch_action(nil, device_commands.EFM.ENGINE_START_STOP, engine_actions.START)
        end
        if hot_lamps then -- hot start: the whole sequence at once, without tones
            hot_lamps = false
            for _, done in ipairs(STARTUP) do
                for _, lamp in ipairs(done.lamps) do tools.set(lamp, done.value) end
                if done.p_eng then p_eng_lamps(done.p_eng) end
            end
            step, started = #STARTUP + 1, get_model_time()
        end
        if started then startup(get_model_time() - started) end
        -- After the startup sequence the lamps show what runs (not during the light test)
        if started and not STARTUP[step] and not saved then
            tools.set_lamps(P_ENG_LAMPS, { tools.read(jet_n1, 0, 1) > JET_TURNING,
                tools.read(engine_rpm, 0, math.huge) > 0, true })
        end
        for id, delay in pairs(POWER_UP) do
            if not powered[id] and get_model_time() - power_since >= delay then
                powered[id] = true
                local target = GetDevice(id)
                if target then target:SetCommand(device_commands.POWER, 1) end
            end
            all_powered = all_powered and powered[id] == true
        end
    end

    -- Light test changed (key or Export): only when all devices have power, so none writes its lights over the test.
    -- Before the power goes off, so the devices write 0 last.
    local testing = all_powered and tools.is_on(light_test)
    if testing ~= (saved ~= nil) then test(testing) end

    -- Power goes off: all devices at once, and the light test ends
    if not on and power_since then
        power_since, powered = nil, {}
        light_test:set(0)
        for id in pairs(POWER_UP) do
            local target = GetDevice(id)
            if target then target:SetCommand(device_commands.POWER, 0) end
        end
        show(false)
        reset_startup(false)
    end

    -- Engine stopped (its RPM reaches 0, not jet only): the startup lamps go off, the voice box buttons back to dim
    local running = running_now()
    if engine_running and not running and on then reset_startup(true) end
    if not running then stopping = false end
    engine_running = running
end
