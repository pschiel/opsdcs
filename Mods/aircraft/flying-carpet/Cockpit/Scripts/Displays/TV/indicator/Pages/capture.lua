-- Window capture of the browser and discord channels: one element for both, shown while TV_CAPTURE_VISIBLE
-- (device/TV.lua). The EFM DLL (EFM/src/cockpit/texture_replace.cpp) replaces its signature texture with the window
-- frames and only captures while it draws; static (static.lua) covers it until a frame is live.
return function(channel, tv)
    local material = MakeMaterial(tv.textures .. "tv_draw_signature.png", { 255, 255, 255, 255 })
    tv.picture("tv_channel_window_capture", material, 1, "TV_CAPTURE_VISIBLE")
end
