-- Moving map: runtime texture mfd1 of render target 2 (Displays/Moving_Map).
return function(channel, tv)
    tv.picture("tv_channel_map", MakeMaterial("mfd1", { 255, 255, 255, 255 }), channel)
end
