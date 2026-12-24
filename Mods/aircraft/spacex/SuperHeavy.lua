-- First player-EFM ground rig. Body axis +Y is the upright booster direction.
-- The three invisible contact lines are Blender X,Y,Z -> DCS X,Z,-Y.
-- Model origin: ORIGIN_Y above the engine exits (DCS centres the external camera on it, so as high as
-- possible: at most ~19 m above the ground contacts: DCS finds no wheel-line contact farther below the
-- origin; Shapes/Sources/build_booster_9.py ORIGIN_Z). Body y below = height above the exits - ORIGIN_Y.
local id = "SuperHeavy"
local ORIGIN_Y = 18.0

local aircraft = {
    Name = id,
    DisplayName = _("[ops] Super Heavy (Booster 9)"),
    Shape = id,
    input_profile_entry = id,
    shape_table_data = {
        {
            file = id, username = id, index = WSTYPE_PLACEHOLDER,
            life = 100, vis = 3, desrt = id, fire = { 300, 5 }, -- destroyed: the intact model
            classname = "lLandPlane", positioning = "BYNORMAL", drawonmap = true,
        },
    },
    mapclasskey = "P0091000023",
    Categories = { "Interceptor" },
    Rate = 0,
    attribute = { wsType_Air, wsType_Airplane, wsType_Cruiser, WSTYPE_PLACEHOLDER, "Transports" },
    country_of_origin = "USA",
    Countries = { "USA" },

    -- Approximate masses for the 2023-era booster. Fuel is a stand-in for
    -- methalox and the EFM currently does not consume it.
    M_empty = 275000,
    M_fuel_max = 3400000,
    M_nominal = 3525000,
    M_max = 5200000, -- booster plus the optional 1,320 t Ship 25 store
    length = 70,
    height = 70,
    wing_span = 9,
    wing_area = 64,
    wing_type = 0,
    -- Mission Editor: lets the booster start from heliport parking (Mechazilla_Pad).
    takeoff_and_landing_type = "VTOL",
    wing_tip_pos = { 0, 67 - ORIGIN_Y, 4.5 },

    -- Nose, left and right virtual ground supports: an equilateral triangle
    -- inside the 9 m engine section. No visible landing gear is modeled.
    -- y matches the EDM contact-line lower ends (engine exits) and places the
    -- origin ORIGIN_Y above the ground; the 0.02 m AI margin is not needed for this
    -- player-only EFM, whose FM posts settle about 2.7 cm with the 5000 t stack.
    nose_gear_pos = { 4.2, -ORIGIN_Y, 0 },
    main_gear_pos = { -2.1, -ORIGIN_Y, -3.637 },
    nose_gear_amortizer_direct_stroke = 0,
    nose_gear_amortizer_reversal_stroke = -1.0,
    nose_gear_amortizer_normal_weight_stroke = 0,
    main_gear_amortizer_direct_stroke = 0,
    main_gear_amortizer_reversal_stroke = -1.0,
    main_gear_amortizer_normal_weight_stroke = 0,
    nose_gear_wheel_diameter = 0.30,
    main_gear_wheel_diameter = 0.30,
    tand_gear_max = 0,

    -- AI/SFM registration fallback, not a rocket physics model. The selected
    -- player EFM supplies its own upward (+Y) thrust and drag instead.
    SFM_Data = {
        aerodynamics = {
            Cy0 = 0, Mzalfa = 0, Mzalfadt = 0, kjx = 1, kjz = 0.01,
            Czbe = 0, cx_gear = 0, cx_flap = 0, cy_flap = 0, cx_brk = 0,
            table_data = {
                { 0, 0.8, 0, 0, 0, 0.2, 20, 0 },
                { 1, 0.8, 0, 0, 0, 0.2, 20, 0 },
            },
        },
        engine = {
            Nmg = 20, MinRUD = 0, MaksRUD = 1, ForsRUD = 1, MaxRUD = 1,
            type = "TurboJet", typeng = 0, hMaxEng = 100, dcx_eng = 0,
            cemax = 1, cefor = 1, dpdh_m = 0, dpdh_f = 0,
            table_data = { { 0, 76000000 }, { 1, 76000000 } },
        },
    },
    thrust_sum_max = 7750000, -- kgf, AI descriptor only
    thrust_sum_ab = 7750000,
    -- DCS switches nozzle flames with two arguments only: 29 (left engine)
    -- and 28 (right engine); a third engine shares one of them. Engine 1 =
    -- centre 3 (arg 29), engine 2 = inner 10 + outer 20 (arg 28), so the
    -- 3-engine MECO/landing state is distinct; 13-engine states show all 33.
    engines_count = 2,
    engines_nozzles = (function()
        -- 33 entries; entry n is drawn at EDM connector AFTERBURN_<n:03d> (build_booster_9.py). Entries 1-3
        -- are the centre engines.
        local list = {}
        for n = 1, 33 do
            list[n] = {
                diameter = 2.5,
                exhaust_length_ab = 140,
                exhaust_length_ab_K = 0.95,
                smokiness_level = 0.3,
                afterburner_circles_count = 1, -- shock diamonds
                afterburner_circles_pos = { 0.15, 0.6 },
                afterburner_circles_scale = 1.0,
                afterburner_effect_texture = "afterburner_F-15E_SE",
                engine_number = n <= 3 and 1 or 2,
            }
        end
        return list
    end)(),
    has_afteburner = true,
    has_speedbrake = false,
    brakeshute_name = 0,
    H_max = 100000,
    V_max_sea_level = 500,
    V_max_h = 1000,
    Mach_max = 4,
    CAS_min = 0,
    V_take_off = 0,
    V_land = 0,
    V_opt = 100,
    Vy_max = 100,
    Ny_min = -1,
    Ny_max = 4,
    Ny_max_e = 4,
    AOA_take_off = 0,
    bank_angle_max = 90,
    average_fuel_consumption = 0,

    crew_size = 1,
    crew_members = {
        [1] = {
            pos = { 0, 67 - ORIGIN_Y, 0 }, ejection_seat_name = 0,
            drop_canopy_name = 0, canopy_pos = { 0, 0, 0 },
        },
    },
    singleInFlight = true,
    detection_range_max = 0,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_BAD, LOOK_BAD, LOOK_BAD),
    Sensors = {},
    Pylons = {
        pylon(1, 0, 0, 0, 0,
            { connector = "Pylon1", use_full_connector_position = true },
            { { CLSID = "{OPS_SUPERHEAVY_SHIP25_TANK}" } }),
    },
    Tasks = { aircraft_task(Reconnaissance) },
    DefaultTask = aircraft_task(Reconnaissance),
    -- One cell per collision shell/line in SuperHeavy.edm (Shapes/Sources/build_booster_9.py), all
    -- practically indestructible: the booster must not break up on contact.
    Damage = verbose_to_dmg_properties({
        FUSELAGE_LEFT_SIDE = { critical_damage = 10000 },  -- hull rail lines (cell 9)
        FUSELAGE_RIGHT_SIDE = { critical_damage = 10000 }, -- hull rail lines (cell 10)
        FUSELAGE_BOTTOM = { critical_damage = 10000 },     -- cylindrical shell (cell 82)
        WHEEL_F = { critical_damage = 10000 },             -- contact line (cell 83)
        WHEEL_L = { critical_damage = 10000 },             -- contact line (cell 84)
        WHEEL_R = { critical_damage = 10000 },             -- contact line (cell 85)
        PIN_L = { critical_damage = 10000 },               -- catch pin line (custom cell)
        PIN_R = { critical_damage = 10000 },               -- catch pin line (custom cell)
    }),
    DamageParts = {},
    lights_data = {},
}

add_aircraft(aircraft)
