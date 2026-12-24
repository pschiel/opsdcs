-- Class: KITT::avCamera2 (EFM/src/cockpit/camera.cpp)
-- TV camera 2, the front view by default (camera.DEFAULTS in Common/camera.lua). Its picture: render target 6 (mfd5,
-- Sensors/Camera/indicator/), shown by the TV page camera2. Parameters KITT_CAM2_*: Common/camera.lua.
need_to_be_closed = false

local camera = dofile(LockOn_Options.script_path .. "Common/camera.lua")
camera.start(2)

-- The native device moves the camera with the car at this rate
make_default_activity(0.01)
