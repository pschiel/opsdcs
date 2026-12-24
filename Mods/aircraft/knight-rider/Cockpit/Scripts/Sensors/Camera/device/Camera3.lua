-- Class: KITT::avCamera3 (EFM/src/cockpit/camera.cpp)
-- TV camera 3, the IR picture of the front view by default (camera.DEFAULTS and camera.IR in Common/camera.lua). Its
-- picture: render target 8 (mfd7, Sensors/Camera/indicator/), shown by the TV page camera3. Parameters KITT_CAM3_*:
-- Common/camera.lua.
need_to_be_closed = false

local camera = dofile(LockOn_Options.script_path .. "Common/camera.lua")
camera.start(3)

-- The native device moves the camera with the car at this rate
make_default_activity(0.01)
