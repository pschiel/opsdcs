-- TV camera 1 (Sensors/Camera/device/Camera1.lua, the rear by default). Center_Console.lua keeps it rendering while a TV shows this
-- page.
return function(page, tv)
    tv.camera(page, 1)
end
