-- The message from the series, zooming in when the page is selected (Systems/Center_Console.lua starts the zoom).
return function(page, tv)
    tv.zoom_lines(page, "laser", { "PASSIVE LASER RESTRAINT", "SYSTEM ACTIVATED" }, 0.11, FONT_TV_RED)
end
