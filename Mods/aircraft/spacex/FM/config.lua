-- Physical player contacts; the aircraft descriptor handles initial stance.
local function post(name)
    local max_length = 1.5 - 0.15 -- collision line from ground to 1.5 m, minus wheel radius
    return {
        collision_shell_name = name,
        amortizer_min_length = max_length - 1.0, -- 1 m stroke for landings
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        amortizer_reduce_length = 0.001,
        amortizer_static_force = 0,
        -- Tipping stiffness k*(4.2^2 + 2*2.1^2) must exceed m*g*h_cg
        -- (4995 t * 9.81 * 46.1 m = 2.26e9 Nm/rad with Ship 25): k > 8.5e7; 6e8 leaves a 7x margin.
        amortizer_spring_force_factor = 600000000,
        amortizer_spring_force_factor_rate = 1,
        -- Damping near critical for the ~330 t landing booster (3 posts:
        -- 2*sqrt(3*6e8*3.3e5)/3 ~ 1.6e7 each); damping does not affect the
        -- standing stack's tipping stability, the spring does.
        amortizer_direct_damper_force_factor = 15000000,
        amortizer_back_damper_force_factor = 12000000,
        allowable_hard_contact_length = 0.3, -- extra travel before strut damage
        wheel_radius = 0.15,
        -- Wheel + tire mass per post (wheel_mass is not read).
        mass = 1000,
        wheel_moment_of_inertia = 100,
        wheel_kz_factor = 0.3,
        -- Landing legs, not wheels: high friction, permanently braked (EFM).
        wheel_static_friction_factor = 1.0,
        wheel_side_friction_factor = 1.0,
        wheel_roll_friction_factor = 0.3,
        wheel_glide_friction_factor = 0.9,
        wheel_brake_moment_max = 100000000,
        self_attitude = false,
        yaw_limit = 0,
    }
end

SUPERHEAVY_FM = {
    [1] = "SpaceX by ops",
    [2] = "superheavy_efm",
    -- Body y from the model origin, 18 m above the engine exits: 31 m above the exits.
    center_of_mass = { 0, 31 - 18, 0 },
    -- Empty booster only (275 t, 70 m, r 4.5 m): Ix = Iz = m*L^2/12, Iy = m*r^2/2.
    -- DCS adds the ship store's empty mass; the EFM adds internal and external fuel
    -- as point masses through ed_fm_change_mass.
    moment_of_inertia = { 110000000, 2800000, 110000000, 0 },
    suspension = {
        post("WHEEL_F"),
        post("WHEEL_L"),
        post("WHEEL_R"),
        -- Catch pins (test): posts 3 and 4 rest on the tower arm shells (Mechazilla ARM_L / ARM_R).
        post("PIN_L"),
        post("PIN_R"),
    },
}
