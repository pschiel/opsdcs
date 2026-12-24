-- Class: FlyingCarpet::avMap (EFM/src/cockpit/moving_map.cpp)
-- Moving map; indicator: indicator/Moving_Map_init.lua. The native
-- device reads these parameters; Displays/TV/device/TV.lua sets MAP_ACTIVE while channel 2 is shown.
need_to_be_closed = false

get_param_handle("MAP_VOLUME_METERS"):set(10000.0)
get_param_handle("MAP_ROTATION_RAD"):set(0.0)
get_param_handle("MAP_CHART_LEVEL"):set(0.0)
get_param_handle("MAP_SCREEN_CONDITION"):set(9.0)
get_param_handle("MAP_CHART_TYPE"):set(0.0)

make_default_activity(0.01)
