-- Class: avLuaDevice
-- Writes the EFM's tuning values (efm_settings.lua) as the cockpit parameters KITT_EFM_<NAME> while the mission loads,
-- then KITT_EFM_SETTINGS = 1. The EFM only reads them (EFM/src/fm/tunable.h) and logs in its first step whether they
-- were there.
need_to_be_closed = true -- configuration only

dofile(LockOn_Options.script_path .. "efm_settings.lua")

for name, value in pairs(efm_settings) do get_param_handle("KITT_EFM_" .. name):set(value) end
get_param_handle("KITT_EFM_SETTINGS"):set(1)
