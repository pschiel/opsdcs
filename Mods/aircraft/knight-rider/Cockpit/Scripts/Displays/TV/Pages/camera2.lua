-- TV camera 2 (Sensors/Camera/device/Camera2.lua, the front view by default). Center_Console.lua keeps it rendering
-- while a TV shows this page.
return function(page, tv)
    tv.camera(page, 2)
end
