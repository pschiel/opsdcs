-- Class: avLuaDevice
-- Wings: moves the exterior arguments of both wings (Shapes/Sources/build_kitt_wings.py).
-- KITT_WINGS: 0 = close, 1 = open. The key works only with power (KITT_POWER). They only start while both doors are
-- closed and the wings are straight. A started movement always plays to its end, also if the power goes off: the key
-- does nothing while the wings move.
-- The movement follows its sound in stages (OPEN, CLOSE): each stage moves the argument at an even speed and stops
-- abruptly. In the model, the wings slide out of the sills up to SLIDE_END and unfold from there. At the end of a stage
-- with shake, both wings vibrate up and down for a moment (VIBRATION, on the bend arguments). The hatch lifts with
-- them (HATCH). The underglow (KITT_UNDERGLOW, Lights.lua) goes on when they start to open and off when they are closed.
-- The navigation lights on the outer panels are on from the start of unfolding until the end of folding in, with
-- power (not while the wings slide). The lamps above 5F on
-- the steering wheel show the state: red with power (ready), red and yellow while moving, all three when fully open.
-- The button 5F itself is lit while the start tone plays (button or key), with power.
-- KITT_WINGS_SOUND: 1 while they open, 0.5 while they close, else 0; the EFM passes it to the sounder (spm-start.ogg,
-- spm-end.ogg in Sounds/Sounders/Aircraft/Planes/KITT.lua).
-- Flaps: the ailerons follow the steering wheel and the pitch (elevons) while the wings are fully open, the inner
-- flaps KITT_WING_FLAPS (-1..1); before the wings close, all go back to 0 (SURFACE_SPEED).
-- KITT_WING_BEND_LEFT, KITT_WING_BEND_RIGHT: -1 = down, 1 = up. A closed or moving wing must not bend, because it would
-- go through the car: the wings only bend when they are fully open, and are straight again before they close.
-- KITT_AIR_MODE: 1 while the wings are fully open (flying mode, the EFM).
-- Air start (LockOn_Options.init_conditions.birth_place "AIR_HOT"): the wings are open from the first frame, with the
-- hatch up and the underglow on (in post_initialize: Lights.lua clears KITT_UNDERGLOW when it loads).
-- Set them from the Export environment: get_param_handle("KITT_WINGS"):set(1)
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local SLIDE_END = 0.55 -- argument value between sliding out and unfolding, as in build_kitt_wings.py
-- Stages: seconds, and the argument at the end of the stage. OPEN follows spm-start.ogg (5.237 s): slide until 2.35 s,
-- unfold until the end. CLOSE follows spm-end.ogg (4.586 s): fold in, then slide in.
-- shake: the wings vibrate when the stage ends (VIBRATION), times this factor (1 = full amplitude); none = no vibration
local OPEN = { { time = 2.35, to = SLIDE_END, shake = 1 }, { time = 2.887, to = 1, shake = 0.6 } }
local CLOSE = { { time = 2.887, to = SLIDE_END, shake = 0.7 }, { time = 1.6, to = 0 } }
-- Hatch: it lifts for the side panels (build_kitt_animations.py, HATCH_SIDE_*). Points of { seconds after the start of
-- the movement, argument }, linear in between, held before the first and after the last.
local HATCH = {
    OPEN = { { 0.45, 0 }, { 1.30, 0.16 } },
    CLOSE = { { 2.90, 0.16 }, { 4.00, 0 } },
}
local SOUND = { OPEN = 1, CLOSE = 0.5 } -- KITT_WINGS_SOUND while they move
-- Tone when a movement starts (the button 5F or the key), in the cockpit at the steering wheel
local START_TONE, TONE_AT = "dtmf_3_long", { 0.3, -0.25, 0.0 } -- metres from the driver's eyes: forward, up, right
-- The button 5F is lit while the tone plays (its length, Sounds/Sources/make_dtmf.py), else dim with power
local TONE_TIME = 0.70
local BUTTON_LIGHT = arguments.WHEEL.BUTTON_LIGHTS["5F"]
local BEND_SPEED = 2 -- argument value per second
-- Flaps of the wings (build_kitt_wings.py: 1 = trailing edge down 20 degrees, -1 = up), only while fully open; back to 0
-- before the wings close. Ailerons (outer flaps) follow the steering wheel: steering left raises the left aileron and
-- lowers the right one; pulling the pitch raises both (aileron()). Flaps (inner): KITT_WING_FLAPS, -1..1, nothing sets
-- it yet.
local SURFACE_SPEED = 3 -- argument value per second
-- Vibration after the abrupt end of a stage with shake: both wings bend up and down, fading out, on top of their bend.
-- amplitude: bend argument (-1..1) at the start; frequency: swings per second; decay: seconds until it is down to 37%
local VIBRATION = { amplitude = 0.15, frequency = 4, decay = 0.3 }

local open = get_param_handle("KITT_WINGS")
open:set(0)
local sound = get_param_handle("KITT_WINGS_SOUND") -- EFM, sounder
sound:set(0)
local underglow = get_param_handle("KITT_UNDERGLOW") -- Lights.lua: on when the wings start to open, off when closed
-- Nozzles in the rear panel: glow with the same timing as the underglow, only with power. KITT_LEVEL_NOZZLES: their
-- brightness, 0..1 (Lights.lua creates it from light_defs.lua).
local nozzles_level = get_param_handle("KITT_LEVEL_NOZZLES")
-- Navigation lights on the outer panels: from the start of unfolding until the end of folding in, with power. KITT_LEVEL_NAV_LIGHTS: glow of
-- the lamps, KITT_LEVEL_NAV_BEAMS: their Point lights, 0..1 (Lights.lua).
local nav_level = get_param_handle("KITT_LEVEL_NAV_LIGHTS")
local beams_level = get_param_handle("KITT_LEVEL_NAV_BEAMS")
local power = get_param_handle("KITT_POWER") -- Electrics.lua
-- Flying mode: 1 while the wings are fully open and still, else 0. The EFM flies with it (EFM/src/fm/flight.h): lift,
-- pitch and roll, the steering wheel slides out; Wheel.lua shows it on the P AUX lamps.
local air_mode = get_param_handle("KITT_AIR_MODE")
air_mode:set(0)
-- Lamps above 5F on the steering wheel (its button toggles the wings, Wheel.lua): red with power, red and yellow
-- while the wings move, all three while they are fully open
local lamps_state = nil -- the last state written

-- Each wing: its bend argument and parameter, and the bend it has now
local bends = {
    { argument = arguments.WINGS.BEND_L, parameter = get_param_handle("KITT_WING_BEND_LEFT"), value = 0 },
    { argument = arguments.WINGS.BEND_R, parameter = get_param_handle("KITT_WING_BEND_RIGHT"), value = 0 },
}
for _, bend in ipairs(bends) do bend.parameter:set(0) end

local steering = get_param_handle("KITT_STEERING") -- EFM: -1 = left, 1 = right
local pitch = get_param_handle("KITT_PITCH")       -- EFM: -1 = push, 1 = pull
local flaps = get_param_handle("KITT_WING_FLAPS")
flaps:set(0)
-- Ailerons as elevons: the steering (roll) plus the pitch, pulling raises both trailing edges
local function aileron(side)
    return tools.clamp(side * tools.read(steering, -1, 1) - tools.read(pitch, -1, 1), -1, 1)
end
-- Each flap: its argument, where its value comes from (open wings), and its value now
local surfaces = {
    { argument = arguments.WINGS.AILERON_L, wanted = function() return aileron(1) end, value = 0 },
    { argument = arguments.WINGS.AILERON_R, wanted = function() return aileron(-1) end, value = 0 },
    { argument = arguments.WINGS.FLAP_L, wanted = function() return tools.read(flaps, -1, 1) end, value = 0 },
    { argument = arguments.WINGS.FLAP_R, wanted = function() return tools.read(flaps, -1, 1) end, value = 0 },
}

local is_open = false -- where the wings are while they do not move
local moving = nil    -- { stages, from = argument at the start, since = model time, to_open, stage }, nil = still
local argument = 0
local hatch = 0
-- Air start (birth place AIR_HOT): the wings are open from the start, without movement and sound
local init = LockOn_Options.init_conditions
local air_start = init and init.birth_place == "AIR_HOT"
if air_start then
    open:set(1)
    is_open, argument = true, 1
    hatch = HATCH.OPEN[#HATCH.OPEN][2]
end
local vibration_since = nil -- model time when the last vibration started, nil = none
local vibration_size = 1    -- its factor (shake of the stage)
local last_time = get_model_time()
local lit_until = nil -- model time when the button 5F goes back to dim, nil = not lit

-- Argument after seconds in the stages, starting at from; whether the stages are done; the stage it is in
local function stage_argument(stages, from, seconds)
    for index, stage in ipairs(stages) do
        if seconds < stage.time then return from + (stage.to - from) * seconds / stage.time, false, index end
        seconds, from = seconds - stage.time, stage.to
    end
    return from, true, #stages + 1
end

-- Hatch argument after seconds on its points
local function hatch_argument(points, seconds)
    if seconds <= points[1][1] then return points[1][2] end
    for index = 2, #points do
        local from, to = points[index - 1], points[index]
        if seconds < to[1] then return from[2] + (to[2] - from[2]) * (seconds - from[1]) / (to[1] - from[1]) end
    end
    return points[#points][2]
end

-- Bend of the vibration now; 0 when it has faded out
local function vibration(now)
    if not vibration_since then return 0 end
    local t = now - vibration_since
    local size = vibration_size * VIBRATION.amplitude * math.exp(-t / VIBRATION.decay)
    if size < 0.002 then
        vibration_since = nil
        return 0
    end
    return size * math.sin(2 * math.pi * VIBRATION.frequency * t)
end

local start_tone = nil
function post_initialize()
    if air_start then underglow:set(1) end
    local host = create_sound_host("KITT_WINGS_TONE", "3D", TONE_AT[1], TONE_AT[2], TONE_AT[3])
    start_tone = host:create_sound("KITT/DTMF/" .. START_TONE)
end

function SetCommand(command, value)
    -- Only with power; a started movement plays to its end, also without power (it follows its sound)
    if command == device_commands.WINGS.TOGGLE and not moving and tools.is_on(power) then tools.toggle(open) end
end

-- The wings move: every frame
make_default_activity(0.02)

function update()
    local now = get_model_time()
    local dt = now - last_time
    last_time = now

    local wanted_open = tools.is_on(open)
    if moving then
        local done, stage
        argument, done, stage = stage_argument(moving.stages, moving.from, now - moving.since)
        hatch = hatch_argument(moving.to_open and HATCH.OPEN or HATCH.CLOSE, now - moving.since)
        -- A stage with shake has ended abruptly: the wings vibrate
        local shake = moving.stages[moving.stage].shake
        if stage ~= moving.stage and shake then vibration_since, vibration_size = now, shake end
        moving.stage = stage
        if done then
            is_open, moving = moving.to_open, nil
            sound:set(0)
            if not is_open then underglow:set(0) end
        end
    end

    local shake = vibration(now)
    local straight = shake == 0
    for _, bend in ipairs(bends) do
        local wanted = (is_open and wanted_open and not moving) and tools.read(bend.parameter, -1, 1) or 0
        bend.value = tools.approach(bend.value, wanted, BEND_SPEED * dt)
        straight = straight and bend.value == 0
        set_aircraft_draw_argument_value(bend.argument, tools.clamp(bend.value + shake, -1, 1))
    end
    for _, surface in ipairs(surfaces) do
        local wanted = (is_open and wanted_open and not moving) and surface.wanted() or 0
        surface.value = tools.approach(surface.value, wanted, SURFACE_SPEED * dt)
        straight = straight and surface.value == 0
        set_aircraft_draw_argument_value(surface.argument, surface.value)
    end

    if not moving and wanted_open ~= is_open and straight and not tools.door_open() then
        moving = { stages = wanted_open and OPEN or CLOSE, from = argument, since = now, to_open = wanted_open,
            stage = 1 }
        sound:set(wanted_open and SOUND.OPEN or SOUND.CLOSE)
        if start_tone then start_tone:play_once() end
        if wanted_open then underglow:set(1) end
        if tools.is_on(power) then
            lit_until = now + TONE_TIME
            tools.set(BUTTON_LIGHT, lights.WHEEL.BUTTON)
        end
    end
    air_mode:set((is_open and not moving) and 1 or 0)
    set_aircraft_draw_argument_value(arguments.WINGS.OPEN, argument)
    set_aircraft_draw_argument_value(arguments.DOORS.HATCH, hatch)
    local powered = tools.is_on(power)
    if lit_until and now >= lit_until then
        lit_until = nil
        tools.set(BUTTON_LIGHT, powered and lights.WHEEL.BUTTON_DIM or 0)
    end
    local glow = (is_open or moving ~= nil) and powered -- from the start of opening until closed
    set_aircraft_draw_argument_value(arguments.LIGHTS.NOZZLES, glow and tools.read(nozzles_level, 0, 1) or 0)
    -- Unfolded part of the way: the second stage of OPEN, the first of CLOSE, and open
    local unfolded = moving and moving.stage == (moving.to_open and 2 or 1) or (is_open and not moving)
    local nav = unfolded and powered
    set_aircraft_draw_argument_value(arguments.LIGHTS.NAV_LIGHTS, nav and tools.read(nav_level, 0, 1) or 0)
    set_aircraft_draw_argument_value(arguments.LIGHTS.NAV_BEAMS, nav and tools.read(beams_level, 0, 1) or 0)

    -- 5F lamps, written only when they change (the light test of Electrics.lua sets them too)
    local state = not powered and 0 or moving and 2 or is_open and 3 or 1
    if state ~= lamps_state then
        lamps_state = state
        tools.set_lamps(arguments.WHEEL.LAMPS["5F"], { state >= 3, state >= 2, state >= 1 }) -- green, yellow, red
    end
end
