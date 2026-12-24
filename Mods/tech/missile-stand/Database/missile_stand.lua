-- Missile stand units: one static launcher (Shapes/missile_stand.edm) per missile.
-- A radar stand carries everything on one unit, like the Tor M2 donor
-- ($DCS_GAME_ROOT/CoreMods/tech/Currenthill Assets Pack/Database/Vehicles/CHAP_TorM2.lua,
-- launcher: Database/Weapons/CHAP_missiles.lua):
--   GT.WS fields  search radar
--   GT.WS[1]      tracking radar (LN type 102)
--   GT.WS[2]      launcher (LN type 4); depends_on_unit {{{"self", 1}}} = needs the tracking radar
-- Values marked "donor" come from the Tor M2; ranges and altitudes follow the missile.

local RAILS = 4 -- POINT_MISSILE_01..04 in the EDM

-- opts: missile (declared weapon table), min/max range m, min_alt/max_alt m, search_range m
local function radar_stand(name, display, opts)
    GT = {}
    GT_t.ws = 0
    set_recursive_metatable(GT, GT_t.generic_stationary)
    set_recursive_metatable(GT.chassis, GT_t.CH_t.STATIC)
    GT.chassis.life = 4

    GT.visual.shape = "missile_stand"
    GT.visual.shape_dstr = "missile_stand"
    GT.visual.fire_size = 0
    GT.visual.fire_time = 0
    GT.animation_arguments.alarm_state = -1
    GT.defaultStartAlarmState = GT_t.START_ALARM_STATES.RED

    GT.sensor = {
        max_range_finding_target = opts.search_range,
        min_range_finding_target = 500,
        max_alt_finding_target = opts.max_alt,
        min_alt_finding_target = opts.min_alt,
        height = 4.0,
    }

    -- Search radar
    GT.WS = {}
    GT.WS.maxTargetDetectionRange = opts.search_range
    GT.WS.radar_type = 104                           -- donor
    GT.WS.searchRadarMaxElevation = math.rad(65)     -- donor
    GT.WS.searchRadarFrequencies = { { 2.0e9, 4.0e9 } } -- donor

    -- Tracking radar: one channel, so one target at a time
    local tracker = GT_t.inc_ws()
    GT.WS[tracker] = {
        pos = { 0, 4, 0 }, -- above the launcher
        angles = { { math.rad(180), math.rad(-180), math.rad(-5), math.rad(65) } },
        LN = { {
            type = 102, -- donor: tracking radar
            max_number_of_missiles_channels = 1,
            distanceMin = 500,
            distanceMax = opts.search_range,
            min_trg_alt = opts.min_alt,
            max_trg_alt = opts.max_alt,
            reactionTime = 1.5,               -- donor
            reflection_limit = 0.02,          -- donor
            ECM_K = 0.4,                      -- donor
            frequencyRange = { 18e9, 27e9 },  -- donor
            beamWidth = math.rad(2),          -- donor
        } },
    }

    -- Launcher
    local launcher = GT_t.inc_ws()
    GT.WS[launcher] = {
        center = "CENTER_POINT",  -- static elevation pivot
        pointer = "POINT_SIGHT",
        angles = { { math.rad(180), math.rad(-180), math.rad(5), math.rad(65) } }, -- rails stay clear of the base
        drawArgument1 = 0,        -- EDM MS_Aim_Azimuth
        drawArgument2 = 1,        -- EDM MS_Aim_Elevation
        omegaY = math.rad(45),    -- donor
        omegaZ = math.rad(40),    -- donor
        pidY = { p = 80, i = 1.0, d = 10, inn = 10 }, -- donor
        pidZ = { p = 80, i = 1.0, d = 10, inn = 10 }, -- donor
        LN = { {
            type = 4, -- donor: SAM launcher
            distanceMin = opts.min,
            distanceMax = opts.max,
            min_trg_alt = opts.min_alt,
            max_trg_alt = opts.max_alt,
            reactionTime = 1.5,        -- donor
            launch_delay = 1.0,        -- donor
            barrels_reload_type = 3,   -- donor
            reflection_limit = 0.02,   -- donor
            ECM_K = 0.4,               -- donor
            maxShootingSpeed = 0,
            max_number_of_missiles_channels = 1,
            external_tracking_awacs = false,
            show_external_missile = true, -- shows the missile EDM on each rail
            depends_on_unit = { { { "self", tracker } } },
            sensor = {},
            PL = { {
                ammo_capacity = RAILS,
                type_ammunition = opts.missile.wsTypeOfWeapon,
                reload_time = 60, -- s; short for repeated tests
            } },
            BR = {},
        } },
    }
    local ln = GT.WS[launcher].LN[1]
    set_recursive_metatable(ln.sensor, GT_t.WSN_t[0]) -- donor
    for i = 1, RAILS do
        ln.BR[i] = { connector_name = string.format("POINT_MISSILE_%02d", i) }
    end

    GT.Name = name
    GT.DisplayName = _("[ops] " .. display)
    GT.DisplayNameShort = _(display)
    GT.Rate = 1
    GT.Crew = 1
    GT.DetectionRange = opts.search_range
    GT.airWeaponDist = opts.max
    GT.ThreatRangeMin = opts.min
    GT.ThreatRange = opts.max
    GT.mapclasskey = "P0091000087"
    GT.attribute = { wsType_Ground, wsType_SAM, wsType_Radar_Miss, WSTYPE_PLACEHOLDER,
        "AA_missile", "SR SAM", "SAM SR", "SAM TR", "RADAR_BAND1_FOR_ARM" }
    GT.category = "Air Defence"
    GT.tags = { "Air Defence", "SAM SHORAD" }
    add_surface_unit(GT)
end

radar_stand("MissileStand-SAM", "Missile Stand SAM", {
    missile = OPS_STAND_SAM,
    min = 1500, max = 10000,
    min_alt = 25, max_alt = 5000,
    search_range = 25000,
})
