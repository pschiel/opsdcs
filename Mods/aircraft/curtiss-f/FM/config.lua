-- Player EFM (bin/curtiss_f_efm.dll): mass properties and the three hull contacts. The boat has no wheels: the
-- contacts stand in for a beaching cradle. Contact names are the EDM collision lines (WHEEL_F under the forebody,
-- WHEEL_L/WHEEL_R behind the centre of mass, 0.45 m out to each side), each 1.0 m long, ending CONTACT_DROP (0.10 m)
-- below the lowest keel point (build_curtiss_f.py GEAR_*). Layout after KITT (Mods/aircraft/knight-rider/FM/config.lua):
--   - long spring travel with a stiff bump stop only over the last few mm, so a hard touchdown (also on water,
--     where DCS takes the surface as ground) does not bottom the struts out;
--   - the struts rest compressed by rest_compression on land, which puts the keel at the ground:
--         preload = load - spring * rest_compression
--   - body contacts do not damage the cells (rigid_body_default_force_*).
-- The EFM can switch the lines off (raised out of reach, EDM arg 1020; FM/tuning.lua collision.gear).
local empty_mass = 844               -- kg, M_empty in curtiss-f.lua (the EFM does not add the fuel to the mass)
local weight = empty_mass * 9.81
local line_length = 1.0              -- WHEEL_LINE_UP
local radius = 0.1
local max_length = line_length - radius
local rest_compression = 0.10        -- CONTACT_DROP
local travel = 0.6                   -- m of spring travel
local bump = 0.02                    -- m: bump stop over the last part of the travel
-- Loads: centre of mass 2.30 m behind the front contact and 2.20 m ahead of the rear ones (build_curtiss_f.py).
local front_x, rear_x = 2.30, -2.20
local front_share = -rear_x / (front_x - rear_x)
local front_load = weight * front_share
local main_load = weight * (1 - front_share) / 2

local function contact(name, load, spring, amortizer_arg, wheel_arg, damage_arg, steering)
    local min_length = max_length - travel
    local bump_start = min_length + bump
    return {
        collision_shell_name = name,
        damage_element = ({ WHEEL_F = 83, WHEEL_L = 84, WHEEL_R = 85 })[name], -- Damage.lua wheel cells
        arg_amortizer = amortizer_arg,
        arg_wheel_rotation = wheel_arg,
        arg_wheel_damage = damage_arg,
        amortizer_min_length = min_length,
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        amortizer_reduce_length = 0.01,
        amortizer_static_force = math.max(0, load - spring * rest_compression),
        amortizer_spring_force_factor = spring,
        amortizer_spring_force_factor_rate = 1,
        amortizer_direct_damper_force_factor = 3000,
        amortizer_back_damper_force_factor = 2000,
        amortizer_spring2_min_length = min_length,
        amortizer_spring2_max_length = bump_start,
        amortizer_spring2_basic_length = bump_start,
        amortizer_spring2_spring_force_factor = 200000,
        amortizer_spring2_spring_force_factor_rate = 1,
        allowable_hard_contact_length = 0.3,
        wheel_radius = radius,
        mass = 20,
        wheel_moment_of_inertia = 0.5,
        wheel_kz_factor = 0.3,
        wheel_static_friction_factor = 0.75,
        wheel_side_friction_factor = 0.7,
        wheel_roll_friction_factor = 0.05,
        wheel_glide_friction_factor = 0.5,
        wheel_brake_moment_max = 600,
        self_attitude = false,
        yaw_limit = steering,
    }
end

return {
    [1] = "Curtiss Model F by ops",
    [2] = "curtiss_f_efm",
    center_of_mass = { 0, 0, 0 },                 -- the model origin is the estimated centre of mass
    moment_of_inertia = { 3500, 5000, 2500, 0 },  -- roll, yaw, pitch (kg m^2): guesses for 1.1 t, 13.75 m span
    -- Body contacts damage their cell from these forces (N): never, so a hard hull contact (also on water) costs
    -- no life. force_max must stay above force_damage.
    rigid_body_default_force_damage = 1e9,
    rigid_body_default_force_max = 2e9,
    suspension = {
        -- spring (N/m): the rest load at about half the travel would be soft; these carry the load at
        -- rest_compression with a small preload and stay soft on the way down the travel.
        contact("WHEEL_F", front_load, 20000, 1, 101, 134, 0.35),
        contact("WHEEL_L", main_load, 20000, 6, 102, 135, 0),
        contact("WHEEL_R", main_load, 20000, 4, 103, 136, 0),
    },
}
