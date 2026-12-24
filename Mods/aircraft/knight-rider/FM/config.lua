-- Four-wheel suspension of KITT. The wheel lines are in Shapes/Sources/build_kitt_collision.py, the travel and the
-- arguments in build_kitt_animations.py (SUSPENSION, ARGS); keep all three files equal.
-- A build prints the contact positions, the tire radius, the maximum strut length and the travel.
--
-- The car stands at its normal height when every spring is compressed by rest_compression. From the weight on
-- one wheel (load) and the spring stiffness:
--     preload = load - spring * rest_compression
-- After the spawn, the car stands a few millimetres lower in front and higher at the rear, because DCS first
-- applies the forces about 5 cm behind the wheels. Do not tune the springs to this.
local empty_mass, fuel_mass = 1600, 100  -- kg: M_empty and M_fuel_max in KITT.lua
local front_x, rear_x = 1.1768, -1.3882
local empty_front_share = 0.55  -- part of the weight on the front wheels, without fuel
local empty_x = rear_x + empty_front_share * (front_x - rear_x)
local fuel_x = -1.3882          -- m; same as fuel_tank in EFM/src/aircraft.cpp
-- With full fuel. With less fuel, the car stands a little higher, mainly at the rear.
local mass = empty_mass + fuel_mass
local front_share = ((empty_mass * empty_x + fuel_mass * fuel_x) / mass - rear_x) / (front_x - rear_x)
local rest_compression = 0.0803  -- m; the fully extended tires end this far below the model origin
local max_length = 0.3628        -- m; wheel line length minus tire radius
local radius = 0.3175

-- travel: the strut travel of the model (20 and 48 mm above the normal height). physics_travel: the travel of the
-- spring, longer, so bumps at speed do not hit the bump stop at once. DCS writes the physical strut position to the
-- physics argument (arguments.DCS.PHYSICS_STRUT_*); the EFM draws the model's strut argument from it, up to the
-- model's travel (strut_args in EFM/src/aircraft.cpp, with the same travels). The body floor stays above the ground
-- also at full physical compression.
local front = {
    load = mass * 9.81 * front_share / 2,
    spring = 40000, -- N/m; about 1.5 Hz with the mass on one wheel
    travel = 0.100,
    physics_travel = 0.180, -- m; 100 mm above the normal height
    side_friction = 1.2,
}
local rear = {
    load = mass * 9.81 * (1 - front_share) / 2,
    spring = 34000,
    travel = 0.128,
    physics_travel = 0.200, -- m; 120 mm above the normal height
    side_friction = 1.3, -- a little more than the front: the tail stays behind in a fast turn
}

local function contact(name, cell, args, axle, yaw_limit)
    local min_length = max_length - axle.physics_travel
    -- Bump stop: a stiff second spring for the last 8 mm of the travel. It started 5 mm above the rest height
    -- before, so the car rode on it and every small bump on a road went through hard.
    local bump_start = min_length + 0.008
    return {
        collision_shell_name = name,
        damage_element = cell, -- own cell per wheel (Damage in KITT.lua)
        -- arg_wheel_damage stays at its default (134 + post, not used in the model): with -1, DCS crashes
        -- when the mission ends.
        arg_post = -1,         -- no retractable gear
        arg_amortizer = args.strut,
        arg_wheel_rotation = args.spin,
        arg_wheel_yaw = args.steer or -1,
        amortizer_min_length = min_length,
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        amortizer_reduce_length = 0.01, -- fades in within the first 10 mm, far below the rest compression
        amortizer_static_force = axle.load - axle.spring * rest_compression,
        amortizer_spring_force_factor = axle.spring,
        amortizer_spring_force_factor_rate = 1,
        -- N*s/m. Moderate since physics_travel: DCS wheels have no mass, so a strong rebound damper cancels the
        -- spring while the body rises and the wheel carries nothing (9000/12000: the front was without load more than
        -- half of the time above 50 m/s). Pitch and roll are also damped by the EFM (KITT_EFM_*_DAMPING).
        amortizer_direct_damper_force_factor = 4000,
        amortizer_back_damper_force_factor = 6000,
        amortizer_spring2_min_length = min_length,
        amortizer_spring2_max_length = bump_start,
        amortizer_spring2_basic_length = bump_start,
        amortizer_spring2_spring_force_factor = 200000,
        amortizer_spring2_spring_force_factor_rate = 1,
        allowable_hard_contact_length = 0.2,
        wheel_radius = radius,
        mass = 25, -- wheel and tire
        wheel_moment_of_inertia = 1.3,
        wheel_static_friction_factor = 1.0, -- rolling grip: braking and drive (STATIC_FRICTION in EFM/src/fm/chassis.cpp)
        wheel_side_friction_factor = axle.side_friction, -- sports tires; was 0.85 (the car turned like a truck)
        wheel_roll_friction_factor = 0.015,
        -- Locked tire: DCS wheels lock earlier than static friction x load (with the EFM's ABS at 0.9 of it, both
        -- axles braked with 0.73 x load at 0.7), so this decides the braking
        wheel_glide_friction_factor = 0.95,
        wheel_brake_moment_max = 2000,
        -- Overspeed damage of the tires (DCS default 77 m/s, 172 mph, for aircraft tires): above KITT's 300 mph
        wheel_damage_speedX = 160,     -- m/s, 358 mph
        wheel_damage_delta_speedX = 40,
        self_attitude = false,
        yaw_limit = yaw_limit,
    }
end

local steering = math.rad(35) -- STEER_ANGLE in build_kitt_animations.py

KITT_FM = {
    -- Own EFM (EFM/): plugin id and name in binaries, both from entry.lua. entry.lua sets config_path.
    [1] = "Knight Rider by ops",
    [2] = "kitt_efm",

    -- DCS body axes: x forward, y up, z right. Without fuel: the EFM adds it.
    center_of_mass = { empty_x, 0.50, 0 },
    -- Roll, yaw, pitch (kg*m^2), typical for a car of this size
    moment_of_inertia = { 600, 2900, 2600, 0 },

    -- Body contact damage: a body contact damages its cell with clamp01((F - force_damage) / (force_max -
    -- force_damage)). The defaults scale with M_nominal (about 57 kN and 113 kN for KITT), so a hard landing on one
    -- corner damaged it. These values in newtons are never reached; the contact forces stay as they are.
    -- force_max must stay above force_damage.
    rigid_body_default_force_damage = 1e9,
    rigid_body_default_force_max = 2e9,

    -- Post order: front left, front right, rear left, rear right. strut: the physics argument (964-967); the EFM
    -- draws the model's struts 1, 351, 6, 4.
    suspension = {
        contact("WHEEL_FL", 173, { strut = 964, spin = 101, steer = 2 }, front, steering),
        contact("WHEEL_FR", 174, { strut = 965, spin = 102, steer = 350 }, front, steering),
        contact("WHEEL_L", 84, { strut = 966, spin = 103 }, rear, 0),
        contact("WHEEL_R", 85, { strut = 967, spin = 104 }, rear, 0),
    },
}
