-- Debug Mod's own debug_efm with a three-contact landing gear.
-- The EDM wheel lines swing with the legs; gear down, they run from the fully extended
-- tire bottom (Z=-0.04) to the body mount (Z=1.13). Set max_length to line length minus wheel
-- radius, and min_length to max_length minus travel. travel matches the EDM
-- strut Actions and the descriptor's reversal strokes (debug-mod.lua).
local line_length = 1.17
local travel = 0.35

local function contact(name, amortizer_arg, wheel_arg, radius, spring, preload, yaw)
    local max_length = line_length - radius
    local min_length = max_length - travel
    return {
        collision_shell_name = name,
        -- Damage cell of this wheel (debug-mod.lua Damage [83]/[84]/[85]). Without it every
        -- post shares one damage element, and damage to one wheel affects all three.
        damage_element = ({ WHEEL_F = 83, WHEEL_L = 84, WHEEL_R = 85 })[name],
        -- Same argument as the Damage cell's args; omitted, DCS writes 134 + post index
        -- every frame (F 134, L 135, R 136) and overwrites the crossed cells: L's 135 the right
        -- cell, R's 136 the left cell.
        arg_wheel_damage = ({ WHEEL_F = 134, WHEEL_L = 136, WHEEL_R = 135 })[name],
        arg_amortizer = amortizer_arg,
        arg_wheel_rotation = wheel_arg,
        amortizer_min_length = min_length,
        amortizer_max_length = max_length,
        amortizer_basic_length = max_length,
        -- Near zero: the preload fades in over the first 10 mm, and the struts rest within this ramp.
        amortizer_reduce_length = 0.01,
        amortizer_static_force = preload,
        amortizer_spring_force_factor = spring,
        amortizer_spring_force_factor_rate = 1,
        amortizer_direct_damper_force_factor = 45000,
        amortizer_back_damper_force_factor = 35000,
        -- Over-travel past min_length before the leg collapses: at 13.4 t the mains exceed
        -- 0.1 m from about 7 m/s sink. Hard-landing rig:
        -- Missions/QuickStart/Debug Mod - Caucasus - Idle Throttle Landing.miz
        -- (no input; start altitude 120 / 140 / 160 / 180 m gives 7.0 / 8.7 / 11.1 / 13.4 m/s sink).
        allowable_hard_contact_length = 0.1,
        wheel_radius = radius,
        -- Wheel + tire mass per post (wheel_mass is not read).
        mass = 50,
        wheel_moment_of_inertia = 5,
        wheel_kz_factor = 0.3,
        wheel_static_friction_factor = 0.8,
        wheel_side_friction_factor = 0.7,
        wheel_roll_friction_factor = 0.05,
        -- Braked main wheels skid, so glide friction x wheel load sets the braking force:
        -- 0.55 gave 11-15 kN per main wheel and 0.24 g at 13.4 t; 0.75 gives about 0.35 g.
        -- DCS anti-skid (EFM DEBUG_MOD_ANTI_SKID=1, anti_skid_installed) does not shorten the stop.
        wheel_glide_friction_factor = 0.75,
        -- 15000 N*m (DCS default): about 39 kN at the 0.38 m main wheel, above the grip limit.
        wheel_brake_moment_max = 15000,
        self_attitude = false,
        yaw_limit = yaw,
    }
end

-- Named global for entry.lua, as in official FM config.lua modules. The EFM
-- does not inherit this Lua state: DCS passes config_path to ed_fm_configure.
DEBUG_MOD_FM = {
    -- Provider plugin ID: exactly the declare_plugin(...) ID that owns the binary.
    -- DCS resolves [2] within this provider's binaries list; [2] is not a global DLL name.
    -- A donor plugin may be used instead, but this rig selects its own EFM.
    [1] = "Debug Mod by ops",
    -- Provider-local FM binary key: matches entry.lua binaries = { "debug_efm" }.
    -- Conventionally omit .dll; the installed file is bin/debug_efm.dll.
    [2] = "debug_efm",
    -- Optional old = <PlaneType> selects legacy/FC avionics, not the FM provider.
    -- Omitted here because Debug Mod uses its own cockpit.
    -- entry.lua sets config_path to this file's full path for ed_fm_configure.
    -- The box-plane body and gear are above a ground-level model origin.
    center_of_mass = { 0, 1.6, 0 },
    -- Placeholder mass distribution; tune to this rig after baseline tests.
    moment_of_inertia = { 38912, 254758, 223845, -705 },
    -- No built-in hypoxia: Debug Mod has no oxygen system (the view went nearly black at 9350 m).
    disable_built_in_oxygen_system = true,
    -- Static load: 13.4 t EFM mass gives nose 59.6 kN, each main 35.8 kN; at 19 t (M_nominal) about 84.6 / 50.9 kN.
    -- Preload alone carries these loads; the springs take additional weight.
    suspension = {
        -- Preload above each wheel's static load, also at 19 t, keeps the aircraft
        -- near full extension, so the wheel lines stay at the deck surface.
        contact("WHEEL_F", 1, 101, 0.587 / 2, 350000, 90000, 0.45),
        contact("WHEEL_L", 6, 102, 0.76 / 2, 250000, 60000, 0),
        contact("WHEEL_R", 4, 103, 0.76 / 2, 250000, 60000, 0),
    },
}
