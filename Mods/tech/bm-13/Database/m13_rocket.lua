-- One unguided 132 mm M-13 rocket, consumed by bm_13.lua's LN.PL.
-- entry.lua loads this definition first so OPS_M13_HE.wsTypeOfWeapon exists.
-- Flight-model coefficient arrays and wind/rail switches start from the
-- PHL-11/Grad nurs-standard donor; they are tuning inputs, not measured
-- historical M-13 aerodynamic coefficients.
local m13_warhead = {
    mass = 21.3, -- kg, warhead mass within the 42.36 kg complete rocket
    caliber = 132, -- mm in this warhead table (FM caliber below is metres)
    expl_mass = 4.9, -- kg of explosive filler, not the whole warhead
    piercing_mass = 21.3, -- kg assigned to the impact/penetration calculation
    -- Neutral donor damage factors; their positional slots are not reinterpreted here.
    other_factors = {1.0, 1.0, 1.0},
    concrete_factors = {1.0, 1.0, 1.0},
    concrete_obj_factor = 1.0,
    obj_factors = {1.0, 1.0},
    cumulative_factor = 0, -- no shaped-charge effect
    cumulative_thickness = 0, -- no shaped-charge penetration
}

OPS_M13_HE = {
    category = CAT_ROCKETS, -- database weapon category, not an aircraft loadout
    name = "OPS_M13_HE", -- internal weapon name, used in shot events
    user_name = _("M-13 132 mm HE"),
    display_name_short = _("M-13 HE"),
    scheme = "nurs-standard", -- unguided rocket flight/propulsion scheme
    class_name = "wAmmunitionNURS", -- DCS unguided-rocket simulation class
    model = "m_13", -- Shapes/m_13.edm, built by Sources/build_bm13.py
    mass = 42.36, -- kg including 7.1 kg propellant and the 21.3 kg warhead
    wsTypeOfWeapon = {wsType_Weapon, wsType_NURS, wsType_Rocket, WSTYPE_PLACEHOLDER}, -- LN ammunition ID
    shape_table_data = {{
        name = "m_13", -- shape database key
        file = "m_13", -- EDM filename without the .edm extension
        life = 1, -- shape-table durability entry, not rocket flight time
        fire = {0, 1}, -- donor shape-table fire-effect values
        username = _("M-13 132 mm HE"),
        index = WSTYPE_PLACEHOLDER, -- DCS assigns the concrete registered type ID
    }},
    warhead = m13_warhead, -- direct-hit/ground-impact damage parameters
    warhead_air = m13_warhead, -- reuse the same HE damage data for air detonation
    properties = {dist_min = 800, dist_max = 8500}, -- m, weapon envelope also set on the LN
    fm = {
        mass = 42.36, -- kg, repeat complete mass for the NURS flight model
        caliber = 0.132, -- m, body diameter; Blender mesh is 132 mm across
        L = 1.465, -- m, Blender tail X=0 to nose X=1.465 (+X forward)
        I = 42.36 * 1.465 * 1.465 / 12, -- kg*m^2, uniform-rod transverse inertia approximation
        cx_coeff = {1, 0.66, 0.49, 0.2, 1.53}, -- donor axial-drag curve; keep slot order
        Ma = 0.50851, -- donor moment tuning; exact nurs-standard formula unverified
        Mw = 3.28844, -- donor angular-damping tuning; exact formula unverified
        freq = 7, -- donor flight-model tuning, not launcher salvo frequency
        wind_time = 1, -- donor wind-response time; preserve with its related fields
        wind_sigma = 3, -- donor wind-dispersion tuning; not a fin angle
        wind_sigma_z_coeff = 1, -- donor wind-axis scale factor; exact formula unverified
        rail_open = false, -- donor rail behavior switch; not an EDM guide-visibility control
        shapeName = "m_13", -- FM shape key, matching model/shape_table_data.file
    },
    engine = {
        boost_factor = 1, -- donor boost multiplier, neutral at 1
        boost_tail = 0, -- no separate boost tail stage
        boost_time = 0, -- s, no separate boost phase
        fuel_mass = 7.1, -- kg of propellant within the 42.36 kg rocket
        impulse = 200, -- donor motor impulse parameter; not the 70 m/s guide-exit speed
        work_time = 0.7, -- s of powered flight, M-13 reference burn duration
        work_tail = 1, -- donor motor tail parameter; exact interpretation unverified
        nozzle_position = {{0, 0, 0}}, -- rocket-local metres: Blender rear/tail is at X=0
        nozzle_orientationXYZ = {{0, 0, 0}}, -- unrotated nozzle axis relative to rocket model
        smoke_color = {0.7, 0.7, 0.7}, -- normalized RGB for motor smoke
        smoke_transparency = 0.5, -- motor-smoke transparency parameter from the donor
        tail_width = 0.2, -- smoke-tail width setting (not the 300 mm fin span)
    },
}

declare_weapon(OPS_M13_HE) -- register before bm_13.lua binds its wsTypeOfWeapon
