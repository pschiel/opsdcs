-- Helpers for clickabledata.lua: each returns one clickable element, with its click sounds (sound_defs.lua).
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
--   dofile(LockOn_Options.script_path .. "clickable_defs.lua")
dofile(LockOn_Options.script_path .. "sound_defs.lua")
clickable = {}

-- Push button: 1 while held, 0 on release. sound: one pair {release, press}; default the button sounds.
function clickable.button(hint, device, command, argument, sound)
    return {
        class = { class_type.BTN },
        hint = hint,
        device = device,
        action = { command },
        stop_action = { command },
        arg = { argument },
        arg_value = { 1 },
        arg_lim = { { 0, 1 } },
        use_release_message = { true },
        sound = { sound or { sound_ids.BUTTON_RELEASE, sound_ids.BUTTON_PRESS } },
    }
end

-- Rotary knob, argument 0..1. With cycle it is endless and wraps at the ends.
function clickable.knob(hint, device, command, argument, cycle)
    return {
        class = { class_type.LEV },
        hint = hint,
        device = device,
        action = { command },
        arg = { argument },
        arg_value = { 0 },
        arg_lim = { { 0, 1 } },
        gain = { 0.1 },
        relative = { false },
        cycle = cycle,
    }
end

-- Selector with `positions` detents over 0..1 (argument step 1 / positions), wrapping at the ends.
-- Left click or wheel up selects the next position; the click plays on press only.
function clickable.selector(hint, device, command, argument, positions)
    local step = 1 / positions
    return {
        class = { class_type.TUMB, class_type.TUMB },
        hint = hint,
        device = device,
        action = { command, command },
        arg = { argument, argument },
        arg_value = { step, -step },
        arg_lim = { { 0, 1 - step }, { 0, 1 - step } },
        cycle = true,
        sound = { { sound_ids.CHANNEL_CLICK }, { sound_ids.CHANNEL_CLICK } },
    }
end
