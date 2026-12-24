/*
 * aircraft.cpp - Curtiss Model F flying boat: minimal placeholder FM, to fly and tune from.
 *
 * One lifting surface with a linear lift slope up to a soft stall, a parabolic drag polar, stability and
 * damping derivatives for the three axes, controls as moment coefficients, and a pusher propeller whose
 * thrust is power / speed (limited to the static thrust) on the propeller axis, above the centre of mass.
 * Engine on/off (Engines Start/Stop), throttle with idle. No water, no ground effect, no prop wash.
 * Gravity and the hull contacts (FM/config.lua) come from DCS.
 *
 * Numbers: Curtiss Model F 1917 (13.75 m span, 36 m^2, 1,116 kg gross, OXX-3 100 hp at 1,400 rpm,
 * 111 km/h max, ~72 km/h stall); derivatives are guesses, not tuned.
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <string>

namespace curtiss_f::aircraft
{
State state;

namespace
{
constexpr double pi = 3.14159265358979;

constexpr Vec3 add(const Vec3& a, const Vec3& b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
constexpr Vec3 sub(const Vec3& a, const Vec3& b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
constexpr Vec3 cross(const Vec3& a, const Vec3& b)
{
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}

// Geometry (DCS body axes from the model origin = centre of mass estimate; build_curtiss_f.py ORIGIN)
constexpr double wing_area = 36.0;   // m^2
constexpr double span = 13.75;       // m
constexpr double chord = 1.52;       // m
constexpr Vec3 prop_pos = {-1.077, 0.879, 0.0}; // propeller hub (EDM)

// Aerodynamics
constexpr double cl0 = 0.35;         // lift at zero body AoA (6 deg wing incidence)
constexpr double cl_alpha = 4.5;     // per rad (biplane, low aspect ratio)
constexpr double cl_max = 1.25;      // ~72 km/h at gross weight
constexpr double cd0 = 0.058;        // hull, struts and wires: ~111 km/h with 52 kW at the propeller
constexpr double k_induced = 0.08;   // 1 / (pi e AR)
constexpr double cy_beta = -0.4;     // side force per rad of sideslip
// Moments: pitch (+ = nose up), roll (+ = right wing down), yaw (+ = nose left), DCS body axes.
constexpr double cm0 = 0.02;
constexpr double cm_alpha = -0.9;    // per rad
constexpr double cm_q = -12.0;       // per rad of q * chord / (2 V)
constexpr double cm_elevator = 0.9;  // at full stick (stick back = nose up)
constexpr double cl_beta = -0.06;    // dihedral effect per rad of sideslip
constexpr double cl_p = -0.5;        // roll damping per rad of p * span / (2 V)
constexpr double cl_aileron = 0.08;  // at full stick
constexpr double cn_beta = 0.06;     // weathervane per rad of sideslip
constexpr double cn_r = -0.12;       // yaw damping per rad of r * span / (2 V)
constexpr double cn_rudder = 0.05;   // at full pedal
constexpr double cn_aileron = 0.01;  // adverse yaw at full roll stick

// Engine and propeller: Curtiss OXX-3, 100 hp (74.6 kW) at 1,400 rpm, idle ~350-450 rpm.
constexpr double power_max = 74600.0;    // W
constexpr double prop_efficiency = 0.7;
constexpr double static_thrust = 2200.0; // N
constexpr double nominal_fan_rpm = 1400.0; // curtiss-f.lua SFM_Data.engine.Nominal_Fan_RPM
constexpr double blur_threshold = 66.7;    // DCS draws the blur disc from arg 475 > ~66.6 (6.974 rad/s)

// Live tuning (FM/tuning.lua, CURTISS_TUNE; re-read when the file changes). Defaults if missing.
// Start (Engines Start): the propeller is cranked up to crank_rpm for crank_s, then the cold engine catches and
// runs up to idle with catch_s; Engine Stop: the propeller runs down with spool_down_s.
struct Tune
{
    double idle_rpm = 350.0, max_rpm = 1400.0;
    double crank_rpm = 40.0, crank_s = 5.0, catch_s = 8.0;
    double spool_up_s = 4.0, spool_down_s = 6.0;
    double blur_rpm = 500.0;                   // real rpm where DCS's blur disc replaces the model blades
    double gain_idle = 0.4, gain_full = 1.0;   // ED_FM_ENGINE_1_GAIN (sound, stack fire)
    double gain_crank = 0.2;                   // ... while cranking
    // Water (ed_fm_set_surface type in water_types; -1 = unused slot)
    double water_enabled = 1.0;
    double water_types[3] = {1.0, 7.0, -1.0}; // measured: 1 sea, 7 lake
    double buoyancy = 1.0;          // scale of rho g A depth per hull point
    double heave_damping = 1500.0;  // N per m/s per m^2 of point area, against the point's vertical speed
    double drag_lin = 150.0;        // N per m/s per m^3 immersed, forward
    double drag_quad = 11.0;        // N per (m/s)^2 per m^3 immersed, forward
    double drag_side = 15.0;        // sideways drag = forward drag x this
    double drag_idle = 3.0;         // forward drag x this at idle power, x 1 at full power, once the gear lines are up
                                    // on water (brakes the slow run-out; touchdown and take-off at full power unaffected)
    double runout_brake = 120.0;    // N per m/s of forward speed at idle while the run-out is on the gear lines (at the CG,
                                    // independent of the immersed hull: brakes also while planing)
    double rudder_water = 400.0;    // N m of yaw per m/s of forward speed at full pedal, while floating
    double ride_height = -0.15;     // m: the hull floats this much higher (buoyancy measured from below the surface)
    double planing = 8.0;           // N per (m/s)^2 per m^2 of immersed bottom: hydrodynamic lift at speed
    double afterbody = 0.25;        // planing lift and forward drag of the hull behind the step x this (water breaks
                                    // away at the step); buoyancy and side drag stay
    double planing_max = 0.8;       // planing lift of the whole hull is capped at this x the weight
    double drag_arm = 0.3;          // water drag acts this fraction of the way from the CG height down to the point
    // DCS's collision helpers, three groups, each switched on (in place) or off (raised 20 m out of reach,
    // EDM args 1020/1022/1023; build_curtiss_f.py).
    double collision_gear = 1.0;    // gear lines WHEEL_F/L/R
    double collision_body = 1.0;    // body lines: hull box corners, float lines
    double collision_shells = 0.0;  // shells: hull box, wing box
    // On water: body lines and shells always off (they anchor the boat and sink it). Gear lines in place while
    // airborne, so a touchdown runs on them (DCS splashes and brakes); raised once on the water and slower than
    // gear_up_speed (the water drag brakes the rest; no splashes on the take-off run) and right after a spawn;
    // lowered again after gear_down_after_s airborne. Never lowered while on the water.
    double gear_up_speed = 8.3;     // m/s (30 km/h)
    double gear_down_after_s = 1.0; // s airborne ...
    double gear_down_height = 1.0;  // ... and the lowest hull point this high above the water (the lines reach below the keel)
    // Wobble: on water at low speed, small wave-like roll and pitch moments and a heave force (two sines per axis
    // with uneven periods), full at a standstill and getting weaker linearly up to wobble_speed. Buoyancy and
    // heave damping act on it as on real waves.
    double wobble_speed = 8.3;      // m/s (30 km/h)
    double wobble_roll = 1500.0;    // N m
    double wobble_pitch = 1200.0;   // N m
    double wobble_heave = 2000.0;   // N
    double wobble_period = 1.5;     // s: base period; the axes use 0.8 to 1.9 x this
} tune;
double since_start = 0.0;           // s since the last cold/hot/air start

// Hull points for the water (DCS body axes from the model origin: x forward, y up, z right; build_curtiss_f.py
// hull geometry): x, bottom y, half width at the chines, deck y. Each station gives a keel point and two chine
// points; the wingtip floats two points each side.
struct HullStation { double x, keel, half_width; };
constexpr HullStation hull_stations[] = {
    {2.94, -0.785, 0.27}, {2.64, -0.959, 0.38}, {2.34, -1.062, 0.43}, {2.04, -1.157, 0.48}, {1.74, -1.202, 0.51},
    {1.44, -1.231, 0.52}, {1.14, -1.261, 0.54}, {0.54, -1.327, 0.56}, {-0.06, -1.359, 0.54}, {-0.36, -1.278, 0.52},
    {-0.96, -1.148, 0.49}, {-2.16, -1.019, 0.30}, {-3.36, -0.902, 0.15},
};
constexpr double hull_deck = -0.21;      // y of the hull top (gunwale): points are fully under at this depth
constexpr double hull_deadrise = 0.06;   // chines above the keel
constexpr double hull_mass = 844.0;      // kg: M_empty (FM/config.lua; the EFM does not add the fuel to the mass)
constexpr double float_x[] = {-0.8, 0.2};
constexpr double float_z = 4.81, float_bottom = -1.0, float_top = -0.4, float_area = 0.25;

struct WaterPoint { Vec3 p; double area, depth_max; };
constexpr double hull_step_x = -0.2; // hull points aft of this are the afterbody (behind the step at x -0.06)
// Afterbody: in a real hull the water breaks away at the step; scales its planing lift and forward drag.
bool is_afterbody(const WaterPoint& wp) { return wp.p.x < hull_step_x && std::abs(wp.p.z) < 1.0; }
constexpr int max_water_points = 3 * (sizeof(hull_stations) / sizeof(hull_stations[0])) + 4;
WaterPoint water_points[max_water_points];
int water_point_count = 0;

void build_water_points()
{
    constexpr int n = sizeof(hull_stations) / sizeof(hull_stations[0]);
    water_point_count = 0;
    for (int i = 0; i < n; ++i) {
        const auto& s = hull_stations[i];
        const double fwd = i > 0 ? (hull_stations[i - 1].x - s.x) / 2 : 0.15;
        const double aft = i < n - 1 ? (s.x - hull_stations[i + 1].x) / 2 : 0.6;
        const double area = (fwd + aft) * 2.0 * s.half_width;
        water_points[water_point_count++] = {{s.x, s.keel, 0.0}, area * 0.5, hull_deck - s.keel};
        for (double side : {-1.0, 1.0})
            water_points[water_point_count++] = {{s.x, s.keel + hull_deadrise, side * 0.75 * s.half_width}, area * 0.25,
                                                 hull_deck - s.keel - hull_deadrise};
    }
    for (double x : float_x)
        for (double side : {-1.0, 1.0})
            water_points[water_point_count++] = {{x, float_bottom, side * float_z}, float_area, float_top - float_bottom};
}

struct WaterState { bool on_water = false; double volume = 0.0, buoyancy = 0.0, draft = 0.0, drag_x = 0.0; } water;
double thrust_out = 0.0; // propeller thrust of the last step, for the water log
// Gear lines on water (see Tune gear_up_speed, update_gear): true = raised.
bool gear_up_on_water = true;

bool surface_is_water()
{
    if (tune.water_enabled < 0.5) return false;
    for (double t : tune.water_types)
        if (t >= 0.0 && static_cast<unsigned>(t + 0.5) == state.surface_type) return true;
    return false;
}

// The EFM alone floats the boat: buoyancy, heave damping, planing lift and hull drag of the immersed points; adds
// to force and moment (body axes, about CG). DCS's own contacts are lifted out of the water (draw_args, arg 1020).
void water_forces(Vec3& force, Vec3& moment, double pedal_input)
{
    water = {};
    // Fresh data only: after a mission restart the state still holds the last flight's position and surface.
    if (!state.position_seen || !state.surface_seen || !surface_is_water()) return;
    constexpr double rho_w = 1025.0, g = 9.81;
    // World up in body axes, from pitch and roll (+ roll = right wing down).
    const double sp = std::sin(state.pitch), cp = std::cos(state.pitch);
    const double sr = std::sin(state.roll), cr = std::cos(state.roll);
    const Vec3 up = {sp, cp * cr, -cp * sr};
    auto dot = [](const Vec3& a, const Vec3& b) { return a.x * b.x + a.y * b.y + a.z * b.z; };
    double lowest = 1e9;
    // Per immersed point: depth, lever, velocity; first pass sums the planing lift so it can be capped.
    struct Wet { int i; double depth; Vec3 r; Vec3 vp; double v_up, vx, vz, planing; };
    Wet wet[max_water_points];
    int wet_count = 0;
    double planing_sum = 0.0;
    // Forward drag from drag_idle x at idle (or engine off) to 1 x at full power (last step's propeller thrust);
    // once the gear lines are up.
    const double power = std::clamp(thrust_out / static_thrust, 0.0, 1.0);
    const double idle_factor = gear_up_on_water ? tune.drag_idle : 1.0;
    const double drag_scale = idle_factor + (1.0 - idle_factor) * power;
    for (int i = 0; i < water_point_count; ++i) {
        const auto& wp = water_points[i];
        const double height = state.position.y + dot(up, wp.p) - state.surface_height - tune.ride_height;
        lowest = std::min(lowest, height);
        const double depth = std::clamp(-height, 0.0, wp.depth_max);
        if (depth <= 0.0) continue;
        Wet w{i, depth, sub(wp.p, state.cg)};
        w.vp = add(state.velocity, cross(state.rates, w.r));
        w.v_up = dot(up, w.vp);
        // Horizontal water speed of the point, split into body forward and sideways.
        w.vx = w.vp.x - up.x * w.v_up;
        w.vz = w.vp.z - up.z * w.v_up;
        w.planing = tune.planing * wp.area * w.vx * w.vx * (is_afterbody(wp) ? tune.afterbody : 1.0);
        planing_sum += w.planing;
        wet[wet_count++] = w;
    }
    // A planing hull carries at most about its weight: scale the planing lift down to planing_max x weight.
    const double planing_cap = tune.planing_max * hull_mass * g;
    const double planing_scale = planing_sum > planing_cap && planing_sum > 0.0 ? planing_cap / planing_sum : 1.0;
    for (int k = 0; k < wet_count; ++k) {
        const Wet& w = wet[k];
        const auto& wp = water_points[w.i];
        const double depth = w.depth, v_up = w.v_up, vx = w.vx, vz = w.vz;
        const Vec3 r = w.r;
        const double volume = wp.area * depth;
        // Vertical: buoyancy, heave damping, and planing lift of the bottom moving forward through the water.
        const double f_up = tune.buoyancy * rho_w * g * volume - tune.heave_damping * wp.area * v_up
                            + w.planing * planing_scale;
        const double fx = -(tune.drag_lin * vx + tune.drag_quad * vx * std::abs(vx)) * volume * drag_scale
                          * (is_afterbody(wp) ? tune.afterbody : 1.0);
        const double fz = -(tune.drag_lin * vz + tune.drag_quad * vz * std::abs(vz)) * volume * tune.drag_side;
        const Vec3 f_vert = {up.x * f_up, up.y * f_up, up.z * f_up};
        const Vec3 f_drag = {fx, 0.0, fz};
        // Drag acts drag_arm of the way from the CG height down to the point (0: no pitch moment from drag).
        const Vec3 r_drag = {r.x, r.y * tune.drag_arm, r.z};
        force = add(force, add(f_vert, f_drag));
        moment = add(moment, add(cross(r, f_vert), cross(r_drag, f_drag)));
        water.drag_x += fx;
        water.volume += volume;
        water.buoyancy += tune.buoyancy * rho_w * g * volume;
    }
    water.on_water = water.volume > 0.0;
    // Run-out brake on the gear lines (see Tune runout_brake): along body x at the CG.
    if (water.on_water && !gear_up_on_water) {
        const double brake = tune.runout_brake * (1.0 - power) * std::max(0.0, state.velocity.x);
        force.x -= brake;
        water.drag_x -= brake;
    }
    water.draft = -lowest;
    if (water.on_water) // water rudder: right pedal = nose right (-Y), with forward speed
        moment.y -= tune.rudder_water * pedal_input * std::max(0.0, state.velocity.x);
}

// Wave-like wobble while floating slowly (see Tune wobble_*); adds to force and moment (body axes).
void wobble_on_water(Vec3& force, Vec3& moment, double dt)
{
    static double t = 0.0;
    t += dt;
    if (!water.on_water || since_start < 1.0) return;
    const double speed = std::sqrt(state.velocity.x * state.velocity.x + state.velocity.z * state.velocity.z);
    const double ws = std::max(tune.wobble_speed, 0.1);
    const double fade = std::clamp(1.0 - speed / ws, 0.0, 1.0); // full at a standstill, 0 at wobble_speed
    if (fade <= 0.0) return;
    const double p = std::max(tune.wobble_period, 0.2);
    constexpr double two_pi = 6.283185307;
    // Two sines per axis, periods not multiples of each other, so the pattern does not repeat visibly.
    auto wave = [&](double k1, double ph1, double k2, double ph2) {
        return 0.65 * std::sin(two_pi * t / (k1 * p) + ph1) + 0.35 * std::sin(two_pi * t / (k2 * p) + ph2);
    };
    moment.x += fade * tune.wobble_roll * wave(1.13, 0.0, 1.87, 1.3);
    moment.z += fade * tune.wobble_pitch * wave(0.91, 2.1, 1.53, 0.4);
    // Heave along world up, in body axes.
    const double sp = std::sin(state.pitch), cp = std::cos(state.pitch);
    const double sr = std::sin(state.roll), cr = std::cos(state.roll);
    const double heave = fade * tune.wobble_heave * wave(0.79, 4.0, 1.37, 5.2);
    force = add(force, Vec3{sp * heave, cp * cr * heave, -cp * sr * heave});
}


bool gear_lines_in_place() { return tune.collision_gear >= 0.5 && !(surface_is_water() && gear_up_on_water); }

void update_gear(double dt)
{
    static double airborne = 0.0; // s without hull contact with the water
    airborne = water.on_water ? 0.0 : airborne + dt;
    const double speed = std::sqrt(state.velocity.x * state.velocity.x + state.velocity.z * state.velocity.z);
    const bool before = gear_up_on_water;
    if (!surface_is_water()) gear_up_on_water = false; // over land: in place (also after flying back over water)
    else if (since_start < 1.0) gear_up_on_water = true;
    else if (water.on_water && speed < tune.gear_up_speed) gear_up_on_water = true;
    else if (airborne > tune.gear_down_after_s && -water.draft > tune.gear_down_height) gear_up_on_water = false;
    if (gear_up_on_water != before)
        dcs::log(LOG_CATEGORY, "gear lines %s at %.1f m/s", gear_up_on_water ? "up" : "down", speed);
}

void log_water(double dt)
{
    static double timer = 0.0;
    timer += dt;
    if (!water.on_water || timer < 0.5) return;
    timer = 0.0;
    dcs::log(LOG_CATEGORY, "water: draft %.3f volume %.3f buoyancy %.0f N drag %.0f N thrust %.0f N pitch %.1f roll %.1f v %.2f %.2f %.2f",
             water.draft, water.volume, water.buoyancy, water.drag_x, thrust_out, state.pitch * 57.2958,
             state.roll * 57.2958, state.velocity.x, state.velocity.y, state.velocity.z);
}

std::string tuning_path;
std::filesystem::file_time_type tuning_time{};
double tuning_timer = 0.0;

void load_tuning()
{
    std::error_code ec;
    const auto time = std::filesystem::last_write_time(tuning_path, ec);
    if (ec || time == tuning_time) return;
    tuning_time = time;
    dcs::LuaFile file(tuning_path.c_str());
    if (!file.ok()) {
        dcs::log(LOG_CATEGORY, "tuning: %s: %s", tuning_path.c_str(), file.error());
        return;
    }
    const struct { const char* path; double* value; } fields[] = {
        {"CURTISS_TUNE.engine.idle_rpm", &tune.idle_rpm}, {"CURTISS_TUNE.engine.max_rpm", &tune.max_rpm},
        {"CURTISS_TUNE.engine.crank_rpm", &tune.crank_rpm}, {"CURTISS_TUNE.engine.crank_s", &tune.crank_s},
        {"CURTISS_TUNE.engine.catch_s", &tune.catch_s}, {"CURTISS_TUNE.engine.spool_up_s", &tune.spool_up_s},
        {"CURTISS_TUNE.engine.spool_down_s", &tune.spool_down_s}, {"CURTISS_TUNE.prop.blur_rpm", &tune.blur_rpm},
        {"CURTISS_TUNE.sound.gain_idle", &tune.gain_idle}, {"CURTISS_TUNE.sound.gain_full", &tune.gain_full},
        {"CURTISS_TUNE.sound.gain_crank", &tune.gain_crank},
        {"CURTISS_TUNE.water.enabled", &tune.water_enabled}, {"CURTISS_TUNE.water.types.1", &tune.water_types[0]},
        {"CURTISS_TUNE.water.types.2", &tune.water_types[1]}, {"CURTISS_TUNE.water.types.3", &tune.water_types[2]},
        {"CURTISS_TUNE.water.buoyancy", &tune.buoyancy}, {"CURTISS_TUNE.water.heave_damping", &tune.heave_damping},
        {"CURTISS_TUNE.water.drag_lin", &tune.drag_lin}, {"CURTISS_TUNE.water.drag_quad", &tune.drag_quad},
        {"CURTISS_TUNE.water.drag_side", &tune.drag_side}, {"CURTISS_TUNE.water.drag_idle", &tune.drag_idle},
        {"CURTISS_TUNE.water.runout_brake", &tune.runout_brake},
        {"CURTISS_TUNE.water.rudder_water", &tune.rudder_water},
        {"CURTISS_TUNE.water.ride_height", &tune.ride_height}, {"CURTISS_TUNE.water.planing", &tune.planing},
        {"CURTISS_TUNE.water.planing_max", &tune.planing_max}, {"CURTISS_TUNE.water.afterbody", &tune.afterbody},
        {"CURTISS_TUNE.water.drag_arm", &tune.drag_arm},
        {"CURTISS_TUNE.collision.gear", &tune.collision_gear}, {"CURTISS_TUNE.collision.body", &tune.collision_body},
        {"CURTISS_TUNE.collision.shells", &tune.collision_shells},
        {"CURTISS_TUNE.collision.gear_up_speed", &tune.gear_up_speed},
        {"CURTISS_TUNE.collision.gear_down_after_s", &tune.gear_down_after_s},
        {"CURTISS_TUNE.collision.gear_down_height", &tune.gear_down_height},
        {"CURTISS_TUNE.water.wobble_speed", &tune.wobble_speed}, {"CURTISS_TUNE.water.wobble_roll", &tune.wobble_roll},
        {"CURTISS_TUNE.water.wobble_pitch", &tune.wobble_pitch}, {"CURTISS_TUNE.water.wobble_heave", &tune.wobble_heave},
        {"CURTISS_TUNE.water.wobble_period", &tune.wobble_period},
    };
    for (const auto& f : fields) file.number(f.path, *f.value);
    tune.max_rpm = std::max(tune.max_rpm, tune.idle_rpm + 1.0);
    tune.blur_rpm = std::max(tune.blur_rpm, 1.0);
    for (double* v : {&tune.crank_s, &tune.catch_s, &tune.spool_up_s, &tune.spool_down_s}) *v = std::max(*v, 0.05);
    dcs::log(LOG_CATEGORY, "tuning: idle %.0f max %.0f crank %.0f/%.1fs catch %.1fs spool %.1f/%.1fs blur %.0f gain %.2f..%.2f",
             tune.idle_rpm, tune.max_rpm, tune.crank_rpm, tune.crank_s, tune.catch_s, tune.spool_up_s,
             tune.spool_down_s, tune.blur_rpm, tune.gain_idle, tune.gain_full);
    dcs::log(LOG_CATEGORY, "tuning: water %s types %.0f %.0f %.0f buoyancy %.2f heave %.0f drag %.0f/%.1f idle x%.1f runout brake %.0f N/(m/s) side %.1f rudder %.0f ride %.2f",
             tune.water_enabled >= 0.5 ? "on" : "off", tune.water_types[0], tune.water_types[1], tune.water_types[2],
             tune.buoyancy, tune.heave_damping, tune.drag_lin, tune.drag_quad, tune.drag_idle, tune.runout_brake,
             tune.drag_side, tune.rudder_water,
             tune.ride_height);
    dcs::log(LOG_CATEGORY, "tuning: water planing %.1f max %.2f afterbody %.2f drag_arm %.2f collision gear %.0f body %.0f shells %.0f, gear up on water below %.1f m/s, down after %.1fs airborne and %.1f m up",
             tune.planing, tune.planing_max, tune.afterbody, tune.drag_arm, tune.collision_gear,
             tune.collision_body, tune.collision_shells, tune.gear_up_speed, tune.gear_down_after_s, tune.gear_down_height);
    dcs::log(LOG_CATEGORY, "tuning: water wobble below %.1f m/s roll %.0f pitch %.0f heave %.0f period %.1fs",
             tune.wobble_speed, tune.wobble_roll, tune.wobble_pitch, tune.wobble_heave, tune.wobble_period);
}

const dcs::Param engine_rpm_param("CF_ENGINE_RPM"); // true engine rpm for the rev counter (Instruments.lua)
constexpr double fuel_flow_max = 0.0084; // kg/s (10 US gal/h)
constexpr int arg_prop = 407;            // propeller phase, 0..1 per turn (EDM)
constexpr double prop_sign = 1.0;        // the EDM turns the propeller the right way on increasing arg

// Exterior control-surface arguments (EDM: build_curtiss_f.py)
constexpr int arg_aileron_right = 11, arg_aileron_left = 12; // 1 = trailing edge up
constexpr int arg_elevator = 15;                             // 1 = trailing edge up
constexpr int arg_rudder = 17;                               // 1 = trailing edge right
constexpr int arg_gear_off = 1020;                           // 1 = gear lines raised out of reach
constexpr int arg_body_off = 1022;                           // 1 = body lines raised out of reach
constexpr int arg_shells_off = 1023;                         // 1 = shells raised out of reach
constexpr double yaw_limit = 0.35;                           // rad, front contact steering (beaching cradle)


// Controls: axes set the value; keys move it toward their target.
double pitch = 0.0, roll = 0.0, pedals = 0.0; // stick back = +pitch, stick right = +roll, right pedal = +pedals
double key_pitch = 0.0, key_roll = 0.0, key_pedals = 0.0;
bool keys_pitch = false, keys_roll = false, keys_pedals = false;
double throttle = 0.0; // 0 idle .. 1 full
int throttle_step = 0;
bool brakes = false;

// Engine
bool engine_running = false;
double crank_time = -1.0; // >= 0 while cranking (s since Engines Start)
double catch_time = -1.0; // >= 0 while running up to idle after catching
double rpm = 0.0;
double prop_phase = 0.0;
double thrust = 0.0;

// Outputs
Vec3 total_force;
Vec3 total_moment;

// After a mission restart DCS shows no water splashes for a while; each start resets the splash timer. Located by
// code pattern, reset only on exactly one match; depends on the DCS version.
double* splash_cooldown = nullptr;
bool splash_cooldown_searched = false;

double* find_splash_cooldown()
{
    const auto* base = reinterpret_cast<const unsigned char*>(GetModuleHandleW(nullptr));
    const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
    const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS64*>(base + dos->e_lfanew);
    const auto* section = IMAGE_FIRST_SECTION(nt);
    const unsigned char* text = nullptr;
    size_t text_size = 0;
    for (unsigned i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++section)
        if (std::memcmp(section->Name, ".text", 6) == 0) {
            text = base + section->VirtualAddress;
            text_size = section->Misc.VirtualSize;
        }
    if (!text) return nullptr;
    // -1 = any byte
    static const int read[] = {0xF2, 0x0F, 0x10, 0x35, -1, -1, -1, -1, 0xF2, 0x0F, 0x58, 0x35, -1, -1, -1, -1,
                               0xFF, 0x15, -1, -1, -1, -1, 0x66, 0x0F, 0x2F, 0xF0, 0x0F, 0x87};
    constexpr size_t n = sizeof(read) / sizeof(read[0]);
    auto rel_target = [](const unsigned char* insn, size_t disp_at, size_t len) {
        std::int32_t disp;
        std::memcpy(&disp, insn + disp_at, 4);
        return insn + len + disp;
    };
    const unsigned char* found = nullptr;
    int matches = 0;
    for (size_t i = 0; i + n < text_size; ++i) {
        size_t k = 0;
        while (k < n && (read[k] < 0 || text[i + k] == read[k])) ++k;
        if (k < n) continue;
        const unsigned char* target = rel_target(text + i, 4, 8);
        // the matching write to the same value nearby
        for (size_t j = i + n; j + 8 < text_size && j < i + 0x400; ++j)
            if (text[j] == 0xF2 && text[j + 1] == 0x0F && text[j + 2] == 0x11 && text[j + 3] == 0x05 &&
                rel_target(text + j, 4, 8) == target) {
                found = target;
                ++matches;
                break;
            }
    }
    if (matches != 1) {
        dcs::log(LOG_CATEGORY, "splash cooldown: code not found (%d matches), not reset", matches);
        return nullptr;
    }
    dcs::log(LOG_CATEGORY, "splash cooldown: found");
    return reinterpret_cast<double*>(const_cast<unsigned char*>(found));
}

void reset_splash_cooldown()
{
    if (!splash_cooldown_searched) {
        splash_cooldown_searched = true;
        splash_cooldown = find_splash_cooldown();
    }
    if (!splash_cooldown) return;
    const double before = *splash_cooldown;
    *splash_cooldown = -1.0;
    dcs::log(LOG_CATEGORY, "splash cooldown: last splash at %.2f s, reset to -1", before);
}

void reset(bool running)
{
    reset_splash_cooldown();
    pitch = roll = pedals = 0.0;
    key_pitch = key_roll = key_pedals = 0.0;
    keys_pitch = keys_roll = keys_pedals = false;
    throttle = 0.0;
    throttle_step = 0;
    brakes = false;
    engine_running = running;
    crank_time = catch_time = -1.0;
    rpm = running ? tune.idle_rpm : 0.0;
    since_start = 0.0;
    state.position_seen = state.surface_seen = false;
    thrust = 0.0;
    total_force = {};
    total_moment = {};
    dcs::reset_parameters();
}

double key_move(double value, double target, double dt)
{
    const double step = 2.0 * dt; // full deflection in 0.5 s
    return value + std::clamp(target - value, -step, step);
}
}

// Lifecycle ------------------------------------------------------------------------------

void module_initialize()
{
    dcs::log(LOG_CATEGORY, "loaded");
}

void module_release()
{
    dcs::log(LOG_CATEGORY, "module release");
}

void configure(const char* path)
{
    dcs::log(LOG_CATEGORY, "configure: %s", path ? path : "");
    // FM/tuning.lua beside FM/config.lua
    tuning_path = (std::filesystem::path(path ? path : "").parent_path() / "tuning.lua").string();
    tuning_time = {};
    load_tuning();
    build_water_points();
}

void cold_start()
{
    reset(false);
    dcs::log(LOG_CATEGORY, "cold start");
}

void hot_start()
{
    reset(true);
    dcs::log(LOG_CATEGORY, "hot start");
}

void air_start()
{
    reset(true);
    throttle = 0.8;
    rpm = tune.max_rpm * 0.9;
    dcs::log(LOG_CATEGORY, "air start");
}

void release()
{
    dcs::log(LOG_CATEGORY, "release");
}

// Input and simulation -------------------------------------------------------------------

void command(int command, float value)
{
    const double v = std::clamp(static_cast<double>(value), -1.0, 1.0);
    switch (command) {
    case 2001: pitch = v; keys_pitch = false; break;              // iCommandPlanePitch
    case 2002: roll = v; keys_roll = false; break;                // iCommandPlaneRoll
    case 2003: pedals = v; keys_pedals = false; break;            // iCommandPlaneRudder
    case 2004: throttle = std::clamp((1.0 - v) * 0.5, 0.0, 1.0); break; // iCommandPlaneThrustCommon: -1 = full
    case 193: key_pitch = -1.0; keys_pitch = true; break;         // iCommandPlaneUpStart ("Pitch Down")
    case 195: key_pitch = 1.0; keys_pitch = true; break;          // iCommandPlaneDownStart ("Pitch Up")
    case 194: case 196: key_pitch = 0.0; break;
    case 197: key_roll = -1.0; keys_roll = true; break;           // iCommandPlaneLeftStart
    case 199: key_roll = 1.0; keys_roll = true; break;            // iCommandPlaneRightStart
    case 198: case 200: key_roll = 0.0; break;
    case 201: key_pedals = -1.0; keys_pedals = true; break;       // iCommandPlaneLeftRudderStart
    case 203: key_pedals = 1.0; keys_pedals = true; break;        // iCommandPlaneRightRudderStart
    case 202: case 204: key_pedals = 0.0; break;
    case 1032: throttle_step = 1; break;                          // iCommandThrottleIncrease
    case 1033: throttle_step = -1; break;                         // iCommandThrottleDecrease
    case 1034: throttle_step = 0; break;                          // iCommandThrottleStop
    case 64: case 66: throttle = std::min(1.0, throttle + 0.1); break; // iCommandPlaneAUTIncrease(Regime)
    case 65: case 67: throttle = std::max(0.0, throttle - 0.1); break; // iCommandPlaneAUTDecrease(Regime)
    case 74: brakes = true; break;                                // iCommandPlaneWheelBrakeOn
    case 75: brakes = false; break;                               // iCommandPlaneWheelBrakeOff
    case 309:                                                     // iCommandEnginesStart: crank
        // Only from a standstill (hand crank): DCS plays the start sound when the engine speed rises from 0.
        if (!engine_running && crank_time < 0.0 && rpm > 1.0)
            dcs::log(LOG_CATEGORY, "engine start ignored: propeller still turning (%.0f rpm)", rpm);
        else if (!engine_running && crank_time < 0.0) {
            dcs::log(LOG_CATEGORY, "engine start: cranking");
            crank_time = 0.0;
        }
        break;
    case 310:                                                     // iCommandEnginesStop
        if (engine_running || crank_time >= 0.0) dcs::log(LOG_CATEGORY, "engine stop");
        engine_running = false;
        crank_time = catch_time = -1.0;
        break;
    default: break;
    }
}

// Surface log (water landing measurements): every surface-type change, and twice a second while the model
// origin is within 10 m of the surface: height above it, vertical speed, type, normal.
static void log_surface(double dt)
{
    static unsigned last_type = 0xFFFFFFFF;
    static double timer = 0.0;
    timer += dt;
    const double above = state.position.y - state.surface_height;
    if (state.surface_type != last_type || (above < 10.0 && timer >= 0.5)) {
        dcs::log(LOG_CATEGORY, "surface: type %u h %.2f h_obj %.2f origin %.2f above %.3f vy %.2f n (%.2f %.2f %.2f) fuel %.1f",
                 state.surface_type, state.surface_height, state.surface_height_objects, state.position.y, above,
                 state.vertical_speed, state.surface_normal.x, state.surface_normal.y, state.surface_normal.z,
                 state.fuel);
        last_type = state.surface_type;
        timer = 0.0;
    }
}

void simulate(double dt)
{
    dt = std::max(0.0, dt);
    since_start += dt;
    log_surface(dt);
    tuning_timer += dt;
    if (tuning_timer >= 1.0) {   // FM/tuning.lua edited: apply in flight
        tuning_timer = 0.0;
        load_tuning();
    }
    if (keys_pitch) pitch = key_move(pitch, key_pitch, dt);
    if (keys_roll) roll = key_move(roll, key_roll, dt);
    if (keys_pedals) pedals = key_move(pedals, key_pedals, dt);
    if (throttle_step != 0) throttle = std::clamp(throttle + throttle_step * dt * 0.5, 0.0, 1.0);

    // Start: cranking holds crank_rpm, then the engine catches and runs up to idle with catch_s. Running: the
    // speed follows the throttle (idle .. full); the fuel runs out -> stops.
    if (state.fuel <= 0.0) engine_running = false, crank_time = -1.0;
    if (crank_time >= 0.0) {
        crank_time += dt;
        rpm += (tune.crank_rpm - rpm) * std::min(1.0, dt / 1.5);
        if (crank_time >= tune.crank_s) {
            dcs::log(LOG_CATEGORY, "engine caught");
            crank_time = -1.0;
            catch_time = 0.0;
            engine_running = true;
        }
    } else {
        const double rpm_target = engine_running ? tune.idle_rpm + (tune.max_rpm - tune.idle_rpm) * throttle : 0.0;
        double tau = rpm_target > rpm ? tune.spool_up_s : tune.spool_down_s;
        if (catch_time >= 0.0) {
            catch_time += dt;
            tau = tune.catch_s;
            if (rpm > 0.95 * rpm_target) catch_time = -1.0;
        }
        rpm += (rpm_target - rpm) * std::min(1.0, dt / tau);
        if (!engine_running && rpm < 20.0) rpm = std::max(0.0, rpm - 20.0 * dt); // prop stops
    }
    prop_phase = std::fmod(prop_phase + prop_sign * rpm / 60.0 * dt + 1.0, 1.0);
    const double rel = rpm / tune.max_rpm;
    engine_rpm_param.set(rpm);
    const double power = engine_running ? power_max * rel * rel * rel : 0.0; // fixed-pitch prop: P ~ n^3
    if (engine_running) state.fuel = std::max(0.0, state.fuel - fuel_flow_max * rel * rel * rel * dt);

    const double rho = state.density;
    const Vec3 air = sub(state.velocity, state.wind); // body-axis airspeed
    const double v = std::sqrt(air.x * air.x + air.y * air.y + air.z * air.z);
    const double v_safe = std::max(v, 1.0);
    const double q = 0.5 * rho * v * v;
    const double alpha = std::atan2(-air.y, std::max(air.x, 0.1));
    const double beta = std::asin(std::clamp(air.z / v_safe, -1.0, 1.0));
    const Vec3& w = state.rates; // x roll, y yaw (+ = nose left), z pitch (+ = nose up)

    // Lift with a soft stall: linear up to cl_max, then falling off.
    double cl = cl0 + cl_alpha * alpha;
    if (cl > cl_max) cl = std::max(0.4, cl_max - 2.0 * (cl - cl_max));
    if (cl < -0.8) cl = std::min(-0.3, -0.8 - 2.0 * (cl + 0.8));
    const double cd = cd0 + k_induced * cl * cl + 0.3 * std::sin(std::abs(alpha)) * std::sin(std::abs(alpha));

    // Lift perpendicular to the airflow in the x-y plane, drag against it.
    const double lift = q * wing_area * cl;
    const double drag = q * wing_area * cd;
    const double vxy = std::max(std::hypot(air.x, air.y), 0.1);
    Vec3 aero = {lift * (-air.y / vxy) - drag * air.x / v_safe,
                 lift * (air.x / vxy) - drag * air.y / v_safe,
                 q * wing_area * cy_beta * beta - drag * air.z / v_safe};

    // Propeller thrust along +X at the hub.
    thrust = std::min(static_thrust * rel * rel, prop_efficiency * power / std::max(air.x, 1.0));
    const Vec3 prop_force = {thrust, 0.0, 0.0};
    thrust_out = thrust;

    // Moments.
    const double qsc = q * wing_area * chord, qsb = q * wing_area * span;
    const double pitch_moment = qsc * (cm0 + cm_alpha * alpha + cm_elevator * pitch + cm_q * w.z * chord / (2.0 * v_safe));
    const double roll_moment = qsb * (cl_beta * beta + cl_aileron * roll + cl_p * w.x * span / (2.0 * v_safe));
    // Yaw: right pedal = nose right (-Y moment); sideslip to the right (+beta) turns the nose right.
    const double yaw_moment = qsb * (-cn_beta * beta - cn_rudder * pedals + cn_aileron * roll
                                     + cn_r * w.y * span / (2.0 * v_safe));

    total_force = add(aero, prop_force);
    total_moment = cross(sub(prop_pos, state.cg), prop_force);
    total_moment.x += roll_moment;
    total_moment.y += yaw_moment;
    total_moment.z += pitch_moment;
    // A little damping at low speed (on the ground), so the placeholder does not wobble.
    total_moment.x -= 2000.0 * w.x;
    total_moment.y -= 2000.0 * w.y;
    total_moment.z -= 2000.0 * w.z;
    water_forces(total_force, total_moment, pedals);
    wobble_on_water(total_force, total_moment, dt);
    update_gear(dt);
    log_water(dt);
}

// Outputs --------------------------------------------------------------------------------

Vec3 force()
{
    return total_force;
}

Vec3 moment()
{
    return total_moment;
}

double param(unsigned index)
{
    if (index >= ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT &&
        index < ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT + 30) {
        // Slots follow FM/config.lua: 0 front (steered with the pedals), 1/2 mains (braked).
        const unsigned slot = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) / 10;
        const unsigned field = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) % 10;
        const bool front = slot < 1;
        if (field == 0) return front ? 0.0 : (brakes ? 1.0 : 0.0);
        if (field == 1 || field == 3) return 1.0; // fixed contacts
        if (field == 4 && front) return -pedals * yaw_limit;
        return 0.0;
    }
    switch (index) {
    case ED_FM_ENGINE_1_RPM: return rpm;
    // Scaled for the blur disc: arg 475 = this x Nominal_Fan_RPM reaches DCS's threshold at tune.blur_rpm.
    // (DCS's RPM % and LoGetEngineInfo show this scaled value; the rev counter reads CF_ENGINE_RPM.)
    case ED_FM_ENGINE_1_RELATED_RPM: return rpm * blur_threshold / (tune.blur_rpm * nominal_fan_rpm);
    case ED_FM_ENGINE_1_GAIN: {
        if (crank_time >= 0.0) return tune.gain_crank;
        if (!engine_running) return 0.0;
        const double p = std::clamp((rpm - tune.idle_rpm) / (tune.max_rpm - tune.idle_rpm), 0.0, 1.0);
        return tune.gain_idle + (tune.gain_full - tune.gain_idle) * p;
    }
    case ED_FM_ENGINE_1_THRUST: return thrust;
    case ED_FM_ENGINE_1_RELATED_THRUST: return thrust / static_thrust;
    case ED_FM_ENGINE_1_CORE_RPM: return rpm; // shaft rpm: DCS's piston engine sound
    case ED_FM_ENGINE_1_CORE_RELATED_RPM: return rpm / tune.max_rpm;
    // Not set (0): ED_FM_ENGINE_1_STARTER_* plays DCS's electric starter whine (wrong for a hand-propped engine);
    // ED_FM_ENGINE_1_COMBUSTION at 1 from an air start left the piston engine sound silent although the engine ran.
    // Procedural propeller (propellorShapeType "3ARG_PROC_BLUR"): DCS writes arg 407 = FAN_PHASE / 2pi (the blade
    // angle of the disc) and arg 475 = RELATED_RPM x Nominal_Fan_RPM (curtiss-f.lua; 0 below ~67 rpm, where the disc
    // hides). Blades: the propeller turns with the engine (direct drive).
    case ED_FM_ENGINE_1_FAN_PHASE: return prop_phase * 2.0 * pi;
    case ED_FM_PROPELLER_1_RPM: return rpm;
    case ED_FM_PROPELLER_1_INTEGRITY_FACTOR: return 1.0;
    // Control positions for the cockpit gauges (mainpanel_init.lua).
    case ED_FM_FC3_STICK_PITCH: return -pitch;
    case ED_FM_FC3_STICK_ROLL: return -roll;
    case ED_FM_FC3_RUDDER_PEDALS: return pedals;
    default: return 0.0;
    }
}

void draw_args(float* args, size_t size)
{
    auto set = [&](int arg, double value) {
        if (static_cast<size_t>(arg) < size) args[arg] = static_cast<float>(value);
    };
    (void)arg_prop; // 407: DCS writes it from ED_FM_ENGINE_1_FAN_PHASE (param)
    set(arg_aileron_right, roll);   // stick right: right aileron up
    set(arg_aileron_left, -roll);   //              left aileron down
    set(arg_elevator, pitch);       // stick back: trailing edge up
    set(arg_rudder, pedals);        // right pedal: trailing edge right
    // Collision groups on or off (FM/tuning.lua collision.*; on water see update_gear).
    const bool water_here = surface_is_water();
    set(arg_gear_off, gear_lines_in_place() ? 0.0 : 1.0);
    set(arg_body_off, tune.collision_body >= 0.5 && !water_here ? 0.0 : 1.0);
    set(arg_shells_off, tune.collision_shells >= 0.5 && !water_here ? 0.0 : 1.0);
}
}
