log.info("[flying-carpet] sounds_init.lua")

-- sounds_init.lua shares _G with device_init.lua and clickabledata.lua.
-- sounds[sound_id] = {"sdef_key"}; clickable_defs.lua assigns the IDs to elements.
dofile(LockOn_Options.script_path .. "sound_defs.lua")

sounds = {
    [sound_ids.BUTTON_PRESS] = { "FlyingCarpet/TVButtonPress" },
    [sound_ids.BUTTON_RELEASE] = { "FlyingCarpet/TVButtonRelease" },
    [sound_ids.CHANNEL_CLICK] = { "FlyingCarpet/TVChannelClick" },
}
