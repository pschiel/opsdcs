-- Class: avLuaDevice
-- Wipers: moves the argument WIPERS and removes the raindrops in the half where the blades are. DCS clears a half at
-- once, so on the way up, drops also disappear before the blades reach them. Mask: Shapes/Sources/build_kitt_wipers.py.
-- KITT_WIPERS: 0 = off (finishes the wipe), 1 = continuous, 2 = interval (pause after each wipe).
-- The key selects interval, continuous, off. Each wipe plays wipers.ogg (one stroke up and down) when it starts; in the
-- cockpit only.
-- Set it from the Export environment: get_param_handle("KITT_WIPERS"):set(1)
need_to_be_closed = false

dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local tools = dofile(LockOn_Options.script_path .. "Common/tools.lua")

local WIPE_TIME = 60 / 40                   -- seconds for one wipe, up and down
local NEXT = { [0] = 2, [2] = 1, [1] = 0 }  -- setting after each key press
local PAUSES = { [1] = 0, [2] = 5 }         -- seconds parked between two wipes: continuous, interval
local SOUND_AT = { 0.9, -0.15, 0.385 }      -- metres from the driver's eyes (forward, up, right): the windshield base

local selected = get_param_handle("KITT_WIPERS")
local first_half = get_param_handle("WINDSHIELD_WIPER_0")  -- DCS clears the drops: green in the mask
local second_half = get_param_handle("WINDSHIELD_WIPER_1") -- blue
selected:set(0)

local last_time = get_model_time()
local phase = 0          -- 0 = parked, 0.5 = end of the way, 1 = back
local parked = math.huge -- seconds since the last wipe; after off, the first wipe starts at once
local stroke             -- sound of one wipe, up and down

function post_initialize()
    stroke = create_sound_host("KITT_WIPERS", "3D", SOUND_AT[1], SOUND_AT[2], SOUND_AT[3]):create_sound("KITT/wipers")
end

function SetCommand(command, value)
    if command == device_commands.WIPERS.NEXT then
        selected:set(NEXT[math.floor(tools.read(selected, 0, 2) + 0.5)])
    end
end

-- The wipers move: every frame
make_default_activity(0.02)

function update()
    local now = get_model_time()
    local dt = now - last_time
    last_time = now

    local pause = PAUSES[math.floor(tools.read(selected, 0, 2) + 0.5)] -- nil = off
    if phase == 0 then parked = pause and parked + dt or math.huge end
    if phase > 0 or pause and parked >= pause then
        if phase == 0 and stroke then stroke:play_once() end -- a wipe starts from parked
        phase = phase + dt / WIPE_TIME
        if phase >= 1 then
            phase = pause == 0 and phase % 1 or 0
            parked = 0
            if phase > 0 and stroke then stroke:play_once() end -- continuous: the next wipe starts at once
        end
    end

    local position = (1 - math.cos(2 * math.pi * phase)) / 2
    local moving = phase > 0
    set_aircraft_draw_argument_value(arguments.WIPERS, position)
    first_half:set(moving and position < 0.5 and 1 or 0)
    second_half:set(moving and position >= 0.5 and 1 or 0)
end
