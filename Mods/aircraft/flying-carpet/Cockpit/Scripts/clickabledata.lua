log.info("[flying-carpet] clickabledata.lua")

-- elements["PNT_name"] = clickable definition; key matches an EDM clickable point.
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
dofile(LockOn_Options.script_path .. "argument_defs.lua")
dofile(LockOn_Options.script_path .. "clickable_defs.lua")

elements = {}

-- TV: FULL-ON VOL knob as a push button. CONTRAST: one full turn for 0..1, stopping at both ends so 0 stays
-- reachable. Fine tuning: limited to the printed arrow. Channel selector: ten detents around the full circle,
-- 0.1 per channel, wraps 9 -> 0.
local tv, tv_args = device_commands.TV, arguments.TV
elements["PNT_TV_Power"] = clickable.button("TV power", devices.TV, tv.POWER, tv_args.POWER_KNOB)
elements["PNT_TV_Contrast"] = clickable.knob("TV contrast", devices.TV, tv.CONTRAST, tv_args.CONTRAST, false)
elements["PNT_TV_FineTune"] = clickable.knob("TV fine tuning", devices.TV, tv.FINE_TUNE, tv_args.FINE_TUNE, false)
elements["PNT_TV_Channel"] = clickable.selector("TV channel", devices.TV, tv.CHANNEL, tv_args.CHANNEL, 10)

-- Atari 800 XL keys: push buttons held down while clicked, without the DCS standard click. Systems/Atari.lua plays
-- the key click on press.
for name, command in pairs(device_commands.ATARI.KEYS) do
    elements["PNT_Atari_Key_" .. name] = clickable.button("Atari " .. name:gsub("_", " "), devices.ATARI, command,
        arguments.ATARI.KEYS[name], { sound_ids.NONE, sound_ids.NONE })
end
