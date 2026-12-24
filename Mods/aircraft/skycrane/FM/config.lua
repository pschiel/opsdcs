-- Player EFM: mass properties and the three wheel contacts. Contact names are the EDM collision lines
-- (WHEEL_F nose, WHEEL_L/WHEEL_R mains), each from the tyre bottom up to WHEEL_LINE_UP (0.6 m) above the
-- axle; the struts measure from the line's top. Strokes match the EDM Actions: args 1 (nose, 0.08 m)
-- and 4/6 (mains, 0.25 m). Spring values are guesses for ~12 t, about 20 % of the weight on the nose.
local line_up = 0.6

local function contact(name, radius, travel, amortizer_arg, wheel_arg, spring, preload, steering)
    local max_length = line_up -- line top to the axle at full extension
    return {
        collision_shell_name = name,
        arg_amortizer = amortizer_arg,
        arg_wheel_rotation = wheel_arg,
        amortizer_min_length = max_length - travel,
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        amortizer_reduce_length = 0.01,
        amortizer_static_force = preload,
        amortizer_spring_force_factor = spring,
        amortizer_spring_force_factor_rate = 1,
        amortizer_direct_damper_force_factor = 60000,
        amortizer_back_damper_force_factor = 40000,
        allowable_hard_contact_length = 0.15,
        wheel_radius = radius,
        mass = 80, -- wheel + tyre per post
        wheel_moment_of_inertia = 8,
        wheel_kz_factor = 0.3,
        wheel_static_friction_factor = 0.85,
        wheel_side_friction_factor = 0.75,
        wheel_roll_friction_factor = 0.04,
        wheel_glide_friction_factor = 0.55,
        wheel_brake_moment_max = 9000,
        self_attitude = false,
        yaw_limit = steering,
    }
end

return {
    [1] = "Skycrane by ops",
    [2] = "skycrane_efm",
    center_of_mass = { 2.50, -0.5, 0 }, -- on the thrust line of the forward-tilted mast (behind the hub)
    moment_of_inertia = { 21500, 140000, 135000, 0 },
    suspension = {
        contact("WHEEL_F", 0.316, 0.08, 1, 101, 300000, 30000, 0.45),
        contact("WHEEL_L", 0.502, 0.25, 6, 102, 500000, 60000, 0),
        contact("WHEEL_R", 0.502, 0.25, 4, 103, 500000, 60000, 0),
    },
}
