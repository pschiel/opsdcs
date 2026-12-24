-- KITT's sounder (sounderName in KITT.lua): engine, door and window sounds. Each plays twice: in the world (outside;
-- inside, DCS muffles it as long as doors and windows are closed) and in the cockpit at its place (only while a
-- cockpit exists). The EFM passes on the values (EFM/src/aircraft.cpp):
--   Engine 1, the engine: coreRPM_1 = RPM / 10000, fanRPM_1 = 1 while the ignition is on (starting or running),
--   thrust_1 = gas pedal 0..1 (load). Ignition on plays engine-start, then the loops; ignition off plays engine-stop,
--   above idle only after the off-load loops have followed the engine down to idle. Running at the first update (a hot
--   start): the loops and the jet roar at once, without engine-start. The jet roar of the turbine
--   (jet.ogg) plays on top while the ignition is on: it fades in after JET_DELAY, and out when the ignition goes off.
--   The loops (Sounds/Sources/make_engine_loops.py) were recorded at fixed RPMs with the throttle closed (q, off-load)
--   and open (r, on-load): the two nearest the RPM crossfade and are pitched to it, and the gas crossfades q and r.
--   Named values (EFM/src/sound/sounder.h; only the player's KITT sends them, an AI-flown one only engine 1):
--   kitt_door_left, kitt_door_right (Cockpit/Scripts/Systems/Doors.lua): 1 = open, 0 = closed. A change plays
--   door-open or door-close once.
--   kitt_window_left, kitt_window_right: 1 while the window motor runs: window-start once, then window-loop, and
--   window-stop once when the motor stops.
--   kitt_scanner (Cockpit/Scripts/Systems/Scanner.lua): 0 = off, else 1 + seconds between two passes of scanner.ogg;
--   each pass plays to its end. Only in the world, at the scanner.
--   kitt_wings (Cockpit/Scripts/Systems/Wings.lua): 1 while they open (spm-start), 0.5 while they close (spm-end); the
--   animation follows the sound.
--   kitt_silent_mode (Cockpit/Scripts/Systems/Wheel.lua): 0 = normal, 1 = no engine sound (start, loops, stop),
--   2 = no jet roar, 3 = neither.
--   kitt_turbo: 1 while a turbo boost runs (EFM/src/fm/turbo.h): turbo-boost plays once, TURBO_DELAY after it starts.
--   kitt_ski: 1 while the ski mode runs (EFM/src/fm/ski.h): ski-mode plays once at its start.
--   kitt_jet_n1 (EFM/src/fm/jet.h): the jet roar fades in from 0 to idle N1 and grows in pitch and gain above it and,
--   a little, with the speed;
--   kitt_afterburner (0..1): the stock afterburner on top; kitt_airbrake (0..1): the stock airbrake rumble, louder
--   with the speed. Without kitt_jet_n1 (AI) the jet roar fades with the ignition at one pitch.
--   kitt_jet_only: 1 while only the jet runs; the drive engine is off then (engine 1 plays its stop and, once KITT is
--   down again, its start).
dofile("Tools.lua") -- stock script: updateHost

-- Seconds after window-start when the loop starts: the length of window-start.ogg (0.096) minus some margin, so the loop
-- starts before the start ends and fades in over it (attack in window-loop.sdef), without a gap
local SPIN_UP = 0.075
-- Seconds after engine-start when the loops start: its length (6.0) minus some margin; the start ends where idle.ogg
-- begins, and the loops fade in (attack in their .sdef)
local ENGINE_START = 5.98
-- From this second of the start, gas (thrust_1 above GAS) ends engine-start at once (it fades out: release in its
-- .sdef) and the loops take over; the EFM takes gas from then on too (CATCH_TIME)
local ENGINE_CATCH, GAS = 1.0, 0.02
-- Ignition off above this RPM: the off-load loops follow the engine down (the EFM spins it down) and engine-stop, which
-- starts at idle, plays only below it
local STOP_RPM = 1100
local SILENT = 0.01 -- a loop below this gain stops
-- false: the engine plays only in the world (inside, DCS muffles it by the openness of doors and windows)
local ENGINE_IN_COCKPIT = true
local ENGINE_COCKPIT_GAIN = 0.5 -- the engine's cockpit sources, times their world gain
-- Jet roar of an AI-flown KITT: JET_DELAY seconds after the ignition goes on, it fades in over JET_FADE_IN seconds;
-- when the ignition goes off, it fades out over JET_FADE_OUT seconds
local JET_DELAY, JET_FADE_IN, JET_FADE_OUT = 1.0, 3.0, 2.0
-- Jet roar with kitt_jet_n1: N1 at idle (IDLE_N1 in EFM/src/fm/jet.cpp); pitch and gain at idle and at full N1
local JET_IDLE_N1 = 0.3
local JET_PITCH = { 1.0, 1.6 }
local JET_GAIN = { 1.0, 1.6 }
-- ... plus, with the speed up to Mach 1 (SPEED_OF_SOUND m/s), at most this much more pitch and gain
local JET_SPEED_PITCH, JET_SPEED_GAIN, SPEED_OF_SOUND = 0.15, 0.2, 340
local AFTERBURNER_GAIN = 1.0
local AIRBRAKE_GAIN, AIRBRAKE_SPEED = 1.0, 150 -- full rumble from this speed (m/s) on
-- Seconds of scanner.ogg: a pass ends after it (the source does not report the end of a one-shot)
local SCANNER_LENGTH = 1.279
-- Seconds after the turbo boost starts when turbo-boost plays
local TURBO_DELAY = 0

local world = ED_AudioAPI.createHost(ED_AudioAPI.ContextWorld, "KITT")
local last_time -- params.timestamp of the last update

-- A part: sounds at one place. keys: name = .sdef key (fields.cockpit_keys: other keys for the cockpit sources). at:
-- its place in the cockpit (metres from the driver's eyes, the cockpit origin: forward, up, right), nil = no cockpit
-- sources. Its world sources exist from the start, its cockpit
-- sources with the cockpit.
local parts = {}
local function part(name, keys, at, fields)
    local new = fields or {}
    new.name, new.keys, new.at, new.world = name, keys, at, {}
    for sound, key in pairs(keys) do new.world[sound] = ED_AudioAPI.createSource(world, key) end
    parts[#parts + 1] = new
    return new
end

-- Runs action on the world source and, with a cockpit, on the cockpit source of one sound
local function each(target, sound, action, ...)
    action(target.world[sound], ...)
    if target.cockpit then action(target.cockpit[sound], ...) end
end

local function play_once(source) ED_AudioAPI.playSourceOnce(source) end
local function stop(source) ED_AudioAPI.stopSource(source) end
local function keep_looping(source)
    if not ED_AudioAPI.isSourcePlaying(source) then ED_AudioAPI.playSourceLooped(source) end
end
-- A loop at a gain and pitch; silent loops stop
local function mix(source, gain, pitch)
    if gain < SILENT then
        if ED_AudioAPI.isSourcePlaying(source) then ED_AudioAPI.stopSource(source) end
        return
    end
    ED_AudioAPI.setSourceGain(source, gain)
    ED_AudioAPI.setSourcePitch(source, pitch)
    keep_looping(source)
end

-- Doors and windows
local DOOR = { open = "KITT/door-open", close = "KITT/door-close" }
local WINDOW = { start = "KITT/window-start", loop = "KITT/window-loop", stop = "KITT/window-stop" }
local doors = {
    part("DOOR_LEFT", DOOR, { 0.1, -0.35, -0.55 }, { value = "kitt_door_left", state = 0 }),
    part("DOOR_RIGHT", DOOR, { 0.1, -0.35, 1.3 }, { value = "kitt_door_right", state = 0 }),
}
local windows = {
    part("WINDOW_LEFT", WINDOW, { 0.1, -0.1, -0.55 }, { value = "kitt_window_left" }),
    part("WINDOW_RIGHT", WINDOW, { 0.1, -0.1, 1.3 }, { value = "kitt_window_right" }),
}

-- Scanner: only in the world, at the scanner (position in scanner.sdef); playing = a pass is playing, ended = time
-- when the last pass ended
local scanner = part("SCANNER", { sweep = "KITT/scanner" }, nil, { playing = false, started = 0, ended = nil })

-- Wings (SPM): open and close, each once; in the cockpit quieter (the sills beside the seats). state = the last value
local WINGS_COCKPIT_GAIN = 0.5
local wings = part("WINGS", { open = "KITT/spm-start", close = "KITT/spm-end" }, { -0.2, -0.5, 0.385 }, { state = 0 })

-- Engine: the loops by RPM; the idle has no load, so it is one loop for both
local LOOPS = { 1050, 1300, 1700, 2200, 2900, 3800, 5000, 6500, 8500 }
local engine_keys = { start = "KITT/Engine/engine-start", stop = "KITT/Engine/engine-stop" }
for _, rpm in ipairs(LOOPS) do
    engine_keys["q" .. rpm] = rpm == LOOPS[1] and "KITT/Engine/idle" or "KITT/Engine/q-" .. rpm
    engine_keys["r" .. rpm] = rpm == LOOPS[1] and "KITT/Engine/idle" or "KITT/Engine/r-" .. rpm
end
local engine = part("ENGINE", engine_keys, ENGINE_IN_COCKPIT and { 1.8, -0.4, 0.385 } or nil, { on = false })
-- Jet roar of the turbine, on top of the engine: one loop, no pitch; level = its fade, 0..1
local jet = part("JET", { roar = "KITT/Engine/jet" }, ENGINE_IN_COCKPIT and { 1.8, -0.4, 0.385 } or nil, { level = 0 })
-- Afterburner and airbrake: stock sounds, at the rear and in the middle
local afterburner = part("AFTERBURNER", { roar = "Aircrafts/Engines/PlaneAfterburner" }, { -2.0, -0.4, 0.385 },
    { cockpit_keys = { roar = "Aircrafts/Engines/CockpitAfterburner" } })
local airbrake = part("AIRBRAKE", { rumble = "Aircrafts/AirBrake" }, { -0.5, -0.4, 0.385 })
-- Turbo boost: at the rear (the jet), outside and inside each with its own .sdef (and gain); active = a boost runs,
-- play_at = time to play, nil = nothing pending
local turbo = part("TURBO", { boost = "KITT/turbo-boost" }, { -2.0, -0.4, 0.385 },
    { active = false, cockpit_keys = { boost = "KITT/turbo-boost-cockpit" } })
-- Ski mode: in the middle of the car, the same way; active = it runs
local ski = part("SKI", { start = "KITT/ski-mode" }, { -0.5, -0.4, 0.385 },
    { active = false, cockpit_keys = { start = "KITT/ski-mode-cockpit" } })

-- SILENT MODE (kitt_silent_mode): which sounds are off
local muted = { engine = false, jet = false, mode = nil }


-- One engine loop at a gain and pitch, its cockpit source quieter
local function engine_loop(sound, gain, pitch)
    if muted.engine then gain = 0 end
    mix(engine.world[sound], gain, pitch)
    if engine.cockpit then mix(engine.cockpit[sound], gain * ENGINE_COCKPIT_GAIN, pitch) end
end

-- SILENT MODE changed: the engine's start and stop at their gain or silent (the loops follow in engine_loop)
local function update_silent(params)
    local mode = math.floor((params.kitt_silent_mode or 0) + 0.5) % 4
    if mode == muted.mode then return end
    muted.mode, muted.engine, muted.jet = mode, mode == 1 or mode == 3, mode == 2 or mode == 3
    local gain = muted.engine and 0 or 1
    for _, sound in ipairs({ "start", "stop" }) do
        ED_AudioAPI.setSourceGain(engine.world[sound], gain)
        if engine.cockpit then ED_AudioAPI.setSourceGain(engine.cockpit[sound], gain * ENGINE_COCKPIT_GAIN) end
    end
end

-- Gains of the loops at an RPM: the two nearest loops, equal power, each pitched to the RPM
local function engine_mix(rpm, load)
    local low = 1
    while LOOPS[low + 1] and rpm >= LOOPS[low + 1] do low = low + 1 end
    local high = LOOPS[low + 1] and low + 1 or low
    local share = 0
    if high ~= low then
        share = math.max(0, math.log(rpm / LOOPS[low]) / math.log(LOOPS[high] / LOOPS[low]))
    end
    local q, r = math.sqrt(1 - load), math.sqrt(load)
    for index, loop_rpm in ipairs(LOOPS) do
        local gain = 0
        if index == low then gain = math.cos(share * math.pi / 2) end
        if index == high and high ~= low then gain = math.sin(share * math.pi / 2) end
        local pitch = math.max(rpm, 1) / loop_rpm
        if index == 1 then
            engine_loop("q" .. loop_rpm, gain, pitch)
            engine_loop("r" .. loop_rpm, 0, pitch) -- the same idle loop: only one plays
        else
            engine_loop("q" .. loop_rpm, gain * q, pitch)
            engine_loop("r" .. loop_rpm, gain * r, pitch)
        end
    end
end

local function engine_silent()
    for _, rpm in ipairs(LOOPS) do
        each(engine, "q" .. rpm, stop)
        each(engine, "r" .. rpm, stop)
    end
end

local function update_engine(params, time)
    local on = (params.fanRPM_1 or 0) > 0.5
    local load = math.max(0, math.min(1, params.thrust_1 or 0))
    local rpm = (params.coreRPM_1 or 0) * 10000
    if on and not engine.on and not engine.updated then
        -- Running at the first update: a hot start (the EFM starts the engine at idle), the loops and the jet at once
        engine.on, engine.looping, engine.since = true, true, time - math.max(ENGINE_START, JET_DELAY + JET_FADE_IN)
        jet.level = 1
    elseif on and not engine.on then
        engine.on, engine.looping, engine.since = true, false, time
        if engine.spinning_down then
            engine.spinning_down = false
            engine_silent()
        end
        each(engine, "start", play_once)
    elseif not on and engine.on then
        engine.on = false
        each(engine, "start", stop)
        engine.spinning_down = engine.looping -- the loops follow the engine down to idle
        if not engine.spinning_down then each(engine, "stop", play_once) end
    end
    if engine.spinning_down then
        if rpm > STOP_RPM then
            engine_mix(rpm, 0)
        else
            engine.spinning_down = false
            engine_silent()
            each(engine, "stop", play_once)
        end
    end
    engine.updated = true
    if not engine.on then return end
    -- The loops take over at the end of the start, or earlier with gas
    local started = time - engine.since
    if not engine.looping and (started >= ENGINE_START or started >= ENGINE_CATCH and load > GAS) then
        engine.looping = true
        if started < ENGINE_START then each(engine, "start", stop) end
    end
    if engine.looping then engine_mix(rpm, load) end
end

-- Scanner sound: while kitt_scanner is above 0 (1 + delay), one pass after the other, each to its end, then the delay.
-- When it goes to 0, the pass that plays still ends.
local function update_scanner(params, time)
    local source = scanner.world.sweep
    -- Ended: by its length (isSourcePlaying stays true after a one-shot has ended)
    if scanner.playing and time - scanner.started >= SCANNER_LENGTH then
        scanner.playing, scanner.ended = false, time
    end
    local value = params.kitt_scanner or 0
    if value < 0.5 then
        scanner.ended = nil -- the next start plays at once
        return
    end
    if not scanner.playing and (not scanner.ended or time - scanner.ended >= value - 1) then
        ED_AudioAPI.playSourceOnce(source)
        scanner.playing, scanner.started = true, time
    end
end

-- Wings: kitt_wings goes to 1 (open) or 0.5 (close) when they start to move; each start plays its sound once
local function update_wings(params)
    local value = params.kitt_wings or 0
    local state = value > 0.75 and 1 or value > 0.25 and 0.5 or 0
    if state ~= wings.state then
        wings.state = state
        if state == 1 then each(wings, "open", play_once) elseif state == 0.5 then each(wings, "close", play_once) end
    end
end

-- Turbo boost: a new boost plays turbo-boost once, TURBO_DELAY later
local function update_turbo(params, time)
    local active = (params.kitt_turbo or 0) > 0.5
    if active and not turbo.active then turbo.play_at = time + TURBO_DELAY end
    turbo.active = active
    if turbo.play_at and time >= turbo.play_at then
        turbo.play_at = nil
        each(turbo, "boost", play_once)
    end
end

-- Ski mode: its start plays ski-mode once
local function update_ski(params)
    local active = (params.kitt_ski or 0) > 0.5
    if active and not ski.active then each(ski, "start", play_once) end
    ski.active = active
end

local function clamp01(value) return math.max(0, math.min(1, value)) end

-- A loop of a part in the world and, quieter, in the cockpit
local function mix_part(target, sound, gain, pitch)
    mix(target.world[sound], gain, pitch)
    if target.cockpit then mix(target.cockpit[sound], gain * ENGINE_COCKPIT_GAIN, pitch) end
end

-- The jet roar: from N1 (kitt_jet_n1), else it fades with the ignition. The afterburner and the airbrake on top.
local function update_jet(params, time, dt)
    local gain, pitch
    local n1 = params.kitt_jet_n1
    if n1 then
        local above = clamp01((n1 - JET_IDLE_N1) / (1 - JET_IDLE_N1))
        local fast = clamp01((params.velocity or 0) / SPEED_OF_SOUND)
        gain = clamp01(n1 / JET_IDLE_N1) * (JET_GAIN[1] + (JET_GAIN[2] - JET_GAIN[1]) * above + JET_SPEED_GAIN * fast)
        pitch = JET_PITCH[1] + (JET_PITCH[2] - JET_PITCH[1]) * above + JET_SPEED_PITCH * fast
    else
        local target = (engine.on and time - engine.since >= JET_DELAY) and 1 or 0
        jet.level = target > jet.level and math.min(target, jet.level + dt / JET_FADE_IN)
            or math.max(target, jet.level - dt / JET_FADE_OUT)
        gain, pitch = jet.level, 1
    end
    if muted.jet then gain = 0 end
    mix_part(jet, "roar", gain, pitch)
    mix_part(afterburner, "roar", muted.jet and 0 or clamp01(params.kitt_afterburner or 0) * AFTERBURNER_GAIN, 1)
    local rumble = clamp01(params.kitt_airbrake or 0) * clamp01((params.velocity or 0) / AIRBRAKE_SPEED)
    mix_part(airbrake, "rumble", rumble * AIRBRAKE_GAIN, 1)
end

function onInit(params) end -- DCS calls it (without it and the cockpit events: "Sounder_process" errors at the start)

function onEvent_cockpitCreate()
    for _, each_part in ipairs(parts) do
        if each_part.at then
            each_part.host = ED_AudioAPI.createHost(ED_AudioAPI.ContextCockpit, "KITT_" .. each_part.name)
            ED_AudioAPI.setHostPosition(each_part.host, each_part.at[1], each_part.at[2], each_part.at[3])
            each_part.cockpit = {}
            for sound, key in pairs(each_part.cockpit_keys or each_part.keys) do
                each_part.cockpit[sound] = ED_AudioAPI.createSource(each_part.host, key)
            end
        end
    end
    -- The engine's start and stop in the cockpit as quiet as its loops (engine_loop)
    if engine.cockpit then
        ED_AudioAPI.setSourceGain(engine.cockpit.start, ENGINE_COCKPIT_GAIN)
        ED_AudioAPI.setSourceGain(engine.cockpit.stop, ENGINE_COCKPIT_GAIN)
    end
    ED_AudioAPI.setSourceGain(wings.cockpit.open, WINGS_COCKPIT_GAIN)
    ED_AudioAPI.setSourceGain(wings.cockpit.close, WINGS_COCKPIT_GAIN)
    muted.mode = nil -- the next update applies SILENT MODE to the new cockpit sources too
end

function onEvent_cockpitDestroy()
    for _, each_part in ipairs(parts) do
        if each_part.host then ED_AudioAPI.destroyHost(each_part.host) end
        each_part.host, each_part.cockpit = nil, nil
    end
end


function onUpdate(params)
    updateHost(world, params)
    local time = params.timestamp -- model time, s
    local dt = time - (last_time or time)
    last_time = time

    update_silent(params)
    update_engine(params, time)
    update_jet(params, time, dt)
    update_scanner(params, time)
    update_wings(params)
    update_turbo(params, time)
    update_ski(params)

    for _, door in ipairs(doors) do
        local state = (params[door.value] or 0) > 0.5 and 1 or 0
        if state ~= door.state then
            door.state = state
            each(door, state == 1 and "open" or "close", play_once)
        end
    end

    for _, window in ipairs(windows) do
        local running = (params[window.value] or 0) > 0.5
        if running and not window.since then
            window.since = time
            each(window, "start", play_once)
        elseif running and time - window.since >= SPIN_UP then
            each(window, "loop", keep_looping)
        elseif not running and window.since then
            window.since = nil
            each(window, "start", stop)
            each(window, "loop", stop)
            each(window, "stop", play_once)
        end
    end
end
