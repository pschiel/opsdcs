-- Sikorsky S-64E Skycrane: main rotor + tail rotor (scheme 0). AI helicopter values start from the
-- Mi-24P (CoreMods/aircraft/Mi-24P/Mi-24P.lua, the closest plaintext single-rotor donor) and are scaled
-- to the S-64E (empty 8.7 t, max 19.1 t, 2 x 3,355 kW, 6 blades, 21.95 m rotor). Guessed, not tuned.
--
-- Coordinates: DCS {forward, up, right} <- Blender {X, Z, -Y} of build_s64.py. The model origin is on the
-- centre line above the main gear, 4.0 m above the tyre bottoms (gear fully extended).
local id = "S-64E"

local rotor_hub = { 2.622, 1.78, 0 }        -- main rotor hub (mast top)
local tail_hub = { -11.114, 1.315, -1.058 } -- tail rotor hub, left side of the pylon

-- lights_data entries: an EDM light argument the AI switches on; with a period it flashes (controller "Strobe").
local function arg_light(argument, period, flash_time, phase_shift)
    if not period then return { typename = "argumentlight", argument = argument } end
    return { typename = "argumentlight", argument = argument, controller = "Strobe", period = period,
             flash_time = flash_time, phase_shift = phase_shift }
end
local function lights(list) return { typename = "collection", lights = list } end
add_aircraft({
    Name = id,
    DisplayName = _("[ops] S-64E Skycrane"),
    Shape = "S64_Skycrane",
    input_profile_entry = id,
    Rate = 0,
    shape_table_data = {{
        file = "S64_Skycrane",
        username = id,
        index = WSTYPE_PLACEHOLDER,
        life = 30,
        vis = 3,
        desrt = "self",
        fire = { 300, 4 },
        classname = "lLandPlane",
        positioning = "BYNORMAL",
        drawonmap = true,
    }},
    mapclasskey = "P0091000021",
    attribute = { wsType_Air, wsType_Helicopter, wsType_Cruiser, WSTYPE_PLACEHOLDER, "Transport helicopters" },
    country_of_origin = "USA",
    Countries = { "USA" },

    -- Masses (S-64E): empty 19,234 lb, max 42,000 lb; fuel guessed.
    M_empty = 8724,
    M_nominal = 11500,
    M_max = 19050,
    M_fuel_max = 2500,
    length = 21.4,         -- fuselage; 27 m with rotors turning
    wing_span = 21.95,     -- rotor diameter (parking size)
    height = 7.3,          -- ground to the top of the tail rotor disc
    wing_tip_pos = { 2.622, 1.6, 10.97 },
    -- AI inertia: Mi-24P MOI scaled by mass (x1.3 roll) and length^2 (x1.8 pitch/yaw).
    MOI = { 21500, 140000, 135000 },
    moment_of_inertia = { 21500, 140000, 135000 },

    -- Rotors
    scheme = 0,                -- main rotor + tail rotor
    rotor_diameter = 21.95,
    blades_number = 6,
    blade_chord = 0.66,
    blade_area = 4.8,          -- Mi-24P 3.34 scaled by radius x chord
    rotor_RPM = 185,           -- positive: the procedural rotor (rotor_animation) is drawn; counter-clockwise
    tail_rotor_RPM = -850,     -- sign opposite to rotor_RPM; the EFM reports the main-rotor speed for the tail too
    rotor_MOI = 35000,         -- Mi-24P 14300 x blades x radius^3
    rotor_height = rotor_hub[2],
    rotor_pos = rotor_hub,
    tail_pos = tail_hub,
    thrust_correction = 0.7,   -- Mi-24P; first value to tune (too little: no hover, too much: climbs away)
    centering = -0.09,         -- Mi-24P
    tail_fin_area = 3.5,
    tail_stab_area = 2.0,
    fuselage_Cxa0 = 0.5,
    fuselage_Cxa90 = 5.9,
    fuselage_area = 5.5,

    -- Gear: tyre bottoms at full extension (EDM WHEEL_* collision lines); the right main is mirrored.
    -- An AI helicopter moves the struts lead_stock_* metres per argument unit: the EDM strokes on args
    -- 1 (nose, 0.08 m) and 4/6 (mains, 0.25 m).
    nose_gear_pos = { 8.549, -3.979, 0 },
    main_gear_pos = { 1.144, -3.998, 3.013 },
    lead_stock_support = 0.08,
    lead_stock_main = 0.25,
    nose_gear_amortizer_direct_stroke = 0,
    nose_gear_amortizer_reversal_stroke = -0.08,
    nose_gear_amortizer_normal_weight_stroke = 0,
    main_gear_amortizer_direct_stroke = 0,
    main_gear_amortizer_reversal_stroke = -0.25,
    main_gear_amortizer_normal_weight_stroke = 0,
    nose_gear_wheel_diameter = 0.632,
    main_gear_wheel_diameter = 1.004,
    tand_gear_max = 0,
    wheel_steering_angle_max = 0.45, -- rad: nose wheel angle at arg 2 = +-1 (EDM; EFM yaw_limit)

    -- AI uses the built-in helicopter path; the player uses FM/config.lua's EFM.
    SFM_Data = {
        engine = {
            type = "TurboShaft",
            Nmg = 35, MinRUD = 0, MaxRUD = 1, MaksRUD = 1, ForsRUD = 1,
            Startup_Prework = 10, Startup_Duration = 10, Shutdown_Duration = 10, -- short for testing
            hMaxEng = 19, dcx_eng = 0.0134, cemax = 1.24, cefor = 2.56, dpdh_m = 1340, dpdh_f = 1340,
            table_data = { -- Mi-24P
                { 0.0, 26000, 26000 }, { 0.1, 26000, 26000 }, { 0.2, 24430, 24430 }, { 0.3, 23040, 23040 },
                { 0.4, 22090, 22090 }, { 0.5, 21490, 21490 }, { 0.6, 21310, 21310 }, { 0.7, 21400, 21400 },
                { 0.8, 22090, 22090 }, { 0.9, 23300, 23300 }, { 1.0, 24260, 24260 },
            },
        },
    },
    -- Per engine: P&W JFTD12-4A, 4,500 shp (3,355 kW). Power curve: Mi-24P (TV3-117) x 2.07.
    engine_data = {
        power_take_off = 3000,
        power_max = 3355,
        power_WEP = 3355,
        power_TH_k = {
            { 0, -478.6, 4656.5 },
            { 0, -478.6, 4656.5 },
            { 0, -674.8, 5451.3 },
            { 0, -488.5, 4006.1 },
        },
        SFC_k = { 2.045e-007, -0.0006328, 0.803 },
        power_RPM_k = { -0.08639, 0.24277, 0.84175 },
        power_RPM_min = 9.1384,
        sound_name = "Aircrafts/Engines/EngineTV3117",
    },
    sound_name = "Aircrafts/Engines/RotorMi24",
    engines_count = 2,
    engines_nozzles = {},

    -- Performance (S-64E): 109 kt max, 91 kt cruise, 1,330 ft/min climb; hover ceilings IGE 10,600 ft,
    -- OGE 6,900 ft; service ceiling 9,000 ft. H_din_two_eng no higher than a reduced-speed climb reaches.
    V_max = 203,           -- km/h
    V_max_cruise = 170,
    Vy_max = 6.8,
    Vy_land_max = 12.8,
    H_max = 2740,
    H_stat_max = 2100,
    H_stat_max_L = 3230,
    H_din_two_eng = 2700,
    H_din_one_eng = 1200,
    range = 370,
    flight_time_typical = 120,
    flight_time_maximum = 150,
    average_fuel_consumption = 0.25,
    CAS_min = 20,
    V_opt = 45,
    V_take_off = 30,
    V_land = 30,
    V_max_sea_level = 56,
    V_max_h = 56,
    Mach_max = 0.3,
    Ny_min = -0.5,
    Ny_max = 2.0,
    Ny_max_e = 2.5,
    AOA_take_off = 0,
    bank_angle_max = 30,
    has_afteburner = false,
    has_speedbrake = false,
    has_differential_stabilizer = false,
    wing_area = 45,
    wing_type = 0,
    thrust_sum_max = 6000,
    thrust_sum_ab = 6000,
    flaps_maneuver = 0,
    RCS = 12,
    IR_emission_coeff = 0.5,
    IR_emission_coeff_ab = 0,
    brakeshute_name = 0,

    -- Crew: pilot right, copilot left, aft-facing crane operator behind the copilot (cockpit EDM origin
    -- = pilot's eye; Views.lua has one camera per seat). The cab doors: left arg 38 (canopy argument),
    -- right arg 600. Seat switching in multiplayer as in the stock two-seaters.
    crew_stations = "HumanOrchestra",
    crew_size = 3,
    crew_members = {
        {
            pos = { 8.62, -0.95, 0.595 },
            ejection_seat_name = 0,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 },
            canopy_arg = 600,
            canopy_args = { 600, 2.0, 38, 0.5 },
            can_be_playable = true,
            role = "pilot",
            role_display_name = _("Pilot"),
        },
        {
            pos = { 8.62, -0.95, -0.595 },
            ejection_seat_name = 0,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 },
            canopy_arg = 38,
            canopy_args = { 38, 2.0, 600, 0.5 },
            can_be_playable = true,
            role = "copilot",
            role_display_name = _("Copilot"),
        },
        {
            pos = { 7.90, -1.67, -0.52 },
            ejection_seat_name = 0,
            drop_canopy_name = 0,
            canopy_pos = { 0, 0, 0 },
            canopy_arg = 38,
            canopy_args = { 38, 2.0, 600, 0.5 },
            can_be_playable = true,
            role = "operator",
            role_display_name = _("Aft Pilot"),
        },
    },

    -- Mission Editor unit option: which seat takes control directly on "Request Aircraft Control"
    -- (iCommandNetCrewRequestControl); -2 grants every request directly.
    AddPropAircraft = {
        -- Erickson's anti-rotation frame under the winch (arg 1000; Cockpit/Scripts/Systems/Mission_Options.lua
        -- sets it in flight, player aircraft only). Off: the cable hangs straight from the winch.
        { id = "AntiRotationFrame", control = "checkbox", label = _("Anti-rotation frame"), defValue = false, arg = 1000 },
        { id = "NetCrewControlPriority", control = "comboList", label = _("Aircraft Control Priority"), playerOnly = true,
            values = {
                { id = 0, dispName = _("Pilot") },
                { id = 1, dispName = _("Copilot") },
                { id = 2, dispName = _("Aft Pilot") },
                { id = -1, dispName = _("Ask Always") },
                { id = -2, dispName = _("Equally Responsible") },
            },
            defValue = 0,
            wCtrl = 150,
        },
    },
    -- Seat 1 sends these to the other players: rotor, doors, anti-rotation frame, lights (Cockpit/Scripts/Systems/
    -- Lights.lua), lamp steering.
    net_animation = { 37, 447, 38, 600, 1000, 190, 191, 192, 200, 202, 83, 208, 209, 1010, 1011, 1012 },

    -- AI lights: DCS sets these EDM light arguments by flight phase (player: Cockpit/Scripts/Systems/Lights.lua).
    -- Keys are the WOLALIGHT_* categories (Scripts/Aircrafts/_Common/Lights.lua).
    lights_data = {
        typename = "collection",
        lights = {
            [1] = lights({ arg_light(83, 1.5, 0.06, 0.25) }),                       -- WOLALIGHT_STROBES: white, boom
            [2] = lights({ arg_light(208) }),                                       -- WOLALIGHT_LANDING_LIGHTS
            [3] = lights({ arg_light(190), arg_light(191), arg_light(192) }),       -- WOLALIGHT_NAVLIGHTS: red, green, white
            [7] = lights({ arg_light(200, 1.2, 0.15, 0), arg_light(202, 1.2, 0.15, 0.5) }), -- WOLALIGHT_BEACONS: red, top/bottom
        },
    },

    -- Procedural main rotor: DCS draws S64_rotor_blade.fbx on the hub's BLADE_1..6 connectors, turns the
    -- hub on its arg 40 and sets arg 447 = 1 on the aircraft, which hides the model's own main rotor.
    -- The hub EDM is in mast axes; pitch tilts it forward with the mast (3.0 deg; sign to verify).
    -- FBX material name = texture name (S64_mainrotor, S64_tailrotor). Tail rotor: DCS draws only the
    -- blades (the model's tail hub keeps turning on arg 37); the blade FBX spins about its +X, and yaw 90
    -- turns that axis to the left. S-64: clockwise seen from the left, top blade aft, 850 RPM.
    rotor_animation = {
        tail_rotor = {
            blades_count = 4,
            modelBlade_FBX = "/models/S64_tail_rotor_blade.fbx",
            rotor_direction = -1, -- untested: flip if the blur turns top blade forward
            rotor_locations = { { pos = tail_hub, yaw = math.rad(90) } },
        },
        rotor_locations = { { pos = rotor_hub, pitch = -0.052 } },
        rotor_models = {
            {
                modelRotorHub_EDM = "S64_rotor_hub",
                modelRotorHubLod_FBX = "/models/S64_rotor_hub_lod.fbx",
                boundRotorHub_FBX = "/models/S64_rotor_hub_bound.fbx",
                boundBlade_FBX = "/models/S64_rotor_blade_bound.fbx",
                modelBlade_FBX = { "/models/S64_rotor_blade.fbx" },
            },
        },
    },

    -- Radio menu needs a radio (cockpit devices, comm.lua).
    HumanRadio = {
        frequency = 262.0,
        editable = true,
        minFrequency = 225.0,
        maxFrequency = 399.975,
        modulation = MODULATION_AM,
    },
    -- Sling load: the rope starts at the hoist outlet under the winch (EDM connector CARGO_HOOK) and hangs
    -- through the ring of the anti-rotation frame when that is fitted. External load up to 20,000 lb.
    helicopter_hook_pos = { 2.522, -1.1, 0.015 },
    h_max_gear_hook = 3.3,
    cargo_max_weight = 9070,
    cargo_radius_in_menu = 2000,

    singleInFlight = true,
    detection_range_max = 0,
    radar_can_see_ground = false,
    CanopyGeometry = makeAirplaneCanopyGeometry(LOOK_GOOD, LOOK_GOOD, LOOK_AVERAGE),
    Sensors = {},
    Pylons = {},
    EPLRS = false,
    Tasks = { aircraft_task(Transport) },
    DefaultTask = aircraft_task(Transport),
    -- One cell per collision shell and line in S64_Skycrane.edm (names are Damage.lua cells).
    Damage = verbose_to_dmg_properties({
        COCKPIT = { critical_damage = 5 },
        MAIN = { critical_damage = 10 },
        TAIL = { critical_damage = 6 },
        GEAR_L = { critical_damage = 4 },
        GEAR_R = { critical_damage = 4 },
        ROTOR = { critical_damage = 5 },
        TAIL_ROTOR = { critical_damage = 3 },
        WHEEL_F = { critical_damage = 2 },
        WHEEL_L = { critical_damage = 2 },
        WHEEL_R = { critical_damage = 2 },
        NOSE_LEFT_SIDE = { critical_damage = 5 },
        NOSE_RIGHT_SIDE = { critical_damage = 5 },
        CABIN_LEFT_SIDE = { critical_damage = 5 },
        CABIN_RIGHT_SIDE = { critical_damage = 5 },
        FUSELAGE_LEFT_SIDE = { critical_damage = 6 },
        FUSELAGE_RIGHT_SIDE = { critical_damage = 6 },
        FUSELAGE_TOP = { critical_damage = 6 },
        TAIL_BOTTOM = { critical_damage = 4 },
        TAIL_TOP = { critical_damage = 4 },
    }),
    DamageParts = {},
})
