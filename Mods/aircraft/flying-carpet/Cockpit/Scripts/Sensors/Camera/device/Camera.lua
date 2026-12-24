-- Class: FlyingCarpet::avCamera (EFM/src/cockpit/camera.cpp)
-- Camera: an avTVSensor mounted on the carpet; indicator: indicator/Camera_init.lua.
-- Displays/TV/device/TV.lua sets its position, angles and FOV for
-- channels 3/4/5 and CAM_ACTIVE only while one is shown with the TV on.
need_to_be_closed = false

get_param_handle("CAM_COLORED"):set(1.0)

-- Lua provides the schedule; the native device callback does the update work.
make_default_activity(0.01)
