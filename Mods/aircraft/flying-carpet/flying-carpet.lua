-- Structural aircraft descriptor example. Physics values are placeholders for
-- schema documentation and are not validated tuning data for a real aircraft.

-- aircraft typename (used as AircraftData.Name, and must match make_flyable/make_view_settings id)
local aircraft_id = "FlyingCarpet"

-- aircraft data, needed by add_aircraft()
---@type AircraftData
local aircraft_data = {

    Name = aircraft_id,           -- aircraft name/id
    DisplayName = _("[ops] Flying Carpet"), -- localized display name
    Picture = "MQ-9_Reaper.png",  -- picture
    Rate = 40,                    -- RewardPoint in Multiplayer
    Shape = "flying-carpet",      -- shape name (without extension), used for model and visual shape
    shape_table_data = {
        {
            file = "flying-carpet", -- lods file
            life = 18,          -- lifebar
            vis = 3,            -- visibility gain
            desrt = "self",     -- name of destroyed object file name
            fire = { 300, 2 },  -- fire on the ground after destoyed: 300sec 2m
            username = aircraft_id, -- might by some display name, possibly localized
            index = WSTYPE_PLACEHOLDER,
            classname = "lLandPlane",
            positioning = "BYNORMAL",
            drawonmap = true,
        },
    },
    mapclasskey = "P0091000023",
    attribute = { wsType_Air, wsType_Airplane, wsType_Cruiser, WSTYPE_PLACEHOLDER, "Transports" },
    Categories = { "{78EFB7A2-FD52-4b57-A6A6-3BF0E1D6555F}", "Interceptor" },
    country_of_origin = "USA",

    SFM_Data = {
        -- AI only (the player EFM has its own aerodynamics). Same aerodynamics as Debug Mod, whose AI takes off and
        -- lands with them. The former set (Cy0 0.3, Cya 0.12, almost no gear/flap drag and B2/B4) kept the AI
        -- circling fast: it could not slow down to its approach speed, and the flare climbed.
        aerodynamics = {
            -- Lift: Cy = Cy0 + Cya * AoA_deg (+ cy_flap), limited by Cymax; L = 0.5 * rho * V^2 * wing_area * Cy.
            -- Drag: Cx = Cx0 + B2*Cy^2 + B4*Cy^4, plus gear/flap/speed-brake increments.
            Cy0 = 0,           -- zero-AoA lift coefficient
            Mzalfa = 6,        -- pitch stiffness: higher = faster AoA response to stick
            Mzalfadt = 1,      -- pitch damping: lower = AoA overshoot and oscillation
            kjx = 2.95,        -- roll response: higher = faster roll-rate build-up toward Omxmax
            kjz = 0.00125,     -- player pitch-response gain, scaled by dynamic pressure
            Czbe = -0.016,     -- side force from sideslip; negative opposes sideslip
            cx_gear = 0.0268,  -- drag increment, gear fully down
            cx_flap = 0.06,    -- drag increment, flaps fully down
            cy_flap = 0.4,     -- lift increment, flaps fully down
            cx_brk = 0.06,     -- drag increment, speed brake fully out
            table_data = {
                -- Mach, Cx0, Cya, B2, B4, Omxmax, Aldop, Cymax; rows are linearly interpolated by Mach
                { 0, 0.0215, 0.055, 0.08, 0.22, 0.65, 25, 1.2 },
                { 0.2, 0.0215, 0.055, 0.08, 0.22, 1.8, 25, 1.2 },
                { 0.4, 0.0215, 0.055, 0.08, 0.22, 3, 25, 1.2 },
                { 0.6, 0.0215, 0.055, 0.05, 0.28, 4.2, 25, 1.2 },
                { 0.7, 0.0215, 0.055, 0.05, 0.28, 4.2, 23, 1.15 },
                { 0.8, 0.0215, 0.055, 0.05, 0.28, 4.2, 21.7, 1.1 },
                { 0.9, 0.023, 0.058, 0.09, 0.2, 4.2, 20.1, 1.07 },
                { 1, 0.032, 0.062, 0.17, 0.15, 4.2, 18.9, 1.04 },
            },
        },
        engine = {
            Nmg = 20.5,      -- RPM at idle
            MinRUD = 0,      -- Min state of the throttle
            MaxRUD = 1,      -- Max state of the throttle
            MaksRUD = 1,     -- Military power state of the throttle
            ForsRUD = 1,     -- Afterburner state of the throttle
            type = "TurboProp",
            hMaxEng = 17,    -- Max altitude for safe engine operation in km
            dcx_eng = 0.015, -- Engine drag coeficient
            cemax = 0.37,    -- not used for fuel calulation , only for AI routines to check flight time ( fuel calculation algorithm is built in )
            cefor = 0.37,    -- not used for fuel calulation , only for AI routines to check flight time ( fuel calculation algorithm is built in )
            dpdh_m = 1025,   -- altitude coefficient for max thrust
            dpdh_f = 1025,   -- altitude coefficient for AB thrust

            k_adiab_1 = 0.037923,
            k_adiab_2 = 0.0562,
            MAX_Manifold_P_1 = 180000,
            MAX_Manifold_P_2 = 180000,
            MAX_Manifold_P_3 = 180000,
            k_after_cool = 0.0,
            Displ = 35,
            k_Eps = 6.5,
            Stroke = 0.165,
            V_pist_0 = 13,
            Nu_0 = 1.2,
            Nu_1 = 0.9,
            Nu_2 = 0.001,
            N_indic_0 = 1052480,
            N_fr_0 = 0.04,
            N_fr_1 = 0.001,
            Init_Mom = 220,
            D_prop = 3.5,
            MOI_prop = 45,
            k_gearbox = 2.4,
            P_oil = 495438,
            k_boost = 3,
            k_cfug = 0.003,
            k_oil = 0.00004,
            k_piston = 3000,
            k_reg = 0.003,
            k_vel = 0.017,
            table_data = {
                -- M (Mach), Pmax (dry/military thrust N, all engines), optional Pfor (afterburning thrust N).
                -- AI only (the player EFM has its own thrust). Lift-off at ~28 t needs about 70 m/s; with the
                -- former 16.6 kN static thrust the AI reached only 140 km/h at the end of the runway.
                { 0.0, 90000.0 },
                { 0.2, 80000.0 },
                { 0.4, 70000.0 },
                { 0.6, 60000.0 },
                { 0.8, 52000.0 },
                { 0.9, 32000.0 },
                { 1.9, 18000.0 }
            }
        },
    },

    M_empty = 19700,
    M_nominal = 27900,
    M_max = 38000,
    M_fuel_max = 8200,
    H_max = 22000,
    average_fuel_consumption = 0.271,
    CAS_min = 58,
    V_opt = 220,
    V_take_off = 61,
    V_land = 71,
    V_max_sea_level = 403,
    V_max_h = 736.11,
    Vy_max = 275,
    Mach_max = 2.25,
    Ny_min = -3,
    Ny_max = 9,
    Ny_max_e = 8,
    AOA_take_off = 0.2, -- rad; with wing_area: AI approach about 270 km/h
    bank_angle_max = 60,

    has_afteburner = false,                       -- AFB yes/no
    has_speedbrake = true,                        -- Speedbrake yes/no
    has_differential_stabilizer = false,          -- differential stabilizers

    -- No visible gear: the contacts only keep the carpet off the ground.
    -- Gear anchors at the wheel collision-line positions, 2 cm below their
    -- lower endpoints (Z 0) for the AI margin; the player EFM drops onto its
    -- FM contacts. The reversal strokes only scale AI strut args (no strut model).
    -- Mapping: DCS {x, y, z} <- Blender {x, z, -y}
    -- x = longitudinal position (forward/back), y = vertical position, z = lateral position.
    -- Blender lower endpoints (X, Y, Z):
    -- WHEEL_F = ( 2.0759,  0.1544, 0.0)
    -- WHEEL_L = (-1.4875,  1.3443, 0.0)
    -- WHEEL_R = (-1.4875, -1.3443, 0.0)
    -- AI on its wheels holds its origin at -gear_pos.y + normal_weight_stroke
    -- above the surface; -0.02 keeps it 2 cm up (0 makes an AI on a carrier
    -- deck jump between deck and hull).
    nose_gear_pos = { 2.0759, -0.02, -0.1544 }, -- nose gear contact anchor
    nose_gear_amortizer_direct_stroke = 0, -- full-extension offset of the contact point from nose_gear_pos
    nose_gear_amortizer_reversal_stroke = -0.317, -- full-compression offset (negative = up)
    nose_gear_amortizer_normal_weight_stroke = 0, -- parked compression offset; zero for no visible strut

    main_gear_pos = { -1.4875, -0.02, -1.3443 }, -- main gear contact anchor
    main_gear_amortizer_direct_stroke = 0, -- full-extension offset of the contact point from main_gear_pos
    main_gear_amortizer_reversal_stroke = -0.2, -- full-compression offset (negative = up)
    main_gear_amortizer_normal_weight_stroke = 0, -- parked compression offset; zero for no visible strut

    tand_gear_max = 2.6888, -- nosewheel steering factor (commonly set as tan(max nosewheel angle) in stock modules)
    wing_area = 110, -- AI SFM lift only (EFM: its own 56.5 m^2); lift-off at ~28 t about 230 km/h
    wing_span = 13.05,
    wing_type = 0,
    thrust_sum_max = 9200, -- kgf, = static Pmax above
    thrust_sum_ab = 9200,
    length = 19.1,
    height = 4.88,
    flaps_maneuver = 1,
    range = 2540,
    RCS = 2, -- m^2; small-aircraft signature so search and track radars can lock it
    IR_emission_coeff = 0.15,
    IR_emission_coeff_ab = 0.3,
    wing_tip_pos = { -4.366, 0.45, 6.357 },
    nose_gear_wheel_diameter = 0.2, -- metres; twice the FM/config.lua wheel_radius (invisible contact wheels)
    main_gear_wheel_diameter = 0.2,
    brakeshute_name = 0,              -- Landing - brake chute visual shape after separation
    engines_count = 2,
    engines_nozzles = {
        [1] = {
            pos = { -6.901, 0.000, -1.45 },
            elevation = 0,
            diameter = 1.3,
            exhaust_length_ab = 12.00,
            exhaust_length_ab_K = 1,
            smokiness_level = 0.01,
            afterburner_circles_count = 8,
            afterburner_circles_pos = { 0.2, 0.8 },
            afterburner_circles_scale = 1.3,
        },
        [2] = {
            pos = { -6.901, 0.000, 1.45 },
            elevation = 0,
            diameter = 1.3,
            exhaust_length_ab = 12.00,
            exhaust_length_ab_K = 1,
            smokiness_level = 0.01,
            afterburner_circles_count = 8,
            afterburner_circles_pos = { 0.2, 0.8 },
            afterburner_circles_scale = 1.3,
        },
    },
    openRamp = 1,
    mechanimations = {
        -- The carpet has no physical door. This state machine gives DCS an
        -- always-instant logical ramp for AI boarding and airborne deployment;
        -- player ground-crew loading uses AddPropAircraft CargoHalfdoor = false.
        CargoBayGates = {
            {
                Transition = { "Close", "Open" },
                Sequence = { { C = { { "Sleep", "for", 0.0 } } } },
            },
            {
                Transition = { "Open", "Close" },
                Sequence = { { C = { { "Sleep", "for", 0.0 } } } },
            },
        },
        -- Carrier catapult: AI launch needs LaunchBar and FoldableWings (arg 85 /
        -- arg 8; the carpet has neither part, so they only drive the carrier
        -- state machine). Player hookup point: EDM connector launch_bar_point.
        LaunchBar = {
            { Transition = { "Retract", "Extend" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "to", 0.881, "in", 4.4 } } } } },
            { Transition = { "Retract", "Stage" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "to", 0.815, "in", 4.4 } } } } },
            { Transition = { "Any", "Retract" }, Sequence = { { C = { { "ChangeDriveTo", "Hydraulic" }, { "VelType", 2 }, { "Arg", 85, "to", 0.000, "in", 4.5 } } } } },
            { Transition = { "Extend", "Stage" }, Sequence = {
                { C = { { "ChangeDriveTo", "Mechanical" }, { "Sleep", "for", 0.000 } } },
                { C = { { "Arg", 85, "from", 0.881, "to", 0.766, "in", 0.600 } } },
                { C = { { "Arg", 85, "from", 0.766, "to", 0.753, "in", 0.200 } } },
                { C = { { "Sleep", "for", 0.15 } } },
                { C = { { "Arg", 85, "from", 0.753, "to", 0.784, "in", 0.1, "sign", 2 } } },
                { C = { { "Arg", 85, "from", 0.784, "to", 0.881, "in", 1.0 } } },
            } },
            { Transition = { "Stage", "Pull" }, Sequence = { { C = { { "ChangeDriveTo", "Mechanical" }, { "VelType", 2 }, { "Arg", 85, "from", 0.881, "to", 0.87, "in", 0.27 } } } } },
            { Transition = { "Stage", "Extend" }, Sequence = { { C = { { "ChangeDriveTo", "HydraulicGravityAssisted" }, { "VelType", 3 }, { "Arg", 85, "from", 0.815, "to", 0.881, "in", 0.2 } } } } },
        },
        FoldableWings = {
            { Transition = { "Retract", "Extend" }, Sequence = { { C = { { "Arg", 8, "to", 0.0, "in", 5.0 } } } }, Flags = { "Reversible" } },
            { Transition = { "Extend", "Retract" }, Sequence = { { C = { { "Arg", 8, "to", 1.0, "in", 5.0 } } } }, Flags = { "Reversible", "StepsBackwards" } },
        },
        -- Pilot left-hand salute on EDM arg 402 (NLA strip 402_SaluteLeft:
        -- 0 = seated pose, 1 = hand at the brow). DCS runs GestureSaluteTaxi on
        -- each taxi-start salute, GestureSaluteLeft on the launch salute and
        -- GestureSaluteTakeOffFinalize after the launch.
        Crewman0Gestures = {
            { Transition = { "Any", "GestureSaluteTaxi" }, Sequence = {
                { C = { { "Arg", 402, "to", 1.0, "in", 0.8 } } },
                { C = { { "Sleep", "for", 0.6 } } },
                { C = { { "Arg", 402, "to", 0.0, "in", 0.8 } } },
            } },
            { Transition = { "Any", "GestureSaluteLeft" }, Sequence = {
                { C = { { "Arg", 402, "to", 1.0, "in", 0.8 } } },
                { C = { { "Sleep", "for", 1.5 } } },
                { C = { { "Arg", 402, "to", 0.0, "in", 0.8 } } },
            } },
            { Transition = { "Any", "GestureSaluteTakeOffFinalize" }, Sequence = {
                { C = { { "Arg", 402, "to", 0.0, "in", 0.3 } } },
            } },
        },
    },
    launch_bar_connected_arg_value = 0.87,
    TakeOffRWCategories = { { Name = "AircraftCarrier With Catapult" } },
    LandRWCategories = { { Name = "AircraftCarrier With Arresting Gear" } },
    -- Radio menu needs a radio (cockpit devices 10/11, comm.lua).
    HumanRadio = {
        frequency = 262.0,
        editable = true,
        minFrequency = 225.0,
        maxFrequency = 399.975,
        modulation = MODULATION_AM,
    },
    -- Unit property read by the ground-crew cargo check (Alt+'): CargoHalfdoor = false
    -- reports the cargo bay ready without checking InternalCargo.out_door mechanisms.
    AddPropAircraft = {
        { id = "CargoHalfdoor", control = "checkbox", label = _("Cargo half door"), defValue = false },
    },
    -- Cargo bay: rear half of the carpet, behind the pilot.
    cargo_max_weight = 12000,
    cargo_radius_in_menu = 2000,
    InternalCargo = {
        nominalCapacity = 10000,
        maximalCapacity = 12000,
        para_unit_point = 30,
        unit_point = 30,
        area = { 2.8, 3.2, 2.0 },
        unit_block = { 0.76, 0.775 },
        far_wall_pos = { 0.32, 0.2, 0.08 },
        deck_connector = "CARGO_VOLUME",
        ramp_connector = "RAMPA_PLATFORM",
        seat_connector = "SIT_POINT",
        out_door = {
            cargo_generic = {
                large = true,
                x = -2.3,
                z = 0.08,
                heading = math.rad(180),
                door_connector_name = "AIRDROP_REAR",
                mechanicals = {
                    close = { "CargoBayGates", "Close" },
                    deploy = { "CargoBayGates", "Open" },
                    board = { "CargoBayGates", "Open" },
                    deployable = { { mechanism = "CargoBayGates", states = { "Open" } } },
                    boardable = { { mechanism = "CargoBayGates", states = { "Open" } } },
                },
            },
        },
    },
    crew_size = 1,
    crew_members = {
        [1] = {
            pos = { 6.277, 1.198, 0 },
            ejection_seat_name = 17,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 }
        }
    },

    fires_pos = {
        [1] = { 1, 0.5, 0 },
        [2] = { 0.6, -0.25, 0.95 },
        [3] = { -0.1, -0.3, 0.95 },
        [4] = { 2, -0.5, 0.4 },
        [5] = { -0.4, -0.25, -2 },
        [6] = { -1.9, -0.18, 0.4 },
        [7] = { -1.9, -0.18, -0.4 },
        [8] = { 1.7, -0.1, 0.55 },
        [9] = { 1.7, -0.1, -0.55 },
        [10] = { -5, 0.5, 0 },
        [11] = { -5, 0.5, 0 },
    },

    singleInFlight = true,

    detection_range_max = 0,
    radar_can_see_ground = true,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_BAD, LOOK_BAD, LOOK_BAD),
    -- Back the avSimpleRWR (Cockpit/Scripts/Sensors/RWR.lua) and avSimpleRadar (Cockpit/Scripts/Sensors/Radar.lua) cockpit devices.
    Sensors = { RWR = "Abstract RWR", RADAR = "AN/APQ-159" },
    laserEquipment = {},
    Pylons = {},
    Guns = {
        gun_mount("KORD_12_7", { count = 400 }, {
            muzzle_pos_connector = "POINT_MGUN", -- position only; firing direction comes from the angles below
            -- Boresight to the sight line: eye (snap view 13) through the front sight ring.
            elevation_initial = -19.42, -- degrees, negative = down
            azimuth_initial = -1.05, -- degrees, positive = left
        }),
    },
    EPLRS = true,
    Tasks = {
        aircraft_task(Transport),
        aircraft_task(Airborne),
        aircraft_task(GroundAttack),
        aircraft_task(CAS),
        aircraft_task(AFAC),
        aircraft_task(Reconnaissance),
    },
    DefaultTask = aircraft_task(Reconnaissance),

    -- Damage cells match the EDM's collision shells and lines one to one: the model has only the three gear
    -- lines WHEEL_F/L/R (cells 83-85, also the FM suspension's damage_element). Index meaning:
    -- Scripts\Aircrafts\_Common\Damage.lua.
    Damage = {
        [83] = { critical_damage = 2, args = { 134 } },
        [84] = { critical_damage = 2, args = { 136 } },
        [85] = { critical_damage = 2, args = { 135 } },
    },

    DamageParts = {},

    Countries = { "USA", "Italy", "UK", "Turkey", "France" },
}

-- common module pattern: register aircraft inside aircraft file
add_aircraft(aircraft_data)
