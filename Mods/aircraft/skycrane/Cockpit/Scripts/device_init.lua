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
    -- Logs/S-64E-suspension-<time>.csv for gear tuning (local player only)
    [devices.SUSPENSION_TELEMETRY] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Suspension_Telemetry.lua" },
    -- Stock autostart: Engines Start/Stop (Auto Start/Stop) run the sequences in Macro_sequencies.lua.
    [devices.AUTOSTART] = { "avLuaDevice", LockOn_Options.common_script_path .. "Macro_handler.lua" },
    -- Mission Editor unit options on the exterior model (anti-rotation frame)
    [devices.MISSION_OPTIONS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Mission_Options.lua" },
    -- Cab doors (args 38 and 600), keys LCtrl+C / RCtrl+C
    [devices.DOORS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Doors.lua" },
    -- Exterior lights: position, anti-collision, landing light and searchlight with steering
    [devices.LIGHTS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Lights.lua" },
    -- Switches, knobs and levers (clickabledata.lua, cockpit_controls.lua)
    [devices.COCKPIT_PANEL] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Cockpit_Panel.lua" },
    -- Flight instruments from the flight data (cockpit_gauges.lua)
    [devices.INSTRUMENTS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Instruments.lua" },
}
indicators = {}
layoutGeometry = {}
attributes = {}
