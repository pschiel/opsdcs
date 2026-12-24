local aircraft_id = "KITT"
local shape_name = "kitt"

---@type AircraftData
local aircraft_data = {
    Name = aircraft_id,
    DisplayName = _("[ops] KITT"),
    Shape = shape_name,

    -- Approximate third-generation Pontiac Firebird Trans Am curb weight.
    M_empty = 1600,
    M_nominal = 1700, -- with full fuel; also the mass in FM/config.lua
    M_max = 2000,
    M_fuel_max = 100,

    length = 4.99,
    wing_span = 1.97, -- with mirrors
    height = 1.25,
    -- Right tip of the open wings, rear corner: the wake vortices start here (0.8 x z from the middle). The visible
    -- wingtip trails start at the connectors FLOW_001 and FLOW_002 instead, which follow the wings.
    wing_tip_pos = { -0.72, 0.34, 3.09 },

    -- Initial placement, AI and statics. The player's four wheels are in FM/config.lua.
    -- y is the bottom of the fully extended tires; the strokes are the travel of the springs. DCS needs the model
    -- origin at least 0.02 m above the ground here, so the placement is 2 cm higher than the normal height
    -- (normal_weight_stroke would be -0.0803). The player's springs then settle to the normal height.
    nose_gear_pos = { 1.1768, -0.0803, 0 },
    nose_gear_amortizer_direct_stroke = 0,
    nose_gear_amortizer_reversal_stroke = -0.100,
    nose_gear_amortizer_normal_weight_stroke = -0.060,
    main_gear_pos = { -1.3882, -0.0803, -0.7745 }, -- rear left, mirrored for the right
    main_gear_amortizer_direct_stroke = 0,
    main_gear_amortizer_reversal_stroke = -0.128,
    main_gear_amortizer_normal_weight_stroke = -0.060,
    nose_gear_wheel_diameter = 0.635,
    main_gear_wheel_diameter = 0.635,
    tand_gear_max = 0.7002, -- tan(35 deg)
    wheel_steering_angle_max = math.rad(35), -- steering angle of the model at arguments 2 and 350 = +/-1

    -- Generic aircraft scaffold below: registration, basic SFM, envelope, and systems.
    Rate = 0,
    shape_table_data = {
        {
            file = shape_name,
            username = aircraft_id,
            index = WSTYPE_PLACEHOLDER,
            life = 100,
            vis = 3,
            desrt = "self",
            fire = { 0, 0 },
            classname = "lLandPlane",
            positioning = "BYNORMAL",
            drawonmap = true,
        },
    },
    mapclasskey = "P0091000023",
    -- "Fighters" expands to "Air" in the ME database; without a string category the ME finds no callsigns.
    attribute = { wsType_Air, wsType_Airplane, wsType_Fighter, WSTYPE_PLACEHOLDER, "Fighters" },
    Categories = { "Interceptor" },
    country_of_origin = "USA",

    -- Built-in SFM data is intentionally basic: KITT is player-only (EFM). An AI KITT flies this SFM, which has no
    -- lift and no thrust, so it cannot take off; the AI cannot open the wings (argument 609) anyway. AI taxiing
    -- does not need thrust: an AI KITT still taxis at 30 km/h and blocks the runway (use Uncontrolled in missions).
    SFM_Data = {
        aerodynamics = {
            Cy0 = 0,
            Mzalfa = 4,
            Mzalfadt = 1,
            kjx = 1,
            kjz = 0.01,
            Czbe = -0.01,
            cx_gear = 0,
            cx_flap = 0,
            cy_flap = 0,
            cx_brk = 0,
            table_data = {
                -- Mach, Cx0, Cya, B2, B4, Omxmax, Aldop, Cymax
                { 0.0, 0.05, 0.05, 0.02, 0, 0.5, 10, 0.8 },
                { 1.0, 0.05, 0.05, 0.02, 0, 0.5, 10, 0.8 },
            },
        },
        engine = {
            Nmg = 20,
            MinRUD = 0,
            MaksRUD = 1,
            ForsRUD = 1,
            MaxRUD = 1,
            type = "TurboJet",
            -- No built-in jet sound outside (the cockpit keys: Sounds/sdef/Aircrafts/Engines/KITT/); the sounder plays
            -- KITT's sounds (engine 1 and named values from the EFM, EFM/src/sound/sounder.h); engine 2 is unused
            sound_name = {},
            hMaxEng = 1,
            dcx_eng = 0,
            cemax = 1,
            cefor = 1,
            dpdh_m = 0,
            dpdh_f = 0,
            table_data = {
                { 0.0, 0 },
                { 1.0, 0 },
            },
        },
    },

    H_max = 20000,
    average_fuel_consumption = 0.01,
    CAS_min = 1,
    V_opt = 30,
    V_take_off = 30,
    V_land = 30,
    V_max_sea_level = 135, -- m/s, about 300 mph: also the air-start limit of the Mission Editor
    V_max_h = 135,
    Vy_max = 5,
    Mach_max = 0.45,
    Ny_min = -1,
    Ny_max = 2,
    Ny_max_e = 2,
    AOA_take_off = 0,
    bank_angle_max = 10,

    has_afteburner = false,
    has_speedbrake = false,
    has_differential_stabilizer = false,

    wing_area = 36,
    wing_type = 0,
    thrust_sum_max = 200,
    thrust_sum_ab = 200,
    flaps_maneuver = 0,
    range = 1,
    RCS = 1,
    IR_emission_coeff = 0,
    IR_emission_coeff_ab = 0,
    brakeshute_name = 0,
    engines_count = 2,
    engines_nozzles = {},
    sounderName = "Aircraft/Planes/KITT", -- Sounds/Sounders/Aircraft/Planes/KITT.lua: door and window sounds

    crew_size = 1,
    crew_members = {
        [1] = {
            pos = { -0.42, 1.00, -0.385 }, -- driver, left seat; same as CockpitLocalPoint in Views.lua
            ejection_seat_name = 0,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 },
            -- Openness of the seat (outside sound, ground crew): the largest weight * argument. Doors and windows
            -- (Systems/Doors.lua): own door half open or own window down = fully open, the passenger side counts less.
            canopy_args = { 600, 2.0, 601, 1.0, 602, 1.0, 603, 0.5 }, -- door L, door R, window L, window R
        },
    },
    singleInFlight = true,
    detection_range_max = 0,
    radar_can_see_ground = false,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_BAD, LOOK_BAD, LOOK_BAD),
    -- RADAR: the air radar of Cockpit/Scripts/Sensors/Radar.lua (avSimpleRadar needs an entry; its range comes from the
    -- script's max_available_distance)
    Sensors = { RADAR = "AN/APG-63" },
    Pylons = {},
    EPLRS = false,
    Tasks = { aircraft_task(Reconnaissance) },
    DefaultTask = aircraft_task(Reconnaissance),
    -- One cell for every shell and line in the model (Shapes/Sources/build_kitt_collision.py).
    -- Cell numbers: damage_cells in Scripts/Aircrafts/_Common/Damage.lua. droppable = false: a cell stops at 0.9 damage and
    -- is never destroyed, which would take nearly all of the unit's life (also FM/config.lua rigid_body_*).
    Damage = {
        [82] = { critical_damage = 100, droppable = false }, -- FUSELAGE_BOTTOM: body shell
        -- Body lines, one cell per corner: DCS keeps one ground contact per cell.
        [1] = { critical_damage = 100, droppable = false },  -- NOSE_LEFT_SIDE
        [2] = { critical_damage = 100, droppable = false },  -- NOSE_RIGHT_SIDE
        [56] = { critical_damage = 100, droppable = false }, -- TAIL_LEFT_SIDE
        [57] = { critical_damage = 100, droppable = false }, -- TAIL_RIGHT_SIDE
        -- Wheels: line and tire shell. With 20, a hard slide with the wheels steered (the tire shell touches the
        -- ground near full compression) damaged a wheel, and DCS then lifts its contact by about 0.15 m.
        [173] = { critical_damage = 1000, droppable = false }, -- WHEEL_FL
        [174] = { critical_damage = 1000, droppable = false }, -- WHEEL_FR
        [84] = { critical_damage = 1000, droppable = false },  -- WHEEL_L: rear left
        [85] = { critical_damage = 1000, droppable = false },  -- WHEEL_R: rear right
    },
    DamageParts = {},
    -- Over-wing vapor on the open wings: points in Shapes/kitt_vapor.owv (Shapes/Sources/build_kitt_wings.py)
    effects_presets = {
        { effect = "OVERWING_VAPOR", file = current_mod_path .. "/Effects/kitt_overwingVapor.lua" },
    },
    input_profile_entry = aircraft_id,
    Countries = { "USA" },
}

add_aircraft(aircraft_data)
