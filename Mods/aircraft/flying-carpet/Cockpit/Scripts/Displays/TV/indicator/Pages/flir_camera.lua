-- Camera, FLIR pod preset (device/TV.lua): runtime texture mfd2 of render target 3 (Sensors/Camera). The material
-- color multiplies the texture: the gray FLIR picture turns muted phosphor green.
return function(channel, tv)
    tv.picture("tv_channel_camera", MakeMaterial("mfd2", { 105, 160, 85, 255 }), channel)
end
