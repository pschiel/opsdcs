-- MainPanel = {class_name, init_script}
-- creators[id] = {class_name, device_script, linked_devices, command_event_file}
-- indicators[index] = {class_name, init_script, parent_device, geometry}
-- Schemas: $OPSDCS_ROOT/skills/dcs-cockpit/references/stubs/device-init.lua
log.info("[flying-carpet] device_init.lua")

MainPanel = { "ccMainPanel", LockOn_Options.script_path .. "mainpanel_init.lua" }

dofile(LockOn_Options.script_path .. "devices.lua")

creators = {
    [devices.CARPET_ANIMATION] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Carpet_Animation.lua" },
    [devices.WEAPONS] = { "avSimpleWeaponSystem", LockOn_Options.script_path .. "Systems/Weapons.lua" },
    [devices.TV] = { "avLuaDevice", LockOn_Options.script_path .. "Displays/TV/device/TV.lua" },
    [devices.ATARI] = { "avLuaDevice", LockOn_Options.script_path .. "Systems/Atari.lua" },
    [devices.RWR] = { "avSimpleRWR", LockOn_Options.script_path .. "Sensors/RWR.lua" },
    -- Native picture sources for TV channels 3-5 and 2 (EFM/src/cockpit/camera.cpp, moving_map.cpp).
    [devices.CAMERA] = { "FlyingCarpet::avCamera", LockOn_Options.script_path .. "Sensors/Camera/device/Camera.lua" },
    [devices.MOVING_MAP] = { "FlyingCarpet::avMap", LockOn_Options.script_path .. "Displays/Moving_Map/device/Moving_Map.lua" },
    [devices.RADAR] = { "avSimpleRadar", LockOn_Options.script_path .. "Sensors/Radar.lua" },
    -- Datalink computer: parses the messages of the native terminals (EFM/src/cockpit/link16.cpp).
    [devices.LINK16] = { "avLuaDevice", LockOn_Options.script_path .. "Radio/Link16.lua" },
    -- Radio menu (comm.lua): intercom with the UHF radio as communicator.
    [devices.INTERCOM] = { "avIntercom", LockOn_Options.script_path .. "Radio/Intercom.lua" },
    [devices.UHF_RADIO] = { "avUHF_ARC_164", LockOn_Options.script_path .. "Radio/UHF_Radio.lua" },
}

local TV_SCREEN = { "TV_SCREEN_CENTER", "TV_SCREEN_DOWN", "TV_SCREEN_RIGHT" }

indicators = {
    -- TV screen page baked into render target 1 (runtime texture mfd0) by the native class
    -- from bin/flying_carpet_efm.dll; the cockpit livery maps mfd0 onto OldTV_Screen.
    {
        "FlyingCarpet::ccBakeIndicator", LockOn_Options.script_path .. "Displays/TV/indicator/TV_init.lua", nil,
        { TV_SCREEN, {}, 1 },
    },
    -- Moving map (render target 2) and camera (render target 3), shown by the TV page.
    -- Same connectors as the screen, so their pictures have the screen's aspect.
    {
        "FlyingCarpet::ccMap", LockOn_Options.script_path .. "Displays/Moving_Map/indicator/Moving_Map_init.lua",
        devices.MOVING_MAP, { TV_SCREEN, {}, 2 },
    },
    {
        "FlyingCarpet::ccCamera", LockOn_Options.script_path .. "Sensors/Camera/indicator/Camera_init.lua",
        devices.CAMERA, { TV_SCREEN, {}, 3 },
    },
}

-- Stock kneeboard (devices.KNEEBOARD): render target 4 (mfd3).
dofile(LockOn_Options.common_script_path .. "KNEEBOARD/declare_kneeboard_device.lua")
