-- MainPanel = {class_name, init_script}
-- creators[id] = {class_name, device_script, linked_devices, command_event_file}
-- indicators[index] = {class_name, init_script, parent_device, geometry}
-- Schemas: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/device-init.lua
MainPanel = { "ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua" }

dofile(LockOn_Options.script_path .. "devices.lua")

creators = {
    [devices.SCANNER] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Scanner.lua" },
    [devices.WIPERS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Wipers.lua" },
    [devices.MIRRORS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Mirrors.lua" },
    [devices.WINGS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Wings.lua" },
    [devices.DOORS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Doors.lua" },
    [devices.LIGHTS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Lights.lua" },
    [devices.VOICE] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Voice.lua" },
    [devices.ELECTRICS] = { "avSimpleElectricSystem", LockOn_Options.script_path .. "Systems/Electrics.lua" },
    [devices.DRIVE] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Drive.lua" },
    [devices.SENSORS] = { "avLuaDevice", LockOn_Options.script_path .. "Sensors/Sensors.lua" },
    [devices.SPEEDOMETER] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Speedometer.lua" },
    [devices.TACHOMETER] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Tachometer.lua" },
    [devices.NAVIGATION] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Navigation.lua" },
    [devices.GEAR_SELECTOR] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Gear_Selector.lua" },
    [devices.CENTER_CONSOLE] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Center_Console.lua" },
    [devices.ROOF_CONSOLE] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Roof_Console.lua" },
    [devices.WHEEL] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Wheel.lua" },
    [devices.RADAR] = { "avSimpleRadar", LockOn_Options.script_path .. "Sensors/Radar.lua" },
    [devices.EFM_SETTINGS] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/EFM_Settings.lua" },
    [devices.MUSIC_PLAYER] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Music_Player.lua" },
    [devices.AUTO_CRUISE] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Auto_Cruise.lua" },
    [devices.CHASE_CAMERA] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Chase_Camera.lua" },
    [devices.TRAILER_RAMP] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Trailer_Ramp.lua" },
    -- TV cameras (EFM/src/cockpit/camera.cpp): an avTVSensor on the car each, shown by the TV pages
    [devices.CAMERA_1] = { "KITT::avCamera1", LockOn_Options.script_path .. "Sensors/Camera/device/Camera1.lua" },
    [devices.CAMERA_2] = { "KITT::avCamera2", LockOn_Options.script_path .. "Sensors/Camera/device/Camera2.lua" },
    [devices.CAMERA_3] = { "KITT::avCamera3", LockOn_Options.script_path .. "Sensors/Camera/device/Camera3.lua" },
    -- Moving map (EFM/src/cockpit/moving_map.cpp), shown by the TV page map
    [devices.MOVING_MAP] = { "KITT::avMap", LockOn_Options.script_path .. "Displays/Moving_Map/device/Moving_Map.lua" },
}

-- KITT::ccBakeIndicator (EFM, bin/kitt_efm.dll) renders each page into a render target: 1 = mfd0 (left TV), 2 = mfd1
-- (right TV), 3 = mfd2 (all LCDs). The cameras render into 5, 6 and 8, the moving map into 7. TV connectors and
-- screens: Shapes/Sources/build_kitt_displays.py, add_tv_screens().
indicators = {
    { "KITT::ccBakeIndicator", LockOn_Options.script_path .. "Displays/TV/TV_left_init.lua", nil,
        { { "KITT_TV_LEFT_CENTER", "KITT_TV_LEFT_DOWN", "KITT_TV_LEFT_RIGHT" }, {}, 1 } },
    { "KITT::ccBakeIndicator", LockOn_Options.script_path .. "Displays/TV/TV_right_init.lua", nil,
        { { "KITT_TV_RIGHT_CENTER", "KITT_TV_RIGHT_DOWN", "KITT_TV_RIGHT_RIGHT" }, {}, 2 } },
    { "KITT::ccBakeIndicator", LockOn_Options.script_path .. "Displays/LCD/LCD_init.lua", nil, { {}, {}, 3 } },
    -- Cameras: render target 5 = mfd4 (camera 1), 6 = mfd5 (camera 2); 4 (mfd3) stays free for the stock kneeboard. The TV
    -- connectors give them the aspect of the screens.
    { "KITT::ccCamera1", LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera1_init.lua", devices.CAMERA_1,
        { { "KITT_TV_LEFT_CENTER", "KITT_TV_LEFT_DOWN", "KITT_TV_LEFT_RIGHT" }, {}, 5 } },
    { "KITT::ccCamera2", LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera2_init.lua", devices.CAMERA_2,
        { { "KITT_TV_LEFT_CENTER", "KITT_TV_LEFT_DOWN", "KITT_TV_LEFT_RIGHT" }, {}, 6 } },
    -- Moving map: render target 7 = mfd6
    { "KITT::ccMap", LockOn_Options.script_path .. "Displays/Moving_Map/indicator/Moving_Map_init.lua", devices.MOVING_MAP,
        { { "KITT_TV_LEFT_CENTER", "KITT_TV_LEFT_DOWN", "KITT_TV_LEFT_RIGHT" }, {}, 7 } },
    -- Camera 3 (IR): render target 8 = mfd7
    { "KITT::ccCamera3", LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera3_init.lua", devices.CAMERA_3,
        { { "KITT_TV_LEFT_CENTER", "KITT_TV_LEFT_DOWN", "KITT_TV_LEFT_RIGHT" }, {}, 8 } },
}
layoutGeometry = {}
attributes = {}
