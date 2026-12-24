-- Class: avVHF_ARC_186
-- VHF AM radio (116-151.975 MHz); VHF FM loads this script through
-- VHF_Radio_fm.lua. One band per device: radio_type 0 AM radio, 1 FM radio.
-- Power, transmit selection and PTT: EFM/src/cockpit/radio.cpp. Presets: Common/radio_presets.lua.
-- Configuration as the AH-6J mod's VHF_AM_radio.lua / VHF_FM_radio.lua (plain avVHF_ARC_186); ED's
-- A-10C uses its own subclass with the same keys (Mods/aircraft/A-10C/Cockpit/Scripts/VHF_radio/device).
-- Stub: $OPSDCS_ROOT/skills/dcs-device/references/stubs/devices/avRadios.lua
dofile(LockOn_Options.script_path .. "argument_defs.lua")
local bands = {
    AM = {
        name = "VHF AM", radio_type = 0, dial_args = arguments.VHF_DIALS.AM,
        GUI = { range = { min = 116E6, max = 151.975E6, step = 25E3 }, AM = true, FM = false },
    },
    -- AM and FM like the AH-6J FM radio: Caucasus airfields list 30-88 MHz frequencies as AM.
    FM = {
        name = "VHF FM", radio_type = 1, dial_args = arguments.VHF_DIALS.FM,
        GUI = { range = { min = 30E6, max = 87.975E6, step = 25E3 }, AM = true, FM = true },
    },
}
local band = bands[VHF_BAND or "AM"]
log.info("[debug-mod] Radio/VHF_Radio.lua " .. band.name)
dofile(LockOn_Options.common_script_path .. "Radio.lua") -- getInnerNoise, rangeUtoDb
local dev = GetSelf() --[[@as avVHF_ARC_186]]
local preset = dofile(LockOn_Options.script_path .. "Common/radio_presets.lua").get(band.name)[1]

radio_type = band.radio_type
device_timer_dt = 0.2
-- Frequency dial windows {cockpit arg, k}: digit = arg value * k. Without them get_frequency
-- stays near 0 and set_frequency has no effect. Spare args without geometry (arguments.VHF_DIALS).
local a = band.dial_args
frequency_dialer = { { a[1], 20.0 }, { a[2], 10.0 }, { a[3], 10.0 }, { a[4], 100.0 } }

innerNoise = getInnerNoise(3E-6, 10) -- V/m (dB S+N/N)
innerNoise_108_116_MHz_coeff = 1.2
frequency_accuracy = 2000.0 -- Hz
band_width = 19E3 -- Hz (6 dB selectivity)
power = 10.0 -- W
agr = {
    input_signal_deviation = rangeUtoDb(4E-6, 0.5), -- dB
    output_signal_deviation = 5 - (-4), -- dB
    input_signal_linear_zone = 10.0, -- dB
    regulation_time = 0.25, -- s
}

-- Radio-menu registration: without GUI the radio is not listed as a communicator.
GUI = band.GUI
GUI.displayName = band.name

function post_initialize()
    dev:set_frequency(preset[1])
    dev:set_modulation(preset[2])
end

need_to_be_closed = false
