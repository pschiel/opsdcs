-- Class: KITT::avCamera1 (EFM/src/cockpit/camera.cpp)
-- TV camera 1, at the rear by default (camera.DEFAULTS in Common/camera.lua). Its picture: render target 5 (mfd4,
-- Sensors/Camera/indicator/), shown by the TV page camera1. Parameters KITT_CAM1_*: Common/camera.lua.
need_to_be_closed = false

local camera = dofile(LockOn_Options.script_path .. "Common/camera.lua")
camera.start(1)

-- The native device moves the camera with the car at this rate
make_default_activity(0.01)
