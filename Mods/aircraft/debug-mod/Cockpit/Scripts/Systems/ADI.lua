-- Class: avBaseIKP (base avADI)
-- Attitude indicator with warning flags, pitch trim and test
-- button, powered by avSimpleElectricSystem AC bus 1.
-- Filter tables from UH-1H Cockpit/Scripts/Devices_specs/CopilotAI.lua.
-- Debug Mod shows it on the left-wall lower-row pointers arguments.ADI (pointer: arg 0..1 = 0..360 deg).
dofile(LockOn_Options.script_path .. "argument_defs.lua")

pitch = {
    isLagElement = true,
    valmin = -math.rad(90),
    valmax = math.rad(90),
    T1 = 0.1,
    wmax = math.rad(80),
    bias = {
        { valmin = -math.rad(90), valmax = math.rad(90), bias = math.rad(0.3) },
    },
}

bank = {
    isLagElement = true,
    valmin = 0,
    valmax = math.rad(360),
    T1 = 0.1,
    bias = {
        { valmin = 0, valmax = math.rad(360), bias = math.rad(0.3) },
    },
}

slipBall = {
    dt = 0.015,
    tubeLen = 0.0582,
    tubeSector = math.rad(30),
}

deviationBars = {
    isLagElement = true,
    valmin = -1,
    valmax = 1,
    T1 = 0.2,
}

warnFlags = {
    valmin = 0,
    valmax = 1,
    dvalue = 11,
}

-- Cockpit draw arguments: input range (radians, slip ball -1..1) maps linearly to output.
gauges = {
    slipball = {
        arg_number = arguments.ADI.SLIPBALL,
        input = { -1, 1 },
        output = { -0.25, 0.25 },
    },
    pitch = {
        arg_number = arguments.ADI.PITCH,
        input = { -math.pi / 2, math.pi / 2 },
        output = { -0.25, 0.25 },
    },
    bank = {
        arg_number = arguments.ADI.BANK,
        input = { 0, 2 * math.pi },
        output = { 0, 1 },
    },
}

need_to_be_closed = true
