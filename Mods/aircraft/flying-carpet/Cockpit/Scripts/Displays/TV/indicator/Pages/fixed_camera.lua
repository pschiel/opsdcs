-- Camera, fixed world preset (device/TV.lua): runtime texture mfd2 of render target 3 (Sensors/Camera).
return function(channel, tv)
    tv.picture("tv_channel_fixed_camera", MakeMaterial("mfd2", { 255, 255, 255, 255 }), channel)
end
