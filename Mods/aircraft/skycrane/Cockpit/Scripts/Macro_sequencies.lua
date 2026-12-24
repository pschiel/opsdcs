-- Autostart sequences for the stock Macro_handler.lua (device AUTOSTART in device_init.lua).
-- Engines Start (iCommandEnginesStart 309; Auto Start LWin+Home, RShift+Home) runs start_sequence_full,
-- Engines Stop (iCommandEnginesStop 310; Auto Stop LWin+End, RShift+End) runs stop_sequence_full.
-- Entry: {time (s from start), device, action, value, message, message_timeout}.
-- The EFM starts and stops the engines on 309/310 itself (20 s rotor run-up, 40 s run-down); the
-- helicopter has no cockpit systems yet, so the sequences only show messages.
start_sequence_full = {
    { time = 0.0, message = "AUTOSTART: engines start, rotor running up", message_timeout = 5 },
    { time = 20.0, message = "AUTOSTART COMPLETE: rotor at 100 %", message_timeout = 5 },
}

stop_sequence_full = {
    { time = 0.0, message = "AUTOSTOP: engines stop, rotor running down", message_timeout = 5 },
}
