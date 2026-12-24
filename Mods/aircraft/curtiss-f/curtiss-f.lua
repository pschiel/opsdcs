-- Curtiss Model F flying boat (1914-1918 US Navy trainer): two seats side by side, 100 hp Curtiss OXX-3 pusher.
-- Numbers: 1917 Model F (Wikipedia, Bowers via flyingmachines.ru); Jane's 1919 for the MF where the F has none.
-- The player flies the EFM (FM/config.lua, EFM/); SFM_Data below is only for AI units, a placeholder.
--
-- Coordinates: DCS {forward, up, right} <- Blender {X, Z, -Y} of build_curtiss_f.py. The model origin is the
-- estimated centre of mass; the hull contacts (lowest keel point) are 1.359 m below it.
local id = "Curtiss-F"

local ground = -1.459 -- contact plane: EDM WHEEL_* line ends, 0.10 m below the keel at the step (CONTACT_DROP)

add_aircraft({
    Name = id,
    DisplayName = _("[ops] Curtiss Model F"),
    Shape = "Curtiss_Model_F",
    -- Procedural propeller: DCS draws Shapes/CMF_prop_blade.fbx (one blade, build_curtiss_f.py) as a blurred
    -- disc at SFM_Data.engine.prop_locations and writes args 407 (blade angle, from the EFM's
    -- ED_FM_ENGINE_1_FAN_PHASE) and 475 (prop rpm = RELATED_RPM x Nominal_Fan_RPM; 0 below ~67 rpm). The disc
    -- shows from 475 > 1; the EDM hides its own blades from the same value.
    propellorShapeType = "3ARG_PROC_BLUR",
    propellorShapeName = "CMF_prop_blade.fbx",
    input_profile_entry = id,
    Rate = 0,
    date_of_introduction = 1914.00,
    shape_table_data = {{
        file = "Curtiss_Model_F",
        username = id,
        index = WSTYPE_PLACEHOLDER,
        life = 8,
        vis = 2,
        desrt = "self",
        fire = { 120, 2 },
        classname = "lLandPlane",
        positioning = "BYNORMAL",
        drawonmap = true,
    }},
    mapclasskey = "P0091000064",
    attribute = { wsType_Air, wsType_Airplane, wsType_Cruiser, WSTYPE_PLACEHOLDER, "Transports" },
    country_of_origin = "USA",
    Countries = { "USA" },

    -- Masses (1917): empty 1,860 lb, gross 2,460 lb; fuel 40 US gal (MF).
    M_empty = 844,
    M_nominal = 1116,
    M_max = 1116,
    M_fuel_max = 109,
    length = 8.47,
    wing_span = 13.75,
    height = 3.42,
    wing_area = 36,
    wing_type = 0,
    wing_tip_pos = { -0.5, 1.6, 6.87 },
    MOI = { 3500, 5000, 2500 },
    moment_of_inertia = { 3500, 5000, 2500 },

    -- Hull contacts (no landing gear): a level plane 0.10 m below the keel step, like a beaching cradle; resting
    -- 0.10 m compressed (FM/config.lua rest_compression), so the keel touches the ground. AI and statics sit with
    -- the origin -y + normal_weight_stroke above the ground (1.359 m). The left main is mirrored. 0.6 m travel.
    nose_gear_pos = { 2.30, ground, 0 },
    main_gear_pos = { -2.20, ground, -0.45 },
    nose_gear_amortizer_direct_stroke = 0,
    nose_gear_amortizer_reversal_stroke = -0.6,
    nose_gear_amortizer_normal_weight_stroke = -0.10,
    main_gear_amortizer_direct_stroke = 0,
    main_gear_amortizer_reversal_stroke = -0.6,
    main_gear_amortizer_normal_weight_stroke = -0.10,
    nose_gear_wheel_diameter = 0.2,
    main_gear_wheel_diameter = 0.2,
    tand_gear_max = 0.365, -- tan(20 deg); EFM front-contact yaw_limit 0.35 rad

    -- Performance (1917): 111 km/h max, ~72 km/h minimum, 2,300 ft in 10 min, ceiling 4,500 ft, 5.5 h.
    V_max_sea_level = 31,
    V_max_h = 30,
    V_opt = 25,
    V_take_off = 21,
    V_land = 21,
    Vy_max = 1.5,
    Mach_max = 0.1,
    H_max = 1370,
    range = 540,
    average_fuel_consumption = 0.0084,
    CAS_min = 20,
    Ny_min = -1,
    Ny_max = 3,
    Ny_max_e = 3,
    AOA_take_off = 0.1,
    bank_angle_max = 30,
    flaps_maneuver = 0,
    has_afteburner = false,
    has_speedbrake = false,
    has_differential_stabilizer = false,
    thrust_sum_max = 230,
    thrust_sum_ab = 230,
    RCS = 5,
    IR_emission_coeff = 0.05,
    IR_emission_coeff_ab = 0,
    brakeshute_name = 0,
    engines_count = 1,
    engines_nozzles = {},

    -- AI flies this; for the player only engine.type counts: it selects the built-in engine sound (piston;
    -- a jet type plays the jet whine). A piston type needs the full piston data set (without it the AI ends at
    -- a NaN position): the Merlin set of the debug mod (variants.lua) scaled to the OXX-3 (9.3 l V8, direct
    -- drive, 1,400 rpm, no supercharger). Not tuned; AI performance untested.
    SFM_Data = {
        aerodynamics = {
            Cy0 = 0.35,
            Mzalfa = 4.0,
            Mzalfadt = 1.0,
            kjx = 2.0,
            kjz = 0.0012,
            Czbe = -0.016,
            cx_gear = 0,
            cx_flap = 0,
            cy_flap = 0,
            cx_brk = 0,
            table_data = {
                -- Mach, Cx0, Cya (per deg), B2, B4, Omxmax, Aldop, Cymax
                { 0.0, 0.058, 0.0785, 0.08, 0.0, 0.5, 12, 1.25 },
                { 0.1, 0.058, 0.0785, 0.08, 0.0, 0.6, 12, 1.25 },
                { 0.2, 0.058, 0.0785, 0.08, 0.0, 0.6, 12, 1.25 },
            },
        },
        engine = {
            type = "Piston",
            Nmg = 32, MinRUD = 0, MaxRUD = 1, MaksRUD = 1, ForsRUD = 1,
            Nominal_RPM = 1400,
            -- DCS writes arg 475 = EFM RELATED_RPM x this, draws its blur disc only above 475 ~67 (the EDM shows
            -- its own blades below) and blurs it by 475. The EFM scales RELATED_RPM so the hand-over happens at
            -- FM/tuning.lua prop.blur_rpm (live tunable); it assumes 1400 here.
            Nominal_Fan_RPM = 1400,
            hMaxEng = 3,
            dcx_eng = 0.002,
            cemax = 0.37, cefor = 0.37,
            dpdh_m = 300, dpdh_f = 300,
            MAX_Manifold_P_1 = 101325, MAX_Manifold_P_2 = 101325, MAX_Manifold_P_3 = 101325,
            Displ = 9.3, Stroke = 0.127, V_pist_0 = 6,
            cylinder_firing_order = { 1, 8, 4, 5, 7, 2, 6, 3 },
            Nu_0 = 1.2, Nu_1 = 0.9, Nu_2 = 0.001, N_indic_0 = 1023040, N_fr_0 = 0.072, N_fr_1 = 0.02, Init_Mom = 60,
            k_adiab_1 = 0.0325, k_adiab_2 = 0.042, k_gearbox = 1, k_boost = 3, k_cfug = 0.003, k_oil = 0.00004,
            k_piston = 3000, k_reg = 0.003, k_vel = 0.017, k_Eps = 4.9, k_after_cool = 0, P_oil = 300000,
            table_data = {
                -- Mach, Pmax (N); ignored by the piston model, kept for the AI's estimates
                { 0.0, 2200 }, { 0.1, 1500 }, { 0.2, 800 },
            },
            Startup_Prework = 2, Startup_Ignition_Time = 2, Shutdown_Duration = 4,
            Startup_RPMs = { { 0, 0 }, { 1, 80 }, { 2, 80 }, { 3, 600 }, { 6, 450 } },
            D_prop = 2.35, MOI_prop = 8, prop_pitch_min = 20, prop_pitch_max = 20, prop_pitch_feather = 20,
            prop_blades_count = 2, prop_direction = 1,
            prop_locations = { { -1.077, 0.879, 0 }, { 0, 0, 0 } }, -- hub (EDM), axis along x
        },
    },

    -- Crew: two side by side; seat 1 (pilot) left. The cockpit is open: no canopy, bail-out without a seat.
    crew_size = 1,
    crew_members = {
        {
            pos = { 0.69, -0.3, -0.27 },
            ejection_seat_name = 0,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 },
            -- Not in the EDM: the cockpit (Systems/Instruments.lua) holds it at 1 = open, so the ground crew hears
            -- the pilot and the cockpit sound is not muffled.
            canopy_arg = 38,
            bailout_arg = -1, -- no canopy to wait for
            can_be_playable = true,
            role = "pilot",
            role_display_name = _("Pilot"),
        },
    },
    -- Replaces the default canopy; Door0 Any -> Bailout is the player's bail-out step (nothing to jettison).
    mechanimations = {
        Door0 = {
            { Transition = { "Any", "Bailout" }, Sequence = { { C = { { "Sleep", "for", 0.1 } } } } },
        },
    },
    -- Propeller and control surfaces of the player aircraft for the other players.
    net_animation = { 407, 11, 12, 15, 17 },

    detection_range_max = 0,
    radar_can_see_ground = false,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_GOOD, LOOK_GOOD, LOOK_GOOD),
    Sensors = {},
    Pylons = {},
    EPLRS = false,
    Tasks = { aircraft_task(Transport) },
    DefaultTask = aircraft_task(Transport),
    -- Radio menu: the 1914 boat had none; a UHF set lets the menu reach ATC and the ground crew (cockpit devices).
    HumanRadio = {
        frequency = 262.0,
        editable = true,
        minFrequency = 225.0,
        maxFrequency = 399.975,
        modulation = MODULATION_AM,
    },
    -- One cell per collision shell and line in Curtiss_Model_F.edm (names are Damage.lua cells).
    Damage = verbose_to_dmg_properties({
        NOSE_LEFT_SIDE = { critical_damage = 3 },   -- body lines: hull box corners
        NOSE_RIGHT_SIDE = { critical_damage = 3 },
        TAIL_LEFT_SIDE = { critical_damage = 3 },
        TAIL_RIGHT_SIDE = { critical_damage = 3 },
        WING_L_OUT = { critical_damage = 3 },       -- body lines: wingtip floats
        WING_R_OUT = { critical_damage = 3 },
        FUSELAGE_BOTTOM = { critical_damage = 4 },  -- shell: hull box
        WING_L_IN = { critical_damage = 4 },        -- shell: wing box
        WHEEL_F = { critical_damage = 2 },          -- gear lines
        WHEEL_L = { critical_damage = 2 },
        WHEEL_R = { critical_damage = 2 },
    }),
    DamageParts = {},
})
