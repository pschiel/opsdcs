-- Class: avLuaDevice
-- Mission Editor unit options (skycrane.lua AddPropAircraft) on the exterior model. The AddPropAircraft arg only
-- poses the Mission Editor preview; in flight this device sets the argument. Every crew client runs it; the
-- other players see seat 1's value through net_animation. AI aircraft have no cockpit: the frame stays hidden.
local ARG_HOOK_FRAME = 1000 -- anti-rotation frame: 0 hidden, 1 fitted (Shapes/Sources/build_s64.py)

local dev = GetSelf()
local update_time_step = 1.0
make_default_activity(update_time_step)

local frame = 0

local function apply()
    set_aircraft_draw_argument_value(ARG_HOOK_FRAME, frame)
end

function post_initialize()
    local value = get_aircraft_property("AntiRotationFrame")
    frame = (value == true or value == 1) and 1 or 0
    apply()
end

function update()
    apply() -- keeps the value if anything else writes the argument
end

need_to_be_closed = false
