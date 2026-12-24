-- TV camera 1 (Sensors/Camera/device/Camera1.lua): keeps render target 5 rendering while KITT_CAM1_ACTIVE is set
dofile(LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera_page.lua")("render_target_5", "KITT_CAM1_ACTIVE")
