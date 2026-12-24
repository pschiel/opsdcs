-- Helpers for clickabledata.lua: each returns one clickable element of the front panel, with its click sounds
-- (sound_defs.lua). device defaults to devices.SYNC: the command then runs on every crew seat (Systems/Sync.lua).
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
--   dofile(LockOn_Options.script_path .. "clickable_defs.lua")
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "sound_defs.lua")
clickable = {}

-- Spring-loaded 3-position switch: left click +1 (lever right), right click -1 (lever left), returns to 0 on release.
function clickable.three_position_switch(hint, command, argument, device)
    return {
        class = { class_type.BTN, class_type.BTN },
        hint = hint,
        device = device or devices.SYNC,
        action = { command, command },
        stop_action = { command, command },
        arg = { argument, argument },
        arg_value = { 1, -1 },
        arg_lim = { { -1, 1 }, { -1, 1 } },
        updatable = true,
        use_OBB = true,
        use_release_message = { true, true }, -- one per action: a single true sends no stop_action
        animated = { true, true },
        animation_speed = { 12, 12 },
        sound = { { sound_ids.TOGGLE, sound_ids.TOGGLE },
                  { sound_ids.TOGGLE, sound_ids.TOGGLE } },
    }
end

-- Latching 2-position switch: left click +1 (right position), right click -1 (left position).
function clickable.two_position_switch(hint, command, argument, device)
    return {
        class = { class_type.TUMB, class_type.TUMB },
        hint = hint,
        device = device or devices.SYNC,
        action = { command, command },
        arg = { argument, argument },
        arg_value = { 2, -2 }, -- change per click: -1 + 2 = 1, 1 - 2 = -1
        arg_lim = { { -1, 1 }, { -1, 1 } },
        cycle = false,
        updatable = true,
        use_OBB = true,
        sound = { { sound_ids.TOGGLE }, { sound_ids.TOGGLE } },
    }
end

-- Momentary push button: 1 while held, 0 on release.
function clickable.push_button(hint, command, argument, device)
    return {
        class = { class_type.BTN },
        hint = hint,
        device = device or devices.SYNC,
        action = { command },
        stop_action = { command },
        arg = { argument },
        arg_value = { 1 },
        arg_lim = { { 0, 1 } },
        use_release_message = { true },
        use_OBB = true,
        sound = { { sound_ids.PUSH_RELEASE, sound_ids.PUSH_PRESS } }, -- release, press
    }
end

-- Continuous knob -1..1; drag or wheel.
function clickable.rotary_knob(hint, command, argument, device)
    return {
        class = { class_type.LEV },
        hint = hint,
        device = device or devices.SYNC,
        action = { command },
        arg = { argument },
        arg_value = { 0 },
        arg_lim = { { -1, 1 } },
        gain = { 0.15 },
        relative = { false },
        use_OBB = false,
        cycle = false,
        sound = { { sound_ids.ROTARY } },
    }
end

-- Detent knob: steps of `step` over -1..1 (0.5 = five positions, 45 degrees apart).
-- Left click / wheel up next, right click / wheel down previous; stops at the ends.
function clickable.detent_knob(hint, command, argument, step, device)
    return {
        class = { class_type.TUMB, class_type.TUMB },
        hint = hint,
        device = device or devices.SYNC,
        action = { command, command },
        arg = { argument, argument },
        arg_value = { step, -step },
        arg_lim = { { -1, 1 }, { -1, 1 } },
        cycle = false,
        sound = { { sound_ids.ROTARY }, { sound_ids.ROTARY } },
    }
end
