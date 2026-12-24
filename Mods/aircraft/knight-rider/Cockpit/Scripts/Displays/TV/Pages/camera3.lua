-- TV camera 3 (Sensors/Camera/device/Camera3.lua, the IR front view by default). Center_Console.lua keeps it rendering
-- while a TV shows this page.
return function(page, tv)
    tv.camera(page, 3)
end
