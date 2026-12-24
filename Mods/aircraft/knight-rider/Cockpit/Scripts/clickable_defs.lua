-- Helpers for clickabledata.lua: each returns one clickable element.
-- Schema: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/clickabledata.lua
clickable = {}

-- 1 while pressed, 0 when released. Without animation, the command is sent at once and DCS plays its standard click.
-- speed: animated, without a sound.
function clickable.button(hint, device, command, argument, speed)
    return {
        class = { class_type.BTN },
        hint = hint,
        device = device,
        action = { command },
        stop_action = { command },
        stop_value = { 0 }, -- without it, the release does not send 0 (as in the stock spring switches)
        arg = { argument },
        arg_value = { 1 },
        arg_lim = { { 0, 1 } },
        use_release_message = { true },
        animated = { speed ~= nil },
        animation_speed = { speed or 0 },
        use_OBB = true,
        updatable = true,
    }
end

-- Left click 1, right click -1, back to 0 when released
function clickable.spring_switch(hint, device, command, argument)
    return {
        class = { class_type.BTN, class_type.BTN },
        hint = hint,
        device = device,
        action = { command, command },
        stop_action = { command, command },
        stop_value = { 0, 0 }, -- release: 0 = stop (the window stops)
        arg = { argument, argument },
        arg_value = { 1, -1 },
        arg_lim = { { -1, 1 }, { -1, 1 } },
        use_release_message = { true, true }, -- one per action: a single true sends no stop_action
        use_OBB = true,
    }
end

-- Two levers on one point: left-button drag and the mouse wheel send changes with the first command, right-button drag
-- with the second (as the Mi-24P collective/throttle). Each axis has its own command, so a track replays it exactly.
function clickable.lever_2(hint, device, first, second, argument)
    return {
        class = { class_type.LEV, class_type.LEV },
        hint = hint,
        device = device,
        action = { first, second },
        arg = { argument, argument },
        arg_value = { 0, 0 },
        arg_lim = { { 0, 1 }, { 0, 1 } },
        gain = { 0.25, 0.25 },
        relative = { true, true },
        cycle = true,
        use_OBB = true,
        updatable = true,
    }
end

-- Mouse wheel or drag, sends changes
function clickable.lever(hint, device, command, argument)
    return {
        class = { class_type.LEV },
        hint = hint,
        device = device,
        action = { command },
        arg = { argument },
        arg_value = { 0 },
        arg_lim = { { 0, 1 } },
        gain = { 0.25 },
        relative = { true },
        cycle = true,
        use_OBB = true,
        updatable = true,
    }
end
