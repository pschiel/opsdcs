-- MainPanel = {class_name, init_script}
-- creators[id] = {class_name, device_script, linked_devices, command_event_file}
-- indicators[index] = {class_name, init_script, parent_device, geometry}
-- Schemas: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/device-init.lua
MainPanel = { "ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua" }

dofile(LockOn_Options.script_path .. "devices.lua")

creators = {
    -- Radio menu (comm.lua): intercom with the UHF radio as communicator.
    [devices.INTERCOM] = { "avIntercom", LockOn_Options.script_path .. "Radio/Intercom.lua" },
    [devices.UHF_RADIO] = { "avUHF_ARC_164", LockOn_Options.script_path .. "Radio/UHF_Radio.lua" },
    -- Instruments from the flight data (cockpit_gauges.lua); holds the open "canopy" (arg 38).
    [devices.INSTRUMENTS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Instruments.lua" },
}
indicators = {}
layoutGeometry = {}
attributes = {}
