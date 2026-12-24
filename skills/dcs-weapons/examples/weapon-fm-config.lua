-- Structural FM/actuator samples for dcs-weapons; no weapon or loadout is registered.
-- Fields: ../references/stubs/weapons.lua
-- Tuning relationships, limitations and ModelData slots: ../references/missile-flight-model.md

-- Classic named FM: scalar inertia, five-slot drag curve, and normal-force terms.
---@type WeaponClassicFM
WEAPON_FM_EXAMPLE_CLASSIC = {
    mass = 100.0,
    caliber = 0.18,
    L = 2.5,
    I = 50.0,
    cx_coeff = { 1.0, 0.4, 0.4, 0.3, 1.2 },
    Sw = 0.10,
    dCydA = { 0.07, 0.035 },
    A = 0.5,
    maxAoa = math.rad(20),
    finsTau = 0.05,
}

-- Extended-fin FM: three-axis inertia and equal-length Mach-indexed coefficient arrays.
---@type WeaponExtendedFinsFM
WEAPON_FM_EXAMPLE_EXTENDED_FINS = {
    mass = 100.0,
    caliber = 0.18,
    S = math.pi * 0.18 * 0.18 / 4,
    L = 0.18,
    Ix = 1.0,
    Iy = 50.0,
    Iz = 50.0,

    tail_first = 0,
    fins_part_val = 0,
    rotated_fins_inp = 0,
    delta_max = math.rad(20),
    draw_fins_conv = { math.rad(90), 1, 1 },

    Mxd = 5.0,
    Mxw = -15.0,

    -- Three samples at Mach 0, 1, and 2. All coefficient arrays must use the
    -- same sample count and implicit Mach spacing.
    table_scale = 1.0,
    table_degree_values = 1,
    Cx0 = { 0.5, 0.8, 0.6 },
    CxB = { 0.02, 0.12, 0.08 },
    K1 = { 0.004, 0.005, 0.003 },
    K2 = { -0.004, -0.005, -0.003 },
    Cya = { 0.35, 0.40, 0.48 },
    Cza = { 0.35, 0.40, 0.48 },
    Mya = { -1.3, -1.8, -0.7 },
    Mza = { -1.3, -1.8, -0.7 },
    Myw = { -16.0, -19.0, -14.0 },
    Mzw = { -16.0, -19.0, -14.0 },
    A1trim = { 24.0, 23.0, 32.0 },
    A2trim = { 24.0, 23.0, 32.0 },

    model_roll = math.rad(45),
    fins_stall = 1,
}

-- Closed-loop position actuator: example rate/angle limits, not recommended tuning values.
---@type WeaponElectromechanicalActuator
WEAPON_FM_EXAMPLE_ACTUATOR = {
    Tf = 0.005,
    D = 250.0,
    T1 = 0.002,
    T2 = 0.006,
    max_omega = math.rad(400),
    max_delta = math.rad(20),
    fin_stall = 1,
    sim_count = 4,
}
