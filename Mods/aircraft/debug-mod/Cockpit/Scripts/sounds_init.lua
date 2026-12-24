-- sounds_init.lua: maps clickable sound IDs to Sounds/sdef/ keys.
-- Loaded when device_init.lua defines MainPanel; shares _G with clickabledata.lua.
-- Schema: $OPSDCS_ROOT/skills/dcs-sound/references/stubs/sounds-init.lua
-- Sound chain: $OPSDCS_ROOT/skills/dcs-sound/SKILL.md
log.info("[debug-mod] sounds_init.lua")

-- Dump globals (Debug Mod diagnostic only).
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("sounds_init", _G)

-- Symbolic sound IDs; clickable_defs.lua uses the same IDs.
dofile(LockOn_Options.script_path .. "sound_defs.lua")

-- sounds[sound_id] = {"sdef_key"}; clickable_defs.lua assigns IDs to elements.
sounds = {
    [sound_ids.PUSH_PRESS] = { "DebugMod/FrontPushPress" },
    [sound_ids.PUSH_RELEASE] = { "DebugMod/FrontPushRelease" },
    [sound_ids.TOGGLE] = { "DebugMod/FrontToggle" },
    [sound_ids.ROTARY] = { "DebugMod/FrontRotary" },
}
