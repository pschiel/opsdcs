-- Class: avUHF_ARC_164
-- UHF radio for the radio menu; starts on 262 MHz AM (Kobuleti ATC).
local dev = GetSelf() --[[@as avUHF_ARC_164]]

function post_initialize()
    dev:set_frequency(262E6)
    dev:set_modulation(MODULATION_AM)
end

need_to_be_closed = false
