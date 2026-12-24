-- Class: avMechCompass
-- Stock standby magnetic compass: drives the cockpit draw arguments
-- in `gauge` from this config script. Config based on F-5E Cockpit/Scripts/Instruments/StandbyCompass.lua.
-- Debug Mod shows it on the left-wall gauge pointers arguments.STANDBY_COMPASS (pointer: arg 0..1 = 0..360 deg).
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local compass = arguments.STANDBY_COMPASS

device_timer_dt = 0.02
deviceLocalPos = {0.0, 0.0, 0.0}       -- aircraft coordinates
heading_threshold = math.rad(1.0)      -- radians
max_pitch_bank = math.rad(20.0)        -- radians
force_K = 0.01                         -- dimensionless
damper_K = 0.015                       -- dimensionless

-- Deviation table: heading, deviation, heading, deviation, ... (radians)
deviation = {
    math.rad(0),   math.rad(0),
    math.rad(90),  math.rad(5),
    math.rad(180), math.rad(0),
    math.rad(270), math.rad(-5),
    math.rad(360), math.rad(0),
}

panelReferencedPitchBankAnimation = false

gauge = {
    heading = { arg_number = compass.HEADING, input = {0.0, math.pi * 2.0},       output = {0, 1} },        -- one turn
    pitch   = { arg_number = compass.PITCH, input = {-math.pi / 2, math.pi / 2}, output = {-0.25, 0.25} }, -- +-90 deg
    bank    = { arg_number = compass.BANK, input = {-math.pi, math.pi},         output = {-0.5, 0.5} },   -- +-180 deg
}

need_to_be_closed = true
