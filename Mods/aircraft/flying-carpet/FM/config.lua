-- Flying Carpet EFM selection and configuration (bin/flying_carpet_efm.dll).
-- Mass and gear follow the Debug Mod rig; values are placeholders, not tuned.
-- The EDM wheel lines run from the ground contact (Z=0) to the body mount (Z=0.35).
-- Set max_length to line length minus wheel radius, and min_length to max_length
-- minus travel.
local line_length = 0.35
local travel = 0.1

local function contact(name, amortizer_arg, wheel_arg, radius, spring, preload, yaw)
    local max_length = line_length - radius
    local min_length = max_length - travel
    return {
        collision_shell_name = name,
        arg_amortizer = amortizer_arg,
        arg_wheel_rotation = wheel_arg,
        -- Own Damage cell per wheel and that cell's draw argument (flying-carpet.lua Damage [83]/[84]/[85]).
        damage_element = ({ WHEEL_F = 83, WHEEL_L = 84, WHEEL_R = 85 })[name],
        arg_wheel_damage = ({ WHEEL_F = 134, WHEEL_L = 136, WHEEL_R = 135 })[name],
        amortizer_min_length = min_length,
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        -- Near zero: the preload fades in over the first 10 mm of travel.
        amortizer_reduce_length = 0.01,
        amortizer_static_force = preload,
        amortizer_spring_force_factor = spring,
        amortizer_spring_force_factor_rate = 1,
        amortizer_direct_damper_force_factor = 45000,
        amortizer_back_damper_force_factor = 35000,
        allowable_hard_contact_length = 0.1,
        wheel_radius = radius,
        -- Wheel + tire mass per post (wheel_mass is not read).
        mass = 50,
        wheel_moment_of_inertia = 5,
        wheel_kz_factor = 0.3,
        wheel_static_friction_factor = 0.8,
        wheel_side_friction_factor = 0.7,
        wheel_roll_friction_factor = 0.05,
        wheel_glide_friction_factor = 0.55,
        wheel_brake_moment_max = 8000,
        self_attitude = false,
        yaw_limit = yaw,
    }
end

FLYING_CARPET_FM = {
    -- Provider plugin ID (declare_plugin) and its binary key (entry.lua binaries).
    [1] = "Flying Carpet by ops",
    [2] = "flying_carpet_efm",
    -- entry.lua sets config_path to this file's full path for ed_fm_configure.
    center_of_mass = { 0, 0.6, 0 },
    moment_of_inertia = { 38912, 254758, 223845, -705 },
    -- Preload slightly above each wheel's static load at M_nominal (27.9 t,
    -- COM at x = 0: nose 42 % = 114 kN, each main 29 % = 80 kN) keeps the
    -- aircraft near full extension, so the wheel lines stay at the surface
    -- (thin carrier deck plates); the springs take additional weight.
    suspension = {
        contact("WHEEL_F", 1, 101, 0.1, 1200000, 120000, 0.45),
        contact("WHEEL_L", 6, 102, 0.1, 900000, 85000, 0),
        contact("WHEEL_R", 4, 103, 0.1, 900000, 85000, 0),
    },
}
