-- Class: avLuaDevice
-- Scanner: moves a light over the 8 cells and back (arguments.SCANNER, first cell = cell 0 below).
-- Cell 0 is on the car's left side. Glow: SCANNER_LAMP in Shapes/Sources/build_kitt_animations.py.
-- KITT_SCANNER: 0 = off (the lamps fade out), 1 = on, 2 = test: KITT_SCANNER_0 to KITT_SCANNER_7 set the cells (0..1),
-- 3 = gradient view: the 8 steps of GRADIENT, seen from the front from left (step 1) to right (step 8).
-- KITT_SCANNER_*: the settings below, they can be changed while the scanner runs.
--
-- Each lamp:    attack        sustain         decay
--              ___/-----------------------\________
--              ^ the sweep reaches the lamp
-- The sweep reaches the next lamp every SWEEP / 7 seconds. If attack + sustain is longer than that, the neighbors
-- overlap. A lamp that still glows when it is reached again gets brighter from there, it does not start at 0.
-- Set them from the Export environment: get_param_handle("KITT_SCANNER_SWEEP"):set(0.8)
-- Sound: KITT_SCANNER_SOUND 1 = on (start), 0 = off; KITT_SCANNER_SOUND_DELAY: seconds between the end of one pass of
-- scanner.ogg and the start of the next. While the scanner runs with the sound on, KITT_SCANNER_SOUND_PLAY is
-- 1 + the delay, else 0; the EFM passes it to the sounder (Sounds/Sounders/Aircraft/Planes/KITT.lua), which plays
-- every pass to its end.
-- KITT_SCANNER_RESET: 1 while all lamps are on at the start (START_ALL), for the RESET SCAN label (Roof_Console.lua).
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

-- Parameter KITT_SCANNER_<name>: start value, min, max. Times in seconds. The start values were tuned in DCS.
local SETTINGS = {
    SPEED = { start = 1, min = 0, max = 10 },            -- factor for everything: 2 = all times are half as long, 0 = stopped
    -- From the first to the last lamp, without END_PAUSE; changes only the movement.
    SWEEP = { start = 0.95, min = 0.05, max = 10 },       -- 1.8 = min, 1 = slow, 0.8 = normal, 0.65 = fast, 0.5 = max (good range)
    END_PAUSE = { start = 0, min = 0, max = 5 },         -- extra sustain of the two end lamps; the sweep waits there, 0 = turns at once
    ATTACK = { start = 0.02, min = 0, max = 5 },         -- from off to full brightness
    ATTACK_CURVE = { start = 0, min = -20, max = 20 },   -- see ramp()
    SUSTAIN = { start = 0.08, min = 0, max = 5 },         -- at full brightness
    DECAY = { start = 1, min = 0, max = 10 },            -- from full brightness to off
    DECAY_CURVE = { start = 0, min = -20, max = 20 },    -- see ramp()
    -- How the scanner starts. Changes apply the next time it is turned on. The two options can be combined.
    START_SIDE = { start = 0, min = 0, max = 1 },        -- seen from the front: 0 = from the right (cell 0), 1 = from the left (cell 7)
    -- First, all lamps go on together. When they start to fade, the normal sweep starts at once. In a startup scene
    -- of the series, they are on for about 0.65 s, with a slower attack and a faster decay than in the sweep.
    START_ALL = { start = 0.4, min = 0, max = 10 },      -- time at full brightness, after START_ATTACK; 0 = off, only the sweep
    START_ATTACK = { start = 0.25, min = 0, max = 5 },   -- like ATTACK
    START_DECAY = { start = 1, min = 0, max = 10 },      -- like DECAY; if it is too long, the other lamps hide the start of the sweep
}

-- Arguments for 8 even steps of brightness, from dim to full (attack and decay use all of them). Between them, and from
-- 0 = off to step 1, the argument changes evenly. Choose them so that the steps look even: the glow of the model is far
-- from linear. Set KITT_SCANNER to 3 to see them, and change them with KITT_SCANNER_STEP_1 to KITT_SCANNER_STEP_8.
local GRADIENT = { 0.11, 0.21, 0.32, 0.43, 0.53, 0.64, 0.74, 0.85 }

-- Curve of attack and decay: x = part of the time (0..1), returns the part of the change (0..1).
-- curve 0 = even, above 0 = fast at first, then slower, below 0 = slow at first, then faster. 3 and -3 are clearly
-- visible. The glow of the model is already about exponential (argument 1 = 3, 0.8 = 0.41, 0.5 = 0.03). So an even
-- decay of the argument already looks like a lamp that cools down, and a decay curve above 0 makes the trail shorter.
local function ramp(x, curve)
    if math.abs(curve) < 0.01 then return x end
    return (1 - math.exp(-curve * x)) / (1 - math.exp(-curve))
end

-- The speed keys change SWEEP by SWEEP_STEP, between the fastest and the slowest good value.
local SWEEP_STEP, SWEEP_FASTEST, SWEEP_SLOWEST = 0.15, 0.35, 1.8

local CELLS = #arguments.SCANNER
local LAST = CELLS - 1

local SOUND_DELAY = 0.3 -- seconds, start value of KITT_SCANNER_SOUND_DELAY

local mode = get_param_handle("KITT_SCANNER")
mode:set(0)
local sound = get_param_handle("KITT_SCANNER_SOUND")
sound:set(1)
local sound_delay = get_param_handle("KITT_SCANNER_SOUND_DELAY")
sound_delay:set(SOUND_DELAY)
local sound_play = get_param_handle("KITT_SCANNER_SOUND_PLAY") -- EFM, sounder
local resetting = get_param_handle("KITT_SCANNER_RESET")       -- Roof_Console.lua

local settings = {}
for name, setting in pairs(SETTINGS) do
    settings[name] = get_param_handle("KITT_SCANNER_" .. name)
    settings[name]:set(setting.start)
end

local function get(name)
    return tools.read(settings[name], SETTINGS[name].min, SETTINGS[name].max)
end

-- start: when the sweep reached the lamp, from: its brightness then, release: when the decay starts,
-- peak: brightness at release. Brightness is 0..1, before GRADIENT.
local cells, test_cells = {}, {}
for i = 0, LAST do
    cells[i] = { start = 0, attack = 0, decay = 0, from = 0, release = -math.huge, peak = 0 }
    test_cells[i] = get_param_handle("KITT_SCANNER_" .. i)
    test_cells[i]:set(0)
end

local steps = {}
for i, value in ipairs(GRADIENT) do
    steps[i] = get_param_handle("KITT_SCANNER_STEP_" .. i)
    steps[i]:set(value)
end

local function step(i)
    return i > 0 and tools.read(steps[i], 0, 1) or 0
end

-- Argument for a brightness from 0 to 1
local function gradient(value)
    local x = value * #steps
    local i = math.min(math.floor(x), #steps - 1)
    return step(i) + (step(i + 1) - step(i)) * (x - i)
end

local clock = 0         -- seconds, multiplied by SPEED
local running = false
local position = 0      -- cell that the sweep reached last
local direction = 1     -- 1 = to the car's right
local sweep_start = nil -- clock when the sweep starts, nil = it has started
local reached = 0       -- clock when it reached this cell
local last_time = get_model_time()

local function brightness(cell, time)
    if time < cell.release then
        local x = cell.attack > 0 and math.min(1, (time - cell.start) / cell.attack) or 1
        return cell.from + (1 - cell.from) * ramp(x, get("ATTACK_CURVE"))
    end
    local x = cell.decay > 0 and (time - cell.release) / cell.decay or 1
    if x >= 1 then return 0 end
    return cell.peak * (1 - ramp(x, get("DECAY_CURVE")))
end

local function end_pause()
    return (position == 0 or position == LAST) and get("END_PAUSE") or 0
end

local function light(cell, time, attack, sustain, decay)
    cell.from = brightness(cell, time)
    cell.start = time
    cell.attack = attack
    cell.release = time + attack + sustain
    cell.decay = decay
    cell.peak = 1
end

local function reach(time)
    light(cells[position], time, get("ATTACK"), get("SUSTAIN") + end_pause(), get("DECAY"))
    reached = time
end

local function start()
    position = get("START_SIDE") >= 0.5 and LAST or 0
    sweep_start = clock
    local all = get("START_ALL")
    if all > 0 then
        for i = 0, LAST do light(cells[i], clock, get("START_ATTACK"), all, get("START_DECAY")) end
        sweep_start = cells[position].release
    end
end

-- The lamps that are on start to fade from their current brightness.
local function stop()
    for i = 0, LAST do
        local cell = cells[i]
        if clock < cell.release then
            cell.peak = brightness(cell, clock)
            cell.release = clock
        end
    end
end

-- Uses the exact times between two updates, so the speed does not depend on the update rate.
local function move()
    if sweep_start then
        if clock < sweep_start then return end
        reach(sweep_start)
        sweep_start = nil
    end
    local interval = get("SWEEP") / LAST -- from one cell to the next
    local next_time = reached + interval + end_pause()
    while next_time <= clock do
        if position == LAST then direction = -1 elseif position == 0 then direction = 1 end
        position = position + direction
        reach(next_time)
        next_time = reached + interval + end_pause()
    end
end

function SetCommand(command, value)
    if command == device_commands.SCANNER.TOGGLE then
        tools.toggle(mode)
    elseif command == device_commands.SCANNER.RESET and value > 0 then
        -- Start over: a running scanner starts again, a stopped one is turned on (update() starts it)
        if running then start() else mode:set(1) end
    elseif command == device_commands.SCANNER.SOUND_TOGGLE and value > 0 then
        tools.toggle(sound)
    elseif command == device_commands.SCANNER.SPEED_CHANGE then
        local sweep = get("SWEEP") - value * SWEEP_STEP
        settings.SWEEP:set(tools.clamp(sweep, SWEEP_FASTEST, SWEEP_SLOWEST))
    end
end

-- The light moves: every frame
make_default_activity(0.01)

function update()
    local now = get_model_time()
    clock = clock + (now - last_time) * get("SPEED")
    last_time = now

    local selected = tools.read(mode, 0, 3)
    local run = selected == 1
    if run and not running then start() elseif running and not run then stop() end
    running = run
    if running then move() end
    resetting:set((running and sweep_start and clock < sweep_start) and 1 or 0)
    sound_play:set((running and tools.is_on(sound)) and 1 + tools.read(sound_delay, 0, 60) or 0)

    for i = 0, LAST do
        local value
        if selected == 2 then
            value = tools.read(test_cells[i], 0, 1)
        elseif selected == 3 then
            value = step(CELLS - i)
        else
            value = gradient(brightness(cells[i], clock))
        end
        set_aircraft_draw_argument_value(arguments.SCANNER[i + 1], value)
    end
end
