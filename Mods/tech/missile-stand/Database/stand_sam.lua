-- Radar command-guided SAM of the missile stand (ModelData only: no scheme, class_name or fm).
-- Flight, guidance and launch data are donor values of the stock 9M33 (Osa) in
-- $DCS_GAME_ROOT/CoreMods/tech/TechWeaponPack/Database/Weapons/osa_tor_family.lua.
-- Own here: name, ID, model and warhead table.
-- Fields: $OPSDCS_ROOT/skills/dcs-weapons/references/stubs/weapons.lua
-- ModelData slots: $OPSDCS_ROOT/skills/dcs-weapons/references/missile-flight-model.md
local shape = "missile_stand_sam"

OPS_STAND_SAM = {
    category = CAT_MISSILES,
    name = "OPS_STAND_SAM",
    user_name = _("Missile Stand SAM"),
    display_name_short = _("Stand SAM"),
    model = shape, -- Shapes/missile_stand_sam.edm
    mass = 126.3,
    wsTypeOfWeapon = { wsType_Weapon, wsType_Missile, wsType_SA_Missile, WSTYPE_PLACEHOLDER },
    shape_table_data = { {
        name = shape, file = shape, username = "Missile Stand SAM",
        index = WSTYPE_PLACEHOLDER, life = 1, fire = { 0, 1 },
    } },

    Escort = 3,    -- tracked from the ground
    Head_Type = 6, -- donor value; guidance is CLOS_guidance below
    sigma = { 20, 20, 20 },
    M = 126.3,
    H_max = 5000,
    H_min = 25,
    Diam = 210,
    Cx_pil = 2,
    D_max = 10300,
    D_min = 1500,
    Range_max = 10300,
    Head_Form = 1,
    Life_Time = 28,
    Nr_max = 14,
    v_min = 170,
    v_mid = 400,
    Mach_max = 2.1,
    t_b = 0,
    t_acc = 4,
    t_marsh = 11,
    H_min_t = 10,
    Fi_start = 3.14152,
    Fi_rak = 3.14152,
    Fi_excort = 1.0,
    Fi_search = 99.9,
    OmViz_max = 99.9,
    exhaust = { 1, 1, 1, 1 },
    X_back = -1.6, -- tail of missile_stand_sam.edm
    Y_back = 0,
    Z_back = 0,
    Reflection = 0.08,
    KillDistance = 15,
    SeekerGen = 2,
    ccm_k0 = 1.0,
    warhead = simple_aa_warhead(15), -- new table, not a shared predefined warhead

    CLOS_guidance = 1, -- command to line of sight
    CLOS_noise = 4e-4,
    supersonic_A_coef_skew = 0.25,
    nozzle_exit_area = 0.0113,

    ModelData = {
        58,                                         -- number of values that follow
        0.2,                                        -- 1 characteristic area
        0.044, 0.110, 0.008, -5.6, 0.008,           -- 2-6 Cx curve
        0.25,                                       -- 7 polar coefficient
        2.2, 0.8, 1.2,                              -- 8-10 Cy curve
        math.rad(15),                               -- 11 maximum trimmed angle of attack
        0,                                          -- 12 gas vanes
        0, 0, 4.0, 10.8, 0, 0, 0,                   -- 13-19 stage times, s
        0, 0, 7.2, 2.45, 0, 0, 0,                   -- 20-26 fuel flow per stage, kg/s
        0, 0, 17500, 5150, 0, 0, 0,                 -- 27-33 thrust per stage, N
        27, 26, 0, 1.0,                             -- 34-37 self-destruct, power, self-destruct altitude, control delay
        1e6, 1e6, 0,                                -- 38-40 loft (off)
        200, 0,                                     -- 41-42 fuze arming acceleration, ejection speed
        6.0, 2.2, 1.0,                              -- 43-45 autopilot
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,      -- 46-58 launch range data for aircraft sights
    },
}

declare_weapon(OPS_STAND_SAM)
