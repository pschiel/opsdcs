-- Class: avLuaDevice
-- Carpet wave (arguments.CARPET.WAVE): the exterior carpet always waves; the cockpit TV/Atari mounts follow it.
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local update_time_step = 0.02
local argument = arguments.CARPET.WAVE
local value = -1.0
local rate = 0.4
local main_panel = GetDevice(0)
-- The TV CONTRAST knob (Displays/TV/device/TV.lua, 0.01 at start) above 0.001 lets the cockpit TV/Atari
-- mounts sway with the carpet; at 0 it holds them still at REST_PHASE.
local contrast = get_param_handle("TV_CONTRAST")
local REST_PHASE = 0.0

make_default_activity(update_time_step)

-- The exterior carpet and the cockpit TV/Atari mounts share the wave argument; the exterior
-- always waves, the cockpit mounts only follow while CONTRAST is above 0.
local function set_wave(v)
    set_aircraft_draw_argument_value(argument, v)
    main_panel:set_argument_value(argument, contrast:get() > 0.001 and v or REST_PHASE)
end

function post_initialize()
    set_wave(value)
end

function update()
    value = value + rate * update_time_step
    if value > 1.0 then
        value = value - 2.0
    end
    set_wave(value)
end

need_to_be_closed = false
