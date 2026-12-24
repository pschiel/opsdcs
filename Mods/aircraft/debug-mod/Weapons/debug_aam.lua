-- Custom IR air-to-air missile with its own loadout, used by DebugMod-Weapons (variants.lua).
-- ModelData only: no scheme, class_name or fm. Flight, seeker and launch data are donor values of
-- the stock AIM-9M in $DCS_GAME_ROOT/CoreMods/aircraft/AircraftWeaponPack/aim9_family.lua.
-- Own here: name, ID, shape record, warhead table, CLSID.
-- Fields: $OPSDCS_ROOT/skills/dcs-weapons/references/stubs/weapons.lua
-- ModelData slots: $OPSDCS_ROOT/skills/dcs-weapons/references/missile-flight-model.md
local shape = "DebugMod_AAM"
local mass = 85.73

local missile = {
    category = CAT_AIR_TO_AIR,
    name = "DebugMod_AAM",
    user_name = _("Debug Mod AAM"),
    display_name_short = _("Debug AAM"),
    model = "aim-9", -- stock EDM
    mass = mass,
    wsTypeOfWeapon = { wsType_Weapon, wsType_Missile, wsType_AA_Missile, WSTYPE_PLACEHOLDER },
    shape_table_data = { {
        name = shape, file = "aim-9", username = "Debug Mod AAM",
        index = WSTYPE_PLACEHOLDER, life = 1, fire = { 0, 1 },
    } },

    Escort = 0,
    Head_Type = 1, -- IR
    sigma = { 3, 3, 3 },
    M = mass,
    H_max = 18000,
    H_min = -1,
    Diam = 127,
    Cx_pil = 2.58, -- drag index; the loadout uses index / 4096
    D_max = 7000,
    D_min = 300,
    Range_max = 14000,
    Head_Form = 0,
    Life_Time = 60,
    Nr_max = 40,
    v_min = 140,
    v_mid = 350,
    Mach_max = 2.7,
    t_b = 0,
    t_acc = 5,
    t_marsh = 0,
    H_min_t = 1,
    Fi_start = 0.3,
    Fi_rak = 3.14152,
    Fi_excort = 0.79,
    Fi_search = 0.031,
    OmViz_max = 0.611,
    exhaust = { 0.7, 0.7, 0.7, 0.3 },
    X_back = -1.5,
    Y_back = 0,
    Z_back = 0,
    Reflection = 0.03,
    KillDistance = 8,
    SeekerGen = 3,
    SeekerSensivityDistance = 20000,
    SeekerCooled = true,
    ccm_k0 = 0.5,
    warhead = enhanced_a2a_warhead(4.5, 127), -- new table, not a shared predefined warhead
    supersonic_A_coef_skew = 0.25,
    nozzle_exit_area = 0.0068,

    ModelData = {
        58,                                         -- number of values that follow
        0.35,                                       -- 1 characteristic area
        0.049, 0.082, 0.010, 0.001, 0.550,          -- 2-6 Cx curve
        0.8,                                        -- 7 polar coefficient
        2.5, 0.8, 1.2,                              -- 8-10 Cy curve
        0.13,                                       -- 11 maximum trimmed angle of attack
        0,                                          -- 12 gas vanes
        -1, -1, 5.2, 0, 0, 0, 1e9,                  -- 13-19 stage times, s
        0, 0, 5.27, 0, 0, 0, 0,                     -- 20-26 fuel flow per stage, kg/s
        0, 0, 11890, 0, 0, 0, 0,                    -- 27-33 thrust per stage, N
        1e9, 60, 0, 0.4,                            -- 34-37 self-destruct, power, self-destruct altitude, control delay
        1e9, 1e9, 0,                                -- 38-40 loft (off)
        30, 0,                                      -- 41-42 fuze arming acceleration, ejection speed
        1.19, 1.0, 2.0,                             -- 43-45 autopilot
        9, -13, -2.1,                               -- 46-48 range changes with speeds and altitude
        15500, 5500, 27000, 10000, 10500, 3500,     -- 49-54 ranges at 5, 10 and 1 km (head-on, tail)
        2500, 0.55, -0.01, 0.5,                     -- 55-58 launch zone shape
    },
}
declare_weapon(missile)

declare_loadout({
    category = CAT_AIR_TO_AIR,
    CLSID = "{DEBUGMOD_AAM}",
    Picture = "us_AIM-9L.png", -- stock payload picture
    displayName = _("Debug Mod AAM"),
    attribute = missile.wsTypeOfWeapon, -- single store: links the loadout to the missile
    Count = 1,
    Cx_pil = missile.Cx_pil / 4096,
    Weight = mass,
    Elements = { { ShapeName = "aim-9" } },
})
