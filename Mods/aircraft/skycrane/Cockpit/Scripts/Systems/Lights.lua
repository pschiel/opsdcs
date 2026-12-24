-- Class: avLuaDevice
-- Exterior lights of the player aircraft (AI aircraft: skycrane.lua lights_data). Writes the light arguments of the
-- EDM (Shapes/Sources/build_s64.py) every update: position lights steady, red beacons and white strobe flashing,
-- landing light and searchlight on/off and their steering. The other players see seat 1's values through
-- net_animation.
dofile(LockOn_Options.script_path .. "command_defs.lua")

local dev = GetSelf()
local update_time_step = 0.02
make_default_activity(update_time_step)

local cmd = device_commands.LIGHTS
local ARG = {
    NAV = { 190, 191, 192 }, -- left red, right green, tail white
    BEACON_TOP = 200, BEACON_BOTTOM = 202, STROBE = 83,
    LANDING = 208, SEARCH = 209,
    LANDING_TILT = 1010, SEARCH_TILT = 1011, SEARCH_TURN = 1012,
}
-- Flash patterns: period and flash length (s), phase within the period (0..1)
local BEACON = { period = 1.2, flash = 0.15 }
local STROBE = { period = 1.5, flash = 0.06 }
local TILT_SPEED = 1 / 4  -- arg per second: full tilt in 4 s
local TURN_SPEED = 2 / 12 -- arg per second: full turn (-1..1 = 360 deg) in 12 s

local state = {
    position = false, anticoll = false, landing = false, search = false,
    landing_tilt = 0, search_tilt = 0, search_turn = 0,
}
local moving = { [cmd.LANDING_TILT] = 0, [cmd.SEARCH_TILT] = 0, [cmd.SEARCH_TURN] = 0 }
local toggles = {
    [cmd.POSITION_TOGGLE] = "position", [cmd.ANTICOLL_TOGGLE] = "anticoll",
    [cmd.LANDING_TOGGLE] = "landing", [cmd.SEARCH_TOGGLE] = "search",
}
local time = 0

for command in pairs(toggles) do dev:listen_command(command) end
for command in pairs(moving) do dev:listen_command(command) end

function SetCommand(command, value)
    if toggles[command] then
        state[toggles[command]] = not state[toggles[command]]
    elseif moving[command] then
        moving[command] = value
    end
end

local function flash(pattern, phase)
    local t = (time / pattern.period + phase) % 1
    return t * pattern.period < pattern.flash and 1 or 0
end

local function clamp(value, lo, hi) return math.max(lo, math.min(hi, value)) end

function update()
    time = time + update_time_step
    state.landing_tilt = clamp(state.landing_tilt + moving[cmd.LANDING_TILT] * TILT_SPEED * update_time_step, 0, 1)
    state.search_tilt = clamp(state.search_tilt + moving[cmd.SEARCH_TILT] * TILT_SPEED * update_time_step, 0, 1)
    state.search_turn = clamp(state.search_turn + moving[cmd.SEARCH_TURN] * TURN_SPEED * update_time_step, -1, 1)

    for _, arg in ipairs(ARG.NAV) do
        set_aircraft_draw_argument_value(arg, state.position and 1 or 0)
    end
    set_aircraft_draw_argument_value(ARG.BEACON_TOP, state.anticoll and flash(BEACON, 0) or 0)
    set_aircraft_draw_argument_value(ARG.BEACON_BOTTOM, state.anticoll and flash(BEACON, 0.5) or 0)
    set_aircraft_draw_argument_value(ARG.STROBE, state.anticoll and flash(STROBE, 0.25) or 0)
    set_aircraft_draw_argument_value(ARG.LANDING, state.landing and 1 or 0)
    set_aircraft_draw_argument_value(ARG.SEARCH, state.search and 1 or 0)
    set_aircraft_draw_argument_value(ARG.LANDING_TILT, state.landing_tilt)
    set_aircraft_draw_argument_value(ARG.SEARCH_TILT, state.search_tilt)
    set_aircraft_draw_argument_value(ARG.SEARCH_TURN, state.search_turn)
end

need_to_be_closed = false
