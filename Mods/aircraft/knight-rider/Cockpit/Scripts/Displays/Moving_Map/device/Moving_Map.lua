-- Class: KITT::avMap (EFM/src/cockpit/moving_map.cpp)
-- Moving map; indicator: indicator/Moving_Map_init.lua, shown by the TV page Displays/TV/Pages/map.lua. The native
-- device reads the KITT_MAP_* parameters; Displays/Moving_Map/control.lua sets zoom, panning and KITT_MAP_ACTIVE
-- (Systems/Center_Console.lua).
need_to_be_closed = false

get_param_handle("KITT_MAP_ROTATION_RAD"):set(0.0) -- north up
get_param_handle("KITT_MAP_CHART_LEVEL"):set(0.0)
get_param_handle("KITT_MAP_SCREEN_CONDITION"):set(9.0)
get_param_handle("KITT_MAP_CHART_TYPE"):set(0.0)

make_default_activity(0.01)
