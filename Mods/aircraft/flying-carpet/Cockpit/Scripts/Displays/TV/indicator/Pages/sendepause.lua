-- Test picture.
return function(channel, tv)
    tv.picture("tv_channel_sendepause", MakeMaterial(tv.textures .. "sendepause.png", { 255, 255, 255, 255 }), channel)
end
