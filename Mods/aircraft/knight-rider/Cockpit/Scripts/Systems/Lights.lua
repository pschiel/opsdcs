-- Class: avLuaDevice
-- Exterior lights, the headlight units and the interior lights.
-- POWER (Electrics.lua) is KITT's main power for all exterior lights: with power, the parking lights are on (all red
-- rear lamps dim, side markers, license plate); without power, everything outside is dark and POWER off switches the
-- toggles below off. The interior lights (dome, footwell) work without power.
-- KITT_HEADLIGHTS, KITT_FRONT_LIGHTS (fog lights), KITT_UNDERGLOW (the red lights at the wheels, SPM): 0 or 1, each
-- toggled by its key, off at the start. The headlight units swing out with the headlights on and in when they go off.
-- The headlights go on when the units start to move out; when they move in, they stay on until just before the end.
-- Spot lights shine through the car, so the beams are only on near the end of the way out, where they do not touch
-- the nose.
-- Automatic, with power: the brake lights with the brake pedal (KITT_BRAKE from the EFM), the reverse lights in R
-- (KITT_GEAR).
-- KITT_TURN_SIGNAL: 0 = off, 1 = left, 2 = right, 3 = hazard lights. As on the real car, the two inner red rear lamps
-- of each side are also the brake lights and turn signals: the side that signals blinks, also while braking. The outer
-- one is only a dim parking light. The front side markers are the front turn signals; they blink alternately with
-- the rear.
-- Lamps on the steering wheel: LIC PLATE red and green with power (the plate light); P IND (the hazard lights button)
-- red with power, yellow blinking with the hazard lights.
-- KITT_DOME_SWITCH: 0 = off, 1 = auto (start): the dome and footwell lights are on while a door is open, 2 = on: the
-- dome light is always on. The key steps off, auto, on. KITT_FOOTWELL_LIGHTS: 1 = footwell lights on, also with the
-- doors closed.
-- KITT_LEVEL_<NAME>: brightness from 0 to 1 of each kind of lamp while it is on (names and start values: LIGHTS in
-- light_defs.lua).
-- Set them from the Export environment: get_param_handle("KITT_HEADLIGHTS"):set(1)
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "light_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local UNIT_TIME = 0.75 -- seconds for the headlight units
local BEAM_START = 0.8 -- argument of the headlight units where the beams start, full at 1
local LAMP_TIME = 0.08 -- seconds from off to full brightness
local BLINK_TIME = 0.7 -- seconds, on and off
local BRAKE_PRESSED = 0.05 -- KITT_BRAKE above this lights the brake lights
local REVERSE = -1         -- KITT_GEAR in R
local LEFT, RIGHT, HAZARD = 1, 2, 3             -- KITT_TURN_SIGNAL
local DOME_OFF, DOME_AUTO, DOME_ON = 0, 1, 2    -- KITT_DOME_SWITCH

local commands = device_commands.LIGHTS
local args = arguments.LIGHTS

local headlights = get_param_handle("KITT_HEADLIGHTS")
local fog_lights = get_param_handle("KITT_FRONT_LIGHTS")
local underglow = get_param_handle("KITT_UNDERGLOW")
local footwell_lights = get_param_handle("KITT_FOOTWELL_LIGHTS")
local turn_signal = get_param_handle("KITT_TURN_SIGNAL")
local dome_switch = get_param_handle("KITT_DOME_SWITCH")
local brake = get_param_handle("KITT_BRAKE")  -- EFM: brake pedal, 0..1
local gear = get_param_handle("KITT_GEAR")    -- Gear_Selector.lua
turn_signal:set(0)
dome_switch:set(DOME_AUTO)

-- Keys that switch a parameter between 0 and 1. EXTERIOR: switched off when the power goes off.
local EXTERIOR = {
    [commands.HEADLIGHTS_TOGGLE] = headlights,
    [commands.FRONT_LIGHTS_TOGGLE] = fog_lights,
    [commands.UNDERGLOW_TOGGLE] = underglow,
}
local INTERIOR = {
    [commands.FOOTWELL_TOGGLE] = footwell_lights,
}
for _, parameter in pairs(EXTERIOR) do parameter:set(0) end
for _, parameter in pairs(INTERIOR) do parameter:set(0) end
local SIGNALS = { [commands.TURN_LEFT_TOGGLE] = LEFT, [commands.TURN_RIGHT_TOGGLE] = RIGHT, [commands.HAZARD_TOGGLE] = HAZARD }

-- KITT_LEVEL_<NAME>, start values from light_defs.lua
local levels = {}
for name, value in pairs(lights.LIGHTS) do
    levels[name] = get_param_handle("KITT_LEVEL_" .. name)
    levels[name]:set(value)
end
local function level(name) return tools.read(levels[name], 0, 1) end

local power = false
local position = 0 -- headlight units: 0 = in, 1 = out
local headlights_on = false
local blink = 0    -- seconds since the signal started, below BLINK_TIME
local last_signal = 0
local p_ind_state = nil -- lamps above P IND, the last state written
local lamps = {}   -- [argument] = brightness
local dt = 0
local last_time = get_model_time()

-- A lamp goes to brightness in LAMP_TIME; factor changes it at once (beams that fade in with the units)
local function set_lamp(argument, brightness, factor)
    lamps[argument] = tools.approach(lamps[argument] or 0, brightness, dt / LAMP_TIME)
    tools.set(argument, lamps[argument] * (factor or 1))
end

function SetCommand(command, value)
    if command == device_commands.POWER then
        power = value > 0
        -- LIC PLATE on the steering wheel: red with power, green while the license plate light is on (with power)
        tools.set_lamps(arguments.WHEEL.LAMPS.LIC_PLATE, { power, false, power }) -- green, yellow, red
        if not power then
            for _, parameter in pairs(EXTERIOR) do parameter:set(0) end
            turn_signal:set(0)
        end
    elseif command == commands.DOME_TOGGLE then
        dome_switch:set((math.floor(tools.read(dome_switch, 0, 2) + 0.5) + 1) % 3)
    elseif INTERIOR[command] then
        tools.toggle(INTERIOR[command])
    elseif EXTERIOR[command] and power then
        tools.toggle(EXTERIOR[command])
    elseif SIGNALS[command] and power then
        turn_signal:set(tools.read(turn_signal, 0, 3) == SIGNALS[command] and 0 or SIGNALS[command])
    end
end

-- Lamps fade and blink: every frame
make_default_activity(0.02)

function update()
    local now = get_model_time()
    dt = now - last_time
    last_time = now

    -- Headlight units and headlights. On the way in, they go off early enough to be dark at the end.
    local out = power and tools.is_on(headlights)
    position = tools.approach(position, out and 1 or 0, dt / UNIT_TIME)
    local unit = tools.smooth(position)
    set_aircraft_draw_argument_value(args.HEADLIGHT_L, unit)
    set_aircraft_draw_argument_value(args.HEADLIGHT_R, unit)
    local visible = position > (out and 0 or LAMP_TIME / UNIT_TIME)
    headlights_on = visible and (out or headlights_on)
    set_lamp(args.HEADLAMP_L, headlights_on and level("HEADLIGHTS") or 0)
    set_lamp(args.HEADLAMP_R, headlights_on and level("HEADLIGHTS") or 0)
    set_lamp(args.HEADLIGHT_BEAMS, headlights_on and level("HEADLIGHT_BEAMS") or 0,
        math.max(0, (unit - BEAM_START) / (1 - BEAM_START)))

    -- Fog lights and underglow
    local fog = power and tools.read(fog_lights, 0, 1) or 0
    set_lamp(args.GRILLE_LAMPS, fog * level("FOG"))
    set_lamp(args.GRILLE_BEAMS, fog * level("FOG_BEAMS"))
    set_lamp(args.UNDERGLOW, power and tools.read(underglow, 0, 1) * level("UNDERGLOW") or 0)

    -- Rear lamps and side markers: parking, brake, turn signals, reverse; all with power
    local signal = power and tools.read(turn_signal, 0, 3) or 0
    local braking = power and tools.read(brake, 0, 1) > BRAKE_PRESSED
    local reversing = power and math.floor(tonumber(gear:get()) or 0) == REVERSE
    blink = signal == last_signal and (blink + dt) % BLINK_TIME or 0 -- a new signal starts with the lamps on
    last_signal = signal
    local blink_on = blink < BLINK_TIME / 2
    local tail = power and level("TAIL") or 0
    local marker = power and level("MARKER_FRONT") or 0
    local steady = braking and math.max(tail, level("BRAKE")) or tail
    set_lamp(args.REAR_OUTER, tail)
    local sides = { [LEFT] = { rear = args.REAR_L, front = args.MARKER_FL }, [RIGHT] = { rear = args.REAR_R, front = args.MARKER_FR } }
    for side, lamp in pairs(sides) do
        if signal == side or signal == HAZARD then
            set_lamp(lamp.rear, blink_on and level("TURN") or tail)
            set_lamp(lamp.front, blink_on and 0 or marker)
        else
            set_lamp(lamp.rear, steady)
            set_lamp(lamp.front, marker)
        end
    end
    -- P IND on the steering wheel (it toggles the hazard lights, Wheel.lua): red with power, yellow blinks with the
    -- hazard lights. Written only when it changes (the light test of Electrics.lua sets them too).
    local p_ind = not power and 0 or (signal == HAZARD and blink_on) and 2 or 1
    if p_ind ~= p_ind_state then
        p_ind_state = p_ind
        tools.set_lamps(arguments.WHEEL.LAMPS.P_IND, { false, p_ind == 2, p_ind >= 1 }) -- green, yellow, red
    end

    set_lamp(args.MARKER_REAR, power and level("MARKER_REAR") or 0)
    set_lamp(args.PLATE_LAMPS, power and level("PLATE") or 0)
    set_lamp(args.REVERSE, reversing and level("REVERSE") or 0)

    -- Interior: dome and footwell lights, also with an open door; without power
    local switch = math.floor(tools.read(dome_switch, 0, 2) + 0.5)
    local by_door = switch ~= DOME_OFF and tools.door_open()
    set_lamp(args.DOME, (switch == DOME_ON or by_door) and level("DOME") or 0)
    set_lamp(args.FOOTWELL, (tools.is_on(footwell_lights) or by_door) and level("FOOTWELL") or 0)
end
