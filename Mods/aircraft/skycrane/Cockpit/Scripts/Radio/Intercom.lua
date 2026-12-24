-- Class: avIntercom
-- Intercom: routes the radio menu (ATC, Ground Crew, Cargos) through the UHF radio.
dofile(LockOn_Options.script_path .. "devices.lua")
local dev = GetSelf() --[[@as avIntercom]]
local UHF_RADIO = devices.UHF_RADIO

function post_initialize()
    dev:set_communicator(UHF_RADIO)
    dev:make_setup_for_communicator(UHF_RADIO)
end

need_to_be_closed = false
