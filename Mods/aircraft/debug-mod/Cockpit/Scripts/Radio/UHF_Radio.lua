-- Class: avUHF_ARC_164
-- UHF1 radio; UHF2 and UHF G load this script through
-- UHF_Radio_2.lua and UHF_Radio_guard.lua (RADIO_NAME).
-- Power, transmit selection and PTT: EFM/src/cockpit/radio.cpp. Presets: Common/radio_presets.lua.
-- Stub: $OPSDCS_ROOT/skills/dcs-device/references/stubs/devices/avRadios.lua
local radio_name = RADIO_NAME or "UHF1"
log.info("[debug-mod] Radio/UHF_Radio.lua " .. radio_name)
local dev = GetSelf() --[[@as avUHF_ARC_164]]
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("UHF_Radio/_G", _G)
dump("UHF_Radio/GetSelf", dev, 3)
local preset = dofile(LockOn_Options.script_path .. "Common/radio_presets.lua").get(radio_name)[1]

-- Radio-menu registration: without GUI the radio is not listed as a communicator.
GUI = {
    range = { min = 225E6, max = 399.975E6, step = 25E3 }, -- Hz
    displayName = radio_name,
    AM = true,
    FM = false,
}

function post_initialize()
    dev:set_frequency(preset[1])
    dev:set_modulation(preset[2])
end

need_to_be_closed = false
