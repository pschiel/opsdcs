-- Class: avIntercom
-- Registers itself in the radio menu as interphone "INTERCOM" (Ground Crew);
-- no GUI table needed. The transmitting radio is made current by EFM/src/cockpit/radio.cpp
-- (avCommunicator::setAsCurrent); the radio menu tunes and selects communicators itself.
log.info("[debug-mod] Radio/Intercom.lua")
local dev = GetSelf() --[[@as avIntercom]]
local dump = dofile(LockOn_Options.script_path .. "Common/debug_dump.lua")
dump("Intercom/_G", _G)
dump("Intercom/GetSelf", dev, 3)

need_to_be_closed = false
