-- Autostart sequences for the stock Macro_handler.lua (device AUTOSTART in device_init.lua).
-- Engines Start (iCommandEnginesStart 309, RShift+Home) runs start_sequence_full,
-- Engines Stop (iCommandEnginesStop 310, RShift+End) runs stop_sequence_full.
-- Entry: {time (s from start), device, action, value, message, message_timeout}.
-- device + action: dispatch_action(device, action, value) like a cockpit click;
-- device nil: input action, received by the EFM. Entries with the same time run together.
dofile(LockOn_Options.script_path .. "devices.lua")
dofile(LockOn_Options.script_path .. "command_defs.lua")
local dc = device_commands

-- Cold aircraft -> systems as after a hot start on the ground (post_initialize in
-- Systems/Electrics.lua and Systems/Front_Panel.lua). The *_ON commands only switch on, so the
-- sequence can run again; the sync device runs them on every seat. The generator needs a
-- running engine, so it follows the engine start.
start_sequence_full = {
    { time = 0.0, message = "AUTOSTART: battery on", message_timeout = 2 },
    { time = 0.0, device = devices.SYNC, action = dc.ELECTRICS.BATTERY_ON, value = 1 },
    { time = 1.0, message = "AUTOSTART: engines start", message_timeout = 2 },
    { time = 1.0, action = dc.EFM.ENGINES_START, value = 1 },
    { time = 3.0, message = "AUTOSTART: generator on", message_timeout = 2 },
    { time = 3.0, device = devices.SYNC, action = dc.ELECTRICS.GENERATOR_ON, value = 1 },
    { time = 4.0, message = "AUTOSTART: radios on", message_timeout = 2 },
    { time = 4.0, device = devices.SYNC, action = dc.FRONT_PANEL.RADIOS_ON, value = 1 },
    { time = 5.0, message = "AUTOSTART: ground intercom on", message_timeout = 2 },
    { time = 5.0, device = devices.SYNC, action = dc.FRONT_PANEL.GROUND_INTERCOM_ON, value = 1 },
    { time = 6.0, message = "AUTOSTART COMPLETE", message_timeout = 5 },
}

-- The EFM stops the engines directly on 310.
stop_sequence_full = {
    { time = 0.0, message = "AUTOSTOP: engines stop", message_timeout = 5 },
}
