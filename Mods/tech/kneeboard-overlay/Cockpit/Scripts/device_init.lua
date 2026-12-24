-- entry.lua registers for every aircraft; hosts missing from host_defs.lua compose nothing.
local aircraft = get_aircraft_type()
dofile(LockOn_Options.script_path .. "host_defs.lua")
if hosts[aircraft] then
    log.info("[kneeboard-overlay] device_init host=" .. aircraft)
    MainPanel = {"ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua"}
    dofile(LockOn_Options.script_path .. "devices.lua")
    creators = {
        -- Optional access example; the prop needs no device.
        [devices.HOST_ACCESS] = {"avLuaDevice", LockOn_Options.script_path .. "Systems/Host_Access.lua"},
    }
    indicators = {}
end
