-- The wildcard in entry.lua reaches every host; only hosts in host_defs.lua compose.
local aircraft = get_aircraft_type()
dofile(LockOn_Options.script_path .. "host_defs.lua")
if hosts[aircraft] then
    log.info("[l39-smoke-light] device_init host=" .. aircraft)
    dofile(LockOn_Options.script_path .. "devices.lua")
    creators = {}
    creators[devices.SMOKE_LIGHT] = {"avLuaDevice", LockOn_Options.script_path .. "Systems/Smoke_Light.lua"}
    indicators = {}
end
