/*
 * aircraft.cpp - Super Heavy upright booster EFM. Forces use DCS body axes: +Y is up.
 *
 * 33 Raptor 2 engines in three groups (3 centre, 10 inner ring, 20 outer ring); the 13
 * centre+inner engines gimbal. Booster propellant burns at the sea-level mass flow.
 *
 * The flight program (ascent, staging, return, landing guidance) runs in the cockpit Lua
 * device Cockpit/Scripts/Systems/FlightPrograms/<name>.lua (chosen in device_init.lua). This EFM holds the physics and the
 * per-frame actuators: engines, throttle, gimbals, RCS, grid fins, aero, ground contacts,
 * the pad damper and the attitude controllers the program selects. The two sides exchange
 * cockpit parameters (CockpitBase.dll):
 *   SH_ST_*  EFM -> Lua, vehicle state, written every frame
 *   SH_CMD_* Lua -> EFM, program commands, read every frame
 *
 * Simulate order: read commands -> manual or program actuators -> fuel burn -> thrust,
 * aero, grid fins -> moments (damping, pad damper, yaw hold, catch hold) -> publish state
 * -> touchdown and sample logs.
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"
#include "dcs/dcs.h"
#include "dcs/afterburner_patch.h"
#include "dcs/speed_patch.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>

namespace super_heavy::aircraft
{
State state;

namespace
{
// Vector math (Vec3) ---------------------------------------------------------------------

Vec3 operator+(Vec3 a, Vec3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
Vec3 operator-(Vec3 a, Vec3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
Vec3 operator*(Vec3 a, double s) { return {a.x * s, a.y * s, a.z * s}; }
double dot(Vec3 a, Vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
Vec3 cross(Vec3 a, Vec3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
double length(Vec3 a) { return std::sqrt(dot(a, a)); }
Vec3 unit(Vec3 a) { const double l = length(a); return l > 1e-9 ? a * (1.0 / l) : Vec3{0, 1, 0}; }
Vec3 horizontal(Vec3 a) { return {a.x, 0.0, a.z}; }

// Engines ---------------------------------------------------------------------------------

constexpr double pi = 3.14159265358979323846;
constexpr double deg = pi / 180.0;
constexpr double max_thrust = 73500000.0; // N at sea level, approximate 2023 Block 1 total
constexpr double engine_thrust = max_thrust / 33.0;
// Raptor 2 sea-level engine: Isp ~327 s at sea level, ~350 s in vacuum. Mass flow is set by
// the chamber and does not depend on ambient pressure; thrust grows as the nozzle-exit
// pressure term vanishes.
constexpr double g0 = 9.80665;
constexpr double isp_sl = 327.0, isp_vac = 350.0;
constexpr double sea_level_pressure = 101325.0;
constexpr double engine_mass_flow = engine_thrust / (isp_sl * g0); // kg/s per engine
// Raptor gimbal range ~+/-15 deg (Wikipedia "SpaceX Starship"); the EDM gimbal animation
// uses the same angle (build_booster_9.py GIMBAL_ANGLE).
constexpr double gimbal_limit = 15.0 * deg;
// Body y is measured from the model origin, origin_y above the engine exits (Shapes/Sources/build_booster_9.py).
constexpr double origin_y = 18.0;
constexpr double engine_mount_y = 3.3 - origin_y; // gimbal pivot height

enum Group { CENTER, INNER, OUTER, GROUPS };
// Engine n (0-based) = engines_nozzles entry n+1 = EDM connector AFTERBURN_<n+1>: 0-2 centre, 3-12 inner,
// 13-32 outer. The centre and inner engines gimbal.
constexpr int ENGINES = 33;
constexpr int group_first[GROUPS + 1] = {0, 3, 13, ENGINES};
bool engine_lit[ENGINES] = {};
int lit_count[GROUPS] = {}; // lit engines per group
bool lit[GROUPS] = {};      // group has a lit engine
// Manual ring switches (keys 1/2/3): which groups light when throttle > 0.
bool ring_on[GROUPS] = {true, true, true};
int group_of(int n) { return n < group_first[INNER] ? CENTER : n < group_first[OUTER] ? INNER : OUTER; }
void count_lit()
{
    for (int g = 0; g < GROUPS; ++g) {
        lit_count[g] = 0;
        for (int n = group_first[g]; n < group_first[g + 1]; ++n) lit_count[g] += engine_lit[n] ? 1 : 0;
        lit[g] = lit_count[g] > 0;
    }
}

// Fuel mass ------------------------------------------------------------------------------

// DCS mass state holds only empty mass plus store empty weights; the EFM adds fuel mass
// through ed_fm_change_mass. These track the fuel mass already given.
double reported_fuel = 0.0, reported_external = 0.0;
constexpr double internal_fuel_y = 31.0 - origin_y;  // booster tank centroid, body y
constexpr double external_fuel_dy = 20.0; // ship tank centroid above its pylon
constexpr double booster_fuel_max = 3400000.0;

// Simulation state -----------------------------------------------------------------------

double thrust_scale = 1.0; // ambient-pressure thrust factor, 1 at sea level
double mass_flow = 0.0;    // kg/s burned this frame
double burned = 0.0;       // kg burned since start, for logging
double pitch = 0.0, roll = 0.0, rudder = 0.0; // gimbal commands, -1..1
double pitch_axis = 0.0, roll_axis = 0.0;
bool key_pitch_up = false, key_pitch_down = false;
bool key_roll_left = false, key_roll_right = false;
double throttle = 0.0;
int throttle_step = 0;
bool brakes = false;
double force_x = 0.0, force_y = 0.0, force_z = 0.0;
double moment_x = 0.0, moment_y = 0.0, moment_z = 0.0;
size_t draw_args_size = 0;
unsigned mass_logs = 0;
double last_mass_logged = -1.0;
double elapsed = 0.0, next_sample = 0.0;
double dynamic_pressure = 0.0;
double thrust_total = 0.0;
double damp_x = 0.0, damp_z = 0.0; // artificial pitch/roll damping moment (diagnostics)

// Program phase ids as published by the flight program (SH_PHASE_ID), log text only.
const char* phase_name[] = {"manual", "ignition", "ascent", "meco", "staging", "flip",
                            "boostback", "coast", "landing", "final", "done", "countdown",
                            "hover", "catch_close", "caught"};
constexpr int phase_count = sizeof(phase_name) / sizeof(phase_name[0]);
int phase_id = 0;

// +1 body->world = q, -1 = conjugate. +1 is expected; resolve_quaternion confirms it once the
// booster tilts, so an air start that stays upright can still steer.
int quat_sign = 1;
bool quat_checked = false;
double rcs_x = 0.0, rcs_z = 0.0;
Vec3 aero_accel{};
// Attitude torque demand of steer_to (body x, z) and grid-fin deflections (args 630..633,
// -1..1 = -25..25 deg about each fin's outward axis).
double steer_mx = 0.0, steer_mz = 0.0;
double fin_cmd[4] = {};
// Fin azimuths in the Blender source (Shapes/Sources/README.md, about +Z).
constexpr double fin_azimuth[4] = {120.1 * deg, 60.5 * deg, -60.9 * deg, -120.4 * deg};
constexpr double fin_torque_ref = 2.0e7; // Nm demand for full deflection

// Pad damper: the stack's rocking on its three posts (6.4 s period) has only ~1.4% damping
// from the post dampers, which are sized for the landing booster, so it slowly grows until
// the stack falls. Until the first engine thrust, a differential damper acts on each
// post's compression rate minus the mean rate (rocking only, no vertical bounce), applied
// at the post's contact point. 3e8 N s/m per post gives ~30% rocking damping with Ship 25.
constexpr double pad_damper = 3.0e8;     // N s/m per post (compression in m, 1 m stroke)
constexpr double pad_rate_filter = 0.02; // s, compression-rate low-pass
double post_prev[3] = {}, post_rate[3] = {};
bool post_valid = false;
bool thrust_seen = false;                // any engine thrust since spawn ends the pad damper
double pad_mx = 0.0, pad_mz = 0.0;       // last pad-damper moment, Nm (sample log)
double next_touch_log = 0.0;

// Catch hold (SH_CMD_HOLD) and yaw hold (SH_CMD_YAW_HOLD) gains.
constexpr double hold_wn = 1.0;      // rad/s, position spring (critically damped)
constexpr double hold_acc_max = 4.0; // m/s^2, hold acceleration cap besides gravity
constexpr double hold_att_wn = 1.5;  // rad/s, upright and heading in the hold
constexpr double clamp_wn = 4.0;     // rad/s, upright while hanging on the catch pins (clamping arms)
constexpr double pin_y = 65.18 - origin_y; // catch pins (PIN_L/R contact end), body y
constexpr double yaw_wn = 0.4;       // rad/s, heading hold during the catch descent
double hold_err = 0.0;               // m, distance to the hold point (sample log)
// Cold-gas attitude thrusters: weak (realistic add-on scale); they trim the return phases
// on top of the engine gimbals.
constexpr double rcs_max = 2.0e6; // Nm

// Exterior draw arguments used as an EFM -> cockpit Lua bridge (values 0..1).
// Data args for the cockpit scripts: arguments.EFM in Cockpit/Scripts/argument_defs.lua (same numbers).
constexpr unsigned arg_engine_lit = 660; // 660 + n: engine n burning, 0/1 (n < ENGINES)
constexpr unsigned arg_fuel = 643;     // booster propellant fraction
constexpr unsigned arg_throttle = 647; // throttle of the lit engines, 0 when none burn
constexpr unsigned arg_thrust = 648;   // total thrust / 80 MN
constexpr unsigned arg_gimbal = 649;   // 649 pitch, 650 roll: (command + 1) / 2
constexpr unsigned arg_rcs = 651;      // 651 x, 652 z torque: (torque / rcs_max + 1) / 2

// Rotate v by quaternion q (sign +1) or its conjugate (sign -1).
Vec3 rotate(Vec3 v, int sign)
{
    const double qx = state.quat[0] * sign, qy = state.quat[1] * sign, qz = state.quat[2] * sign;
    const double qw = state.quat[3];
    const Vec3 u{qx, qy, qz};
    const Vec3 t = cross(u, v) * 2.0;
    return v + t * qw + cross(u, t);
}
Vec3 body_to_world(Vec3 v) { return rotate(v, quat_sign < 0 ? -1 : 1); }
Vec3 world_to_body(Vec3 v) { return rotate(v, quat_sign < 0 ? 1 : -1); }

// Heading of body +X (world x north, z east), clockwise from north.
double heading()
{
    if (quat_sign == 0) return 0.0;
    const Vec3 bx = body_to_world({1, 0, 0});
    return std::atan2(bx.z, bx.x);
}

// Cockpit parameters ---------------------------------------------------------------------

// Lua -> EFM commands. SH_CMD_PROGRAM 1 hands the actuators to the program; 0 is manual
// flight. On 1 -> 0 the EFM keeps SH_CMD_THROTTLE as the manual throttle (abort: as is;
// landing: 0).
dcs::Param cmd_program("SH_CMD_PROGRAM");
dcs::Param cmd_engines("SH_CMD_ENGINES");   // bit n (value 2^n): engine n lit (ENGINES)
dcs::Param cmd_throttle("SH_CMD_THROTTLE"); // 0..1
dcs::Param cmd_steer("SH_CMD_STEER");       // 0 gimbals hold (centre with all engines off), 1 tilt hold, 2 vector steering
dcs::Param cmd_tilt("SH_CMD_TILT");         // rad, steer 1: tilt toward body +X, roll 0
dcs::Param cmd_dir_x("SH_CMD_DIR_X");       // steer 2: world thrust-axis direction
dcs::Param cmd_dir_y("SH_CMD_DIR_Y");
dcs::Param cmd_dir_z("SH_CMD_DIR_Z");
dcs::Param cmd_max_rate("SH_CMD_MAX_RATE"); // steer 2: rad/s
dcs::Param cmd_wn("SH_CMD_WN");             // steer 2: rad/s
dcs::Param cmd_rcs("SH_CMD_RCS");           // 1: RCS trims the vector steering
dcs::Param cmd_fins("SH_CMD_FINS");         // 1: grid fins out (aero and animation)
dcs::Param cmd_damp("SH_CMD_DAMP");         // artificial pitch/roll damping in flight: 0 off, 1 = 2e8 Nms/rad, scales
dcs::Param cmd_phase("SH_PHASE_ID");        // program phase id (log text)
dcs::Param cmd_yaw_hold("SH_CMD_YAW_HOLD"); // 1: hold heading SH_CMD_YAW (body +X, rad, clockwise from north)
dcs::Param cmd_yaw("SH_CMD_YAW");
dcs::Param cmd_hold("SH_CMD_HOLD");         // 1: catch hold: booster origin pulled to SH_CMD_HOLD_X/Y/Z
dcs::Param cmd_hold_x("SH_CMD_HOLD_X");     //    (world), upright, on SH_CMD_YAW; thrust is visual only
dcs::Param cmd_hold_y("SH_CMD_HOLD_Y");
dcs::Param cmd_hold_z("SH_CMD_HOLD_Z");

// EFM -> Lua state.
dcs::Param st_elapsed("SH_ST_TIME");
dcs::Param st_engage("SH_ST_ENGAGE"); // key A (iCommandPlaneAutopilot) press counter
dcs::Param st_pos[3] = {dcs::Param("SH_ST_POS_X"), dcs::Param("SH_ST_POS_Y"), dcs::Param("SH_ST_POS_Z")};
dcs::Param st_vel[3] = {dcs::Param("SH_ST_VEL_X"), dcs::Param("SH_ST_VEL_Y"), dcs::Param("SH_ST_VEL_Z")};
dcs::Param st_up[3] = {dcs::Param("SH_ST_UP_X"), dcs::Param("SH_ST_UP_Y"), dcs::Param("SH_ST_UP_Z")};
dcs::Param st_aero[3] = {dcs::Param("SH_ST_AERO_X"), dcs::Param("SH_ST_AERO_Y"), dcs::Param("SH_ST_AERO_Z")};
dcs::Param st_quat_ok("SH_ST_QUAT_OK");
dcs::Param st_mass("SH_ST_MASS");
dcs::Param st_fuel("SH_ST_FUEL");
dcs::Param st_external("SH_ST_EXTERNAL");
dcs::Param st_thrust_scale("SH_ST_THRUST_SCALE");
dcs::Param st_density("SH_ST_DENSITY");
dcs::Param st_pressure("SH_ST_PRESSURE");
dcs::Param st_q("SH_ST_Q");
dcs::Param st_vy("SH_ST_VY");           // body-axis vertical speed
dcs::Param st_pitch("SH_ST_PITCH");     // DCS Euler pitch, rad
dcs::Param st_loaded("SH_ST_LOADED");   // posts carrying more than 1e5 N
dcs::Param st_surface("SH_ST_SURFACE"); // terrain height under the booster
dcs::Param st_alt("SH_ST_ALT");         // atmosphere altitude (ed_fm_set_atmosphere)
dcs::Param st_hdg("SH_ST_HDG");         // heading of body +X, rad, clockwise from north (0 until quat_ok)

double engage_count = 0.0;
bool program = false;

// Program commands, read every frame.
struct Commands
{
    std::uint64_t engines = 0; // bit n: engine n lit
    int steer = 0;
    double throttle = 0.0, tilt = 0.0, max_rate = 0.12, wn = 0.5;
    Vec3 dir{0, 1, 0};
    bool rcs = false, fins = false;
    double damp = 1.0; // SH_CMD_DAMP strength
    bool yaw_hold = false, hold = false;
    double yaw = 0.0;
    Vec3 hold_pos{};
};
Commands cmd;

// CockpitBase.dll parameter exports; retried until CockpitBase.dll is loaded.
bool parameters_ready()
{
    static bool resolved_logged = false, missing_logged = false;
    if (dcs::cockpit_parameter_api().ready()) {
        if (!resolved_logged) dcs::log(LOG_CATEGORY, "cockpit params: resolved");
        resolved_logged = true;
        return true;
    }
    if (!missing_logged && dcs::module(L"CockpitBase.dll")) {
        dcs::log(LOG_CATEGORY, "cockpit params: CockpitBase exports missing");
        missing_logged = true;
    }
    return false;
}

void read_commands()
{
    const bool was_program = program;
    program = cmd_program.get() > 0.5;
    cmd.engines = static_cast<std::uint64_t>(std::max(0.0, cmd_engines.get()) + 0.5);
    cmd.throttle = std::clamp(cmd_throttle.get(), 0.0, 1.0);
    cmd.steer = int(cmd_steer.get() + 0.5);
    cmd.tilt = cmd_tilt.get();
    cmd.dir = {cmd_dir_x.get(), cmd_dir_y.get(1.0), cmd_dir_z.get()};
    cmd.max_rate = cmd_max_rate.get(0.12);
    cmd.wn = cmd_wn.get(0.5);
    cmd.rcs = cmd_rcs.get() > 0.5;
    cmd.fins = cmd_fins.get() > 0.5;
    cmd.damp = std::max(0.0, cmd_damp.get(1.0));
    cmd.yaw_hold = cmd_yaw_hold.get() > 0.5;
    cmd.yaw = cmd_yaw.get();
    cmd.hold = cmd_hold.get() > 0.5;
    cmd.hold_pos = {cmd_hold_x.get(), cmd_hold_y.get(), cmd_hold_z.get()};
    phase_id = std::clamp(int(cmd_phase.get() + 0.5), 0, phase_count - 1);
    if (was_program != program) {
        if (!program) throttle = cmd.throttle; // manual flight continues from here
        throttle_step = 0;
        dcs::log(LOG_CATEGORY, "program control %s, throttle %.2f", program ? "on" : "off", throttle);
    }
}

void publish_state()
{
    st_elapsed.set(elapsed);
    st_engage.set(engage_count);
    const double p[3] = {state.position.x, state.position.y, state.position.z};
    const double v[3] = {state.world_velocity.x, state.world_velocity.y, state.world_velocity.z};
    const Vec3 up = body_to_world({0, 1, 0});
    const double u[3] = {up.x, up.y, up.z}, a[3] = {aero_accel.x, aero_accel.y, aero_accel.z};
    for (int i = 0; i < 3; ++i) {
        st_pos[i].set(p[i]);
        st_vel[i].set(v[i]);
        st_up[i].set(u[i]);
        st_aero[i].set(a[i]);
    }
    st_quat_ok.set(quat_sign != 0 ? 1.0 : 0.0);
    st_mass.set(state.mass);
    st_fuel.set(state.fuel);
    st_external.set(state.external_fuel);
    st_thrust_scale.set(thrust_scale);
    st_density.set(state.density);
    st_pressure.set(state.pressure);
    st_q.set(dynamic_pressure);
    st_vy.set(state.velocity.y);
    st_pitch.set(state.euler_pitch);
    int loaded = 0;
    for (int i = 0; i < BASE_POSTS; ++i) loaded += state.contacts[i].force_y > 1.0e5 ? 1 : 0;
    st_loaded.set(loaded);
    st_surface.set(state.surface_height);
    st_alt.set(state.altitude);
    st_hdg.set(heading());
}

// Attitude controllers selected by SH_CMD_STEER ------------------------------------------

// Tilt hold: PD on tilt (pitch plane) and roll, output as gimbal commands.
void steer(double tilt_target, double dt)
{
    const double inner_force = engine_thrust * thrust_scale * throttle
                             * double(lit_count[CENTER] + lit_count[INNER]);
    const double lever = engine_mount_y - state.cg.y; // negative: engines below the CG
    double pitch_cmd = 0.0, roll_cmd = 0.0;
    if (inner_force > 1.0 && std::fabs(lever) > 1.0) {
        constexpr double wn = 0.6, zeta = 0.9;
        // Tilt toward body +X is negative Euler pitch; d(tilt)/dt = -omega_z.
        const double tilt = -state.euler_pitch;
        const double mz = -state.inertia.z * (wn * wn * (tilt_target - tilt) + 2.0 * zeta * wn * state.rates.z);
        const double mx = -state.inertia.x * (wn * wn * state.euler_roll + 2.0 * zeta * wn * state.rates.x);
        // moment_z = -lever * side_x, moment_x = lever * side_z
        const double side_x = std::clamp(-mz / lever / inner_force, -1.0, 1.0);
        const double side_z = std::clamp(mx / lever / inner_force, -1.0, 1.0);
        pitch_cmd = std::clamp(std::asin(side_x) / gimbal_limit, -1.0, 1.0);
        roll_cmd = std::clamp(-std::asin(side_z) / gimbal_limit, -1.0, 1.0);
    }
    const double travel = std::max(0.0, dt) * 4.0; // gimbal actuator, 20 deg/s
    pitch += std::clamp(pitch_cmd - pitch, -travel, travel);
    roll += std::clamp(roll_cmd - roll, -travel, travel);
}

// Vector attitude control: point body +Y (thrust axis) along the world direction d. Torque
// from engine gimbals first, RCS (when allowed) for the rest.
void steer_to(Vec3 d, double dt, double max_rate, double wn, bool use_rcs)
{
    const Vec3 a = body_to_world({0, 1, 0});
    d = unit(d);
    const Vec3 e = cross(a, d);
    const double s = length(e), c = dot(a, d);
    const double angle = std::atan2(s, c);
    const Vec3 axis = s > 1e-6 ? e * (1.0 / s) : body_to_world({1, 0, 0});
    constexpr double zeta = 0.9;
    // Rate-limited PD: commanded rate toward d, damp the rest (no spin about Y).
    const double rate_cmd = std::min(max_rate, wn / (2.0 * zeta) * angle);
    const Vec3 spin = a * dot(state.world_rates, a);
    const Vec3 rate_err = axis * rate_cmd - (state.world_rates - spin);
    const Vec3 alpha_w = rate_err * (2.0 * zeta * wn);
    const Vec3 tb = world_to_body(alpha_w);
    const double mx = state.inertia.x * tb.x, mz = state.inertia.z * tb.z;
    steer_mx = mx; steer_mz = mz;
    // Gimbals: moment_z = -lever*side_x, moment_x = lever*side_z.
    const double gimballed = engine_thrust * thrust_scale * throttle
                           * double(lit_count[CENTER] + lit_count[INNER]);
    const double lever = engine_mount_y - state.cg.y;
    double pitch_cmd = 0.0, roll_cmd = 0.0, gx = 0.0, gz = 0.0;
    if (gimballed > 1.0 && std::fabs(lever) > 1.0) {
        const double side_x = std::clamp(-mz / lever / gimballed, -std::sin(gimbal_limit), std::sin(gimbal_limit));
        const double side_z = std::clamp(mx / lever / gimballed, -std::sin(gimbal_limit), std::sin(gimbal_limit));
        pitch_cmd = std::asin(side_x) / gimbal_limit;
        roll_cmd = -std::asin(side_z) / gimbal_limit;
        gz = -lever * side_x * gimballed;
        gx = lever * side_z * gimballed;
    }
    const double travel = dt * 4.0;
    pitch += std::clamp(pitch_cmd - pitch, -travel, travel);
    roll += std::clamp(roll_cmd - roll, -travel, travel);
    if (use_rcs) {
        // Torque vector limited to rcs_max in any direction.
        rcs_x = mx - gx;
        rcs_z = mz - gz;
        const double r = std::hypot(rcs_x, rcs_z);
        if (r > rcs_max) { rcs_x *= rcs_max / r; rcs_z *= rcs_max / r; }
    } else {
        rcs_x = rcs_z = 0.0;
    }
}

// Aero -----------------------------------------------------------------------------------

// Aero model (the flight program uses the same model for its predictions). Axial drag area:
// hull 64 m^2, 120 m^2 engines-first with the grid fins out. Normal force
// N = q (A_lin sin a cos a + C_dc A_plan sin^2 a): slender-body term (2x base area, plus
// ~70 m^2 grid-fin lift with fins out) and cross-flow theory (cylinder C_dc 1.2 on the
// 70x9 m planform).
constexpr double axial_area_clean = 64.0, axial_area_fins = 120.0;
constexpr double normal_lin_clean = 128.0, normal_lin_fins = 200.0;
constexpr double cross_area = 630.0, cross_cd = 1.2;

// Aero force for air velocity v and thrust axis u (unit), same frame for both.
Vec3 aero_force(Vec3 v, Vec3 u, double rho, bool fins)
{
    const double v_ax = dot(v, u);
    const Vec3 v_cr = v - u * v_ax;
    const double r = 0.5 * rho;
    const double axial = fins ? axial_area_fins : axial_area_clean;
    const double lin = fins ? normal_lin_fins : normal_lin_clean;
    return u * (-r * axial * std::fabs(v_ax) * v_ax)
         + v_cr * (-r * (lin * std::fabs(v_ax) + cross_cd * cross_area * length(v_cr)));
}

// Retropropulsion: the plume ahead of the vehicle shields it from the oncoming flow while
// engines burn into it (aero force factor).
constexpr double plume_aero = 0.3;

// Check the quaternion convention once the booster tilts: body +X pitch from the quaternion
// must match DCS's Euler pitch.
void resolve_quaternion()
{
    if (quat_checked || std::fabs(state.euler_pitch) < 5.0 * deg) return;
    quat_checked = true;
    const double plus = std::asin(std::clamp(rotate({1, 0, 0}, 1).y, -1.0, 1.0));
    const double minus = std::asin(std::clamp(rotate({1, 0, 0}, -1).y, -1.0, 1.0));
    quat_sign = std::fabs(plus - state.euler_pitch) <= std::fabs(minus - state.euler_pitch) ? 1 : -1;
    dcs::log(LOG_CATEGORY, "quaternion convention %+d (euler pitch %.2f, q %.2f, q* %.2f deg)",
             quat_sign, state.euler_pitch / deg, plus / deg, minus / deg);
}

// Flight recorder ---------------------------------------------------------------------------
// One CSV line per simulate frame, from each start callback to release:
// %USERPROFILE%/Saved Games/DCS/Logs/spacex/flight_<date>_<time>.csv. Columns: header line. The flight
// program writes guidance internals to SH_DBG_1..8 (meaning per phase: the flight program).
std::FILE* recorder = nullptr;
dcs::Param dbg[8] = {dcs::Param("SH_DBG_1"), dcs::Param("SH_DBG_2"), dcs::Param("SH_DBG_3"), dcs::Param("SH_DBG_4"),
                     dcs::Param("SH_DBG_5"), dcs::Param("SH_DBG_6"), dcs::Param("SH_DBG_7"), dcs::Param("SH_DBG_8")};
double damage_time = -1.0; // first ed_fm_on_damage of this flight (EFM time), -1 none
int damage_count = 0;
constexpr unsigned arg_damage = 699; // 1 after the first damage of this flight (watchers pause on it)

void recorder_close()
{
    if (recorder) std::fclose(recorder);
    recorder = nullptr;
}

void recorder_open()
{
    recorder_close();
    const wchar_t* home = _wgetenv(L"USERPROFILE");
    if (!home) return;
    std::wstring dir = std::wstring(home) + L"\\Saved Games\\DCS\\Logs\\spacex";
    CreateDirectoryW(dir.c_str(), nullptr);
    SYSTEMTIME now{};
    GetLocalTime(&now);
    wchar_t name[64];
    swprintf(name, 64, L"\\flight_%04u%02u%02u_%02u%02u%02u.csv", now.wYear, now.wMonth, now.wDay,
             now.wHour, now.wMinute, now.wSecond);
    recorder = _wfopen((dir + name).c_str(), L"w");
    if (!recorder) {
        dcs::log(LOG_CATEGORY, "recorder: cannot open %ls%ls", dir.c_str(), name);
        return;
    }
    std::setvbuf(recorder, nullptr, _IOFBF, 1 << 20);
    std::fputs("t,dt,phase,program,x,y,z,vx,vy,vz,up_x,up_y,up_z,fwd_x,fwd_y,fwd_z,wx,wy,wz,mass,fuel,density,pressure,"
               "engines,lit_c,lit_i,lit_o,throttle,steer,dir_x,dir_y,dir_z,max_rate,wn,rcs,fins,hold,yaw_cmd,"
               "gimbal_p,gimbal_r,rcs_mx,rcs_mz,thrust,Fx,Fy,Fz,Mx,My,Mz,aero_ax,aero_ay,aero_az,"
               "post0,post1,post2,pin_l,pin_r,comp0,comp1,comp2,comp_pl,comp_pr,surface,damage,"
               "dbg1,dbg2,dbg3,dbg4,dbg5,dbg6,dbg7,dbg8\n", recorder);
    dcs::log(LOG_CATEGORY, "recorder: %ls%ls", dir.c_str(), name);
}

void record(double dt, bool params)
{
    if (!recorder) return;
    const Vec3 up = body_to_world({0, 1, 0}), fwd = body_to_world({1, 0, 0});
    const Contact* c = state.contacts;
    std::fprintf(recorder,
        "%.4f,%.5f,%d,%d,%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.1f,%.1f,"
        "%.5f,%.1f,%.0f,%d,%d,%d,%.4f,%d,%.5f,%.5f,%.5f,%.3f,%.3f,%d,%d,%d,%.4f,%.4f,%.4f,%.0f,%.0f,%.0f,"
        "%.0f,%.0f,%.0f,%.0f,%.0f,%.0f,%.4f,%.4f,%.4f,%.0f,%.0f,%.0f,%.0f,%.0f,%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,%d",
        elapsed, dt, phase_id, int(program), state.position.x, state.position.y, state.position.z,
        state.world_velocity.x, state.world_velocity.y, state.world_velocity.z, up.x, up.y, up.z, fwd.x, fwd.y, fwd.z,
        state.rates.x, state.rates.y, state.rates.z, state.mass, state.fuel, state.density, state.pressure,
        double(cmd.engines), lit_count[CENTER], lit_count[INNER], lit_count[OUTER], throttle, cmd.steer,
        cmd.dir.x, cmd.dir.y, cmd.dir.z, cmd.max_rate, cmd.wn, int(cmd.rcs), int(cmd.fins), int(cmd.hold), cmd.yaw,
        pitch, roll, rcs_x, rcs_z, thrust_total, force_x, force_y, force_z, moment_x, moment_y, moment_z,
        aero_accel.x, aero_accel.y, aero_accel.z, c[0].force_y, c[1].force_y, c[2].force_y, c[3].force_y,
        c[4].force_y, c[0].compression, c[1].compression, c[2].compression, c[3].compression, c[4].compression,
        state.surface_height, damage_count);
    for (const dcs::Param& p : dbg) std::fprintf(recorder, ",%.5f", params ? p.get() : 0.0);
    std::fputc('\n', recorder);
    static double next_flush = 0.0;
    if (elapsed >= next_flush || elapsed < next_flush - 2.0) {
        next_flush = elapsed + 1.0;
        std::fflush(recorder);
    }
}

void reset()
{
    recorder_open();
    damage_time = -1.0;
    damage_count = 0;
    throttle = 0.0;
    throttle_step = 0;
    pitch = roll = rudder = 0.0;
    pitch_axis = roll_axis = 0.0;
    key_pitch_up = key_pitch_down = key_roll_left = key_roll_right = false;
    draw_args_size = 0;
    mass_logs = 0;
    last_mass_logged = -1.0;
    elapsed = next_sample = next_touch_log = 0.0;
    burned = mass_flow = 0.0;
    brakes = false;
    force_x = force_y = force_z = 0.0;
    moment_x = moment_y = moment_z = 0.0;
    program = false;
    cmd = Commands{};
    phase_id = 0;
    thrust_seen = post_valid = false;
    pad_mx = pad_mz = 0.0;
    for (double& r : post_rate) r = 0.0;
    for (Contact& c : state.contacts) c = Contact{};
    quat_sign = 1;
    quat_checked = false;
    rcs_x = rcs_z = 0.0;
    steer_mx = steer_mz = 0.0;
    for (double& f : fin_cmd) f = 0.0;
    for (bool& group : lit) group = false;
    for (bool& group : ring_on) group = true;
    dcs::reset_parameters();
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
    speed_patch::set(true);
    afterburner_patch::set(true);
}

void cold_start()
{
    reset();
    dcs::log(LOG_CATEGORY, "cold start");
}

void hot_start()
{
    reset();
    dcs::log(LOG_CATEGORY, "hot start");
}

void air_start()
{
    reset();
    dcs::log(LOG_CATEGORY, "air start");
}

// Fuel mass already added belongs to the DCS object, so the bookkeeping clears only when
// that object goes away: start callbacks can follow the first ed_fm_change_mass cycle and
// resetting there adds the fuel twice.
void release()
{
    reported_fuel = reported_external = 0.0;
    speed_patch::set(false);
    afterburner_patch::set(false);
    recorder_close();
    dcs::log(LOG_CATEGORY, "release");
}

// DCS inputs -----------------------------------------------------------------------------

void set_mass_state(double m, double x, double y, double z, double ix, double iy, double iz)
{
    state.mass = m;
    state.cg = {x, y, z};
    if (ix > 0.0) state.inertia.x = ix;
    if (iy > 0.0) state.inertia.y = iy;
    if (iz > 0.0) state.inertia.z = iz;
    if ((last_mass_logged < 0 || std::fabs(m - last_mass_logged) >= 100000.0) && mass_logs++ < 12) {
        last_mass_logged = m;
        dcs::log(LOG_CATEGORY,
                 "mass kg=%.0f CG=(%.2f,%.2f,%.2f) I=(%.3g,%.3g) internal_kg=%.0f external_kg=%.0f",
                 m, x, y, z, ix, iz, state.fuel, state.external_fuel);
    }
}

// One stage store on station 1.
void set_external_fuel(int station, double amount, double x, double y, double z)
{
    state.external_fuel = amount;
    state.external_pos = {x, y, z};
    dcs::log(LOG_CATEGORY, "external fuel station=%d kg=%.0f at=(%.2f,%.2f,%.2f)", station, amount, x, y, z);
}

void suspension_feedback(int index, const ed_fm_suspension_info* info)
{
    if (index < 0 || index >= POSTS || !info) return;
    Contact& c = state.contacts[index];
    c.force_y = info->acting_force[1];
    c.compression = info->struct_compression;
    c.integrity = info->integrity_factor;
    c.x = info->acting_force_point[0];
    c.z = info->acting_force_point[2];
}

// DCS damage to an airframe element (ed_fm_on_damage): logged with the frame state; the first one sets
// arg_damage.
void damage(int element, double integrity)
{
    if (damage_time < 0.0) damage_time = elapsed;
    ++damage_count;
    const Vec3 up = body_to_world({0, 1, 0});
    const Contact* c = state.contacts;
    dcs::log(LOG_CATEGORY,
        "damage #%d t=%.4f element=%d integrity=%.3f pos=(%.2f,%.2f,%.2f) vel=(%.2f,%.2f,%.2f) up=(%.4f,%.4f,%.4f) "
        "posts F=(%.0f,%.0f,%.0f) pins F=(%.0f,%.0f) phase=%s",
        damage_count, elapsed, element, integrity, state.position.x, state.position.y, state.position.z,
        state.world_velocity.x, state.world_velocity.y, state.world_velocity.z, up.x, up.y, up.z,
        c[0].force_y, c[1].force_y, c[2].force_y, c[3].force_y, c[4].force_y, phase_name[phase_id]);
    if (recorder) std::fflush(recorder);
}

// Input and simulation -------------------------------------------------------------------

void command(int command, float value)
{
    switch (command) {
    // Axes move the gimbals directly in manual mode; keys slew them.
    case 2001:
        pitch_axis = std::clamp(double(value), -1.0, 1.0);
        if (!program) pitch = pitch_axis;
        break;
    case 2002:
        roll_axis = std::clamp(double(value), -1.0, 1.0);
        if (!program) roll = roll_axis;
        break;
    case 2003: rudder = std::clamp(double(value), -1.0, 1.0); break;
    // Base keyboard profile sends start/stop commands, not the 2001/2002 axes.
    case 193: key_pitch_down = true; break;
    case 194: key_pitch_down = false; break;
    case 195: key_pitch_up = true; break;
    case 196: key_pitch_up = false; break;
    case 197: key_roll_left = true; break;
    case 198: key_roll_left = false; break;
    case 199: key_roll_right = true; break;
    case 200: key_roll_right = false; break;
    case 2004: if (!program) throttle = std::clamp((1.0 - double(value)) * 0.5, 0.0, 1.0); break;
    case 66: if (!program) throttle = std::min(1.0, throttle + 0.05); break;
    case 67: if (!program) throttle = std::max(0.0, throttle - 0.05); break;
    case 1032: throttle_step = 1; break;
    case 1033: throttle_step = -1; break;
    case 1034: throttle_step = 0; break;
    // iCommandPlaneAutopilot: the flight program engages or aborts on each press;
    // the EFM only counts presses.
    case 62: engage_count += 1.0; break;
    // Ring toggles, manual mode only: reuse unused engine-start commands.
    case 311: ring_on[CENTER] = !ring_on[CENTER]; break; // iCommandLeftEngineStart
    case 312: ring_on[INNER] = !ring_on[INNER]; break;   // iCommandRightEngineStart
    case 309: ring_on[OUTER] = !ring_on[OUTER]; break;   // iCommandEnginesStart
    case 74: brakes = true; break;
    case 75: brakes = false; break;
    default: break;
    }
}

void simulate(double dt)
{
    dt = std::max(0.0, dt);
    elapsed += dt;
    const bool params = parameters_ready();
    if (params) read_commands();
    const double ax = state.velocity.x - state.wind.x;
    const double ay = state.velocity.y - state.wind.y;
    const double az = state.velocity.z - state.wind.z;
    const double speed = std::sqrt(ax * ax + ay * ay + az * az);
    dynamic_pressure = 0.5 * state.density * speed * speed;
    thrust_scale = isp_vac / isp_sl
                 - (isp_vac / isp_sl - 1.0) * std::min(1.0, state.pressure / sea_level_pressure);

    if (!program) {
        if (throttle_step) throttle = std::clamp(throttle + throttle_step * dt * 0.25, 0.0, 1.0);
        for (int n = 0; n < ENGINES; ++n) engine_lit[n] = ring_on[group_of(n)] && throttle > 0.0;
        count_lit();
        const double pitch_target = std::clamp(pitch_axis + double(key_pitch_up) - double(key_pitch_down), -1.0, 1.0);
        const double roll_target = std::clamp(roll_axis + double(key_roll_right) - double(key_roll_left), -1.0, 1.0);
        const double travel = dt * 3.0;
        pitch += std::clamp(pitch_target - pitch, -travel, travel);
        roll += std::clamp(roll_target - roll, -travel, travel);
        rcs_x = rcs_z = 0.0;
    } else {
        throttle = cmd.throttle;
        for (int n = 0; n < ENGINES; ++n) engine_lit[n] = ((cmd.engines >> n) & 1u) != 0;
        count_lit();
        if (cmd.steer == 1) steer(cmd.tilt, dt);
        else if (cmd.steer == 2 && quat_sign != 0) steer_to(cmd.dir, dt, cmd.max_rate, cmd.wn, cmd.rcs);
        else if (cmd.steer == 0 && lit_count[CENTER] + lit_count[INNER] + lit_count[OUTER] == 0) {
            // Gimbals hold while engines burn; with every engine off they return to centre.
            const double travel = dt * 4.0;
            pitch -= std::clamp(pitch, -travel, travel);
            roll -= std::clamp(roll, -travel, travel);
        }
        if (!(cmd.steer == 2 && cmd.rcs)) rcs_x = rcs_z = 0.0;
    }

    // Empty tanks flame every engine out.
    if (state.fuel <= 0.0) {
        for (bool& engine : engine_lit) engine = false;
        count_lit();
    }
    const double running = double(lit_count[CENTER] + lit_count[INNER] + lit_count[OUTER]);
    const double flow = engine_mass_flow * running * throttle;
    const double used = std::min(state.fuel, flow * dt);
    state.fuel -= used;
    burned += used;
    mass_flow = flow;

    // Gimbal cone: at most gimbal_limit in any direction (not per axis).
    {
        const double g = std::hypot(pitch, roll);
        if (g > 1.0) { pitch /= g; roll /= g; }
    }
    // Match the EDM parent order: pitch about Blender +Y, then roll about Blender +X. Body
    // coordinates map Blender (X,Y,Z) -> DCS (X,Z,-Y). Inverting the roll animation gives
    // positive pilot roll a positive DCS-body X moment when the engines push laterally
    // below the CG.
    const double a = pitch * gimbal_limit;
    const double b = -roll * gimbal_limit;
    const double per_engine = engine_thrust * thrust_scale * throttle;
    const double gimballed = per_engine * double(lit_count[CENTER] + lit_count[INNER]);
    const double fixed = per_engine * double(lit_count[OUTER]);
    thrust_total = gimballed + fixed;
    const double side_x = gimballed * std::sin(a) * std::cos(b);
    const double side_z = gimballed * std::sin(b);
    const bool fins_out = program && cmd.fins;
    // Engines burning into the flow (air arrives from below the base).
    const bool retro_burn = thrust_total > 0.0 && ay < 0.0;
    const Vec3 aero = aero_force({ax, ay, az}, {0, 1, 0}, state.density * (retro_burn ? plume_aero : 1.0), fins_out);
    force_x = side_x + aero.x;
    force_y = fixed + gimballed * std::cos(a) * std::cos(b) + aero.y;
    force_z = side_z + aero.z;
    aero_accel = quat_sign != 0 ? body_to_world(aero) * (1.0 / std::max(state.mass, 1.0)) : Vec3{0, 0, 0};
    // Grid fins (visual): a torque demand (mx, mz) needs a lateral force at the top
    // (Fx, Fz) ~ (-mz, mx); each fin deflects by that force along its tangential direction.
    // Blender (x,y,z) -> DCS body (x,z,-y).
    for (int i = 0; i < 4; ++i) {
        double target = 0.0;
        if (fins_out) {
            const double tx = -std::sin(fin_azimuth[i]), tz = -std::cos(fin_azimuth[i]);
            target = std::clamp((tx * -steer_mz + tz * steer_mx) / fin_torque_ref, -1.0, 1.0);
        }
        fin_cmd[i] += std::clamp(target - fin_cmd[i], -2.0 * dt, 2.0 * dt);
    }
    // r x F about the current CG. Applying the resultant force at the CG above and its
    // offset as a moment avoids double-counting thrust torque.
    const double lever = engine_mount_y - state.cg.y;
    // The program's return phases control attitude themselves (gimbals + RCS) and switch
    // the artificial damping off (SH_CMD_DAMP 0); it would fight the flip. On the ground
    // only suspension and gravity act.
    const bool rcs_on = program && cmd.steer == 2 && cmd.rcs;
    bool on_ground = false;
    for (int i = 0; i < BASE_POSTS; ++i) on_ground = on_ground || state.contacts[i].force_y > 1.0e4;
    const double damping = on_ground ? 0.0 : 2.0e8 * (program ? cmd.damp : 1.0);
    damp_x = -damping * state.rates.x;
    damp_z = -damping * state.rates.z;
    moment_x = lever * side_z + damp_x + (rcs_on ? rcs_x : 0.0);
    moment_y = -1.0e7 * state.rates.y;
    moment_z = -lever * side_x + damp_z + (rcs_on ? rcs_z : 0.0);
    if (thrust_total > 0.0) thrust_seen = true;
    bool all_loaded = true;
    for (int i = 0; i < BASE_POSTS; ++i) all_loaded = all_loaded && state.contacts[i].force_y > 1.0e4;
    pad_mx = pad_mz = 0.0;
    if (!thrust_seen && all_loaded && dt > 0.0) {
        const Contact* posts = state.contacts;
        double mean = 0.0;
        for (int i = 0; i < 3; ++i) {
            if (post_valid) {
                const double raw = (posts[i].compression - post_prev[i]) / dt;
                post_rate[i] += (raw - post_rate[i]) * std::min(1.0, dt / pad_rate_filter);
            }
            post_prev[i] = posts[i].compression;
            mean += post_rate[i] / 3.0;
        }
        if (!post_valid)
            dcs::log(LOG_CATEGORY,
                     "pad damper on: posts (x,z) = (%.2f,%.2f) (%.2f,%.2f) (%.2f,%.2f) CG=(%.2f,%.2f,%.2f)",
                     posts[0].x, posts[0].z, posts[1].x, posts[1].z, posts[2].x, posts[2].z,
                     state.cg.x, state.cg.y, state.cg.z);
        post_valid = true;
        // A compressing post pushes the body up at its contact point: F = (0, Fy, 0) at
        // r = point - CG gives r x F = (-r.z Fy, 0, r.x Fy).
        for (int i = 0; i < 3; ++i) {
            const double fy = pad_damper * (post_rate[i] - mean);
            pad_mx += -(posts[i].z - state.cg.z) * fy;
            pad_mz += (posts[i].x - state.cg.x) * fy;
        }
        moment_x += pad_mx;
        moment_z += pad_mz;
    } else {
        post_valid = false;
        for (double& r : post_rate) r = 0.0;
    }
    // Yaw hold (catch descent and hold): torque about body +Y toward SH_CMD_YAW. Positive
    // body-Y rotation turns +X from north toward west, so the heading rate is -rate_y.
    const bool hold_on = program && cmd.hold && quat_sign != 0;
    if (program && (cmd.yaw_hold || hold_on) && quat_sign != 0) {
        const double wn = hold_on ? hold_att_wn : yaw_wn;
        const double err = std::remainder(cmd.yaw - heading(), 2.0 * pi);
        moment_y = -state.inertia.y * (wn * wn * err + 2.0 * wn * state.rates.y);
    }
    // Catch hold: the chopsticks carry the booster. A critically damped spring pulls the
    // model origin to SH_CMD_HOLD_* (acceleration capped at hold_acc_max on top of gravity)
    // and holds it upright; engine thrust, gimbal and RCS moments are not applied (flames
    // stay visual).
    hold_err = 0.0;
    if (hold_on) {
        const Vec3 e = cmd.hold_pos - state.position;
        hold_err = length(e);
        Vec3 acc = e * (hold_wn * hold_wn) - state.world_velocity * (2.0 * hold_wn);
        const double l = length(acc);
        if (l > hold_acc_max) acc = acc * (hold_acc_max / l);
        acc.y += g0;
        const Vec3 f = world_to_body(acc * state.mass);
        force_x = f.x + aero.x;
        force_y = f.y + aero.y;
        force_z = f.z + aero.z;
        const Vec3 up = body_to_world({0, 1, 0});
        const Vec3 theta = cross(up, Vec3{0, 1, 0});
        const Vec3 spin = up * dot(state.world_rates, up);
        const Vec3 alpha = theta * (hold_att_wn * hold_att_wn) - (state.world_rates - spin) * (2.0 * hold_att_wn);
        const Vec3 tb = world_to_body(alpha);
        moment_x = state.inertia.x * tb.x;
        moment_z = state.inertia.z * tb.z;
        rcs_x = rcs_z = 0.0;
        const double travel = dt * 1.0;
        pitch -= std::clamp(pitch, -travel, travel);
        roll -= std::clamp(roll, -travel, travel);
    }
    // Caught on the pins (posts PIN_L/R carry load): the closed arms clamp the booster, so it does not
    // swing about the pins. Critically damped attitude spring toward vertical, about the pins: inertia
    // I_cg + m * (pin height above the CG)^2.
    const bool pinned = state.contacts[3].force_y > 1.0e5 || state.contacts[4].force_y > 1.0e5;
    if (pinned && !hold_on && quat_sign != 0) {
        const double arm = pin_y - state.cg.y;
        const double ix = state.inertia.x + state.mass * arm * arm, iz = state.inertia.z + state.mass * arm * arm;
        const Vec3 up = body_to_world({0, 1, 0});
        const Vec3 theta = cross(up, Vec3{0, 1, 0});
        const Vec3 spin = up * dot(state.world_rates, up);
        const Vec3 alpha = theta * (clamp_wn * clamp_wn) - (state.world_rates - spin) * (2.0 * clamp_wn);
        const Vec3 tb = world_to_body(alpha);
        moment_x = ix * tb.x;
        moment_z = iz * tb.z;
    }
    resolve_quaternion();
    if (params) publish_state();
    record(dt, params);

    const Contact* posts = state.contacts;
    // Touchdown diagnostics: 20 Hz in the last 40 m of a powered landing (final/done
    // phases) and after.
    const double agl_now = state.position.y - origin_y - state.surface_height; // engine exits above ground
    if ((phase_id == 9 || phase_id == 10) && thrust_seen && agl_now < 40.0 && elapsed >= next_touch_log) {
        next_touch_log = elapsed + 0.05;
        dcs::log(LOG_CATEGORY,
            "touch t=%.2f %s agl=%.2f vy=%.2f vh=%.2f tilt=%.2fdeg rate=(%.3f,%.3f)deg/s "
            "thrust=%.1fMN gimbalM=(%.1f,%.1f) dampM=(%.1f,%.1f) rcsM=(%.1f,%.1f)MNm "
            "F=(%.1f,%.1f,%.1f)MN comp=(%.3f,%.3f,%.3f)",
            elapsed, phase_name[phase_id], agl_now, state.world_velocity.y, length(horizontal(state.world_velocity)),
            std::acos(std::clamp(body_to_world({0, 1, 0}).y, -1.0, 1.0)) / deg,
            state.rates.x / deg, state.rates.z / deg, thrust_total / 1e6,
            lever * side_z / 1e6, -lever * side_x / 1e6, damp_x / 1e6, damp_z / 1e6,
            (rcs_on ? rcs_x : 0.0) / 1e6, (rcs_on ? rcs_z : 0.0) / 1e6,
            posts[0].force_y / 1e6, posts[1].force_y / 1e6, posts[2].force_y / 1e6,
            posts[0].compression, posts[1].compression, posts[2].compression);
    }

    if (elapsed >= next_sample && elapsed < 900.0) {
        next_sample = elapsed + (elapsed < 20.0 || phase_id == 9 ? 1.0 : 5.0);
        const Vec3 up_axis = body_to_world({0, 1, 0});
        dcs::log(LOG_CATEGORY,
            "sample t=%.1f %s prog=%d h=%.0f agl=%.0f q=%.0f mass=%.0f internal=%.0f external=%.0f "
            "engines=%.0f throttle=%.3f Fy=%.1fMN vy=%.1f vx=%.1f wv=(%.0f,%.0f,%.0f) "
            "tilt=%.1f axis_up=%.2f cmd=%.1f gimbal=(%.2f,%.2f) rcs=(%.1f,%.1f)MNm "
            "lean=%.3fdeg posts F=(%.2f,%.2f,%.2f)MN comp=(%.4f,%.4f,%.4f) padM=(%.2f,%.2f)MNm pad=%d "
            "hdg=%.1f hold=%d hold_err=%.2f",
            elapsed, phase_name[phase_id], int(program), state.altitude,
            state.position.y - origin_y - state.surface_height,
            dynamic_pressure, state.mass, state.fuel, state.external_fuel, running, throttle, force_y / 1e6,
            state.velocity.y, state.velocity.x,
            state.world_velocity.x, state.world_velocity.y, state.world_velocity.z,
            -state.euler_pitch / deg, up_axis.y, cmd.tilt / deg, pitch, roll,
            rcs_x / 1e6, rcs_z / 1e6, std::hypot(state.euler_pitch, state.euler_roll) / deg,
            posts[0].force_y / 1e6, posts[1].force_y / 1e6, posts[2].force_y / 1e6,
            posts[0].compression, posts[1].compression, posts[2].compression,
            pad_mx / 1e6, pad_mz / 1e6, int(post_valid),
            heading() / deg, int(program && cmd.hold), hold_err);
    }
}

// Outputs --------------------------------------------------------------------------------

Vec3 force()
{
    return {force_x, force_y, force_z};
}

Vec3 moment()
{
    return {moment_x, moment_y, moment_z};
}

// Called in a loop after simulate until it returns false. Positive delta_mass adds mass at
// the given body position.
bool change_mass(double& delta_mass, double& x, double& y, double& z,
                 double& moi_x, double& moi_y, double& moi_z)
{
    moi_x = moi_y = moi_z = 0.0;
    if (std::fabs(state.fuel - reported_fuel) > 0.5) {
        delta_mass = state.fuel - reported_fuel;
        reported_fuel = state.fuel;
        x = 0.0; y = internal_fuel_y; z = 0.0;
        return true;
    }
    if (std::fabs(state.external_fuel - reported_external) > 0.5) {
        delta_mass = state.external_fuel - reported_external;
        reported_external = state.external_fuel;
        x = state.external_pos.x; y = state.external_pos.y + external_fuel_dy; z = state.external_pos.z;
        return true;
    }
    return false;
}

void draw_args(float* args, std::size_t size)
{
    if (!draw_args_size) dcs::log(LOG_CATEGORY, "exterior draw-argument buffer size=%zu", size);
    draw_args_size = size;
    // The 13 engines share neutral axes; the X pivot follows the Y pivot. These values
    // exactly match the thrust-vector angles in simulate().
    for (unsigned i = 0; i < 13; ++i) {
        const unsigned a = 600 + 2 * i;
        if (size > a + 1) {
            args[a] = static_cast<float>(pitch);
            args[a + 1] = static_cast<float>(-roll);
        }
    }
    for (unsigned i = 0; i < 4; ++i) if (size > 630 + i) args[630 + i] = static_cast<float>(fin_cmd[i]);
    // Exhaust flames (descriptor engines_nozzles). Arguments 29 = engine 1 = centre 3 and 28 =
    // engine 2 = inner 10 + outer 20; afterburner_patch gives each nozzle its own level instead
    // (engine n = entry n+1). 0..1 scales the flame; a visible minimum
    // stays while a group burns.
    if (size > 29) {
        const bool burning = state.fuel > 0.0 && throttle > 0.0;
        const float flame = static_cast<float>(0.3 + 0.7 * throttle);
        args[29] = burning && lit[CENTER] ? flame : 0.0f;
        args[28] = burning && (lit[INNER] || lit[OUTER]) ? flame : 0.0f;
        float levels[ENGINES];
        for (int n = 0; n < ENGINES; ++n) levels[n] = burning && engine_lit[n] ? flame : 0.0f;
        afterburner_patch::update(args, levels, ENGINES);
    }
    if (size > arg_damage) args[arg_damage] = damage_count > 0 ? 1.0f : 0.0f;
    // Cockpit bridge (telemetry overlay).
    if (size > arg_engine_lit + ENGINES - 1) {
        for (int n = 0; n < ENGINES; ++n)
            args[arg_engine_lit + n] = engine_lit[n] && throttle > 0.0 ? 1.0f : 0.0f;
    }
    if (size > arg_fuel) {
        args[arg_fuel] = static_cast<float>(std::clamp(state.fuel / booster_fuel_max, 0.0, 1.0));
    }
    if (size > arg_rcs + 1) {
        const bool rcs_on = program && cmd.steer == 2 && cmd.rcs;
        auto half = [](double v) { return static_cast<float>((std::clamp(v, -1.0, 1.0) + 1.0) * 0.5); };
        args[arg_throttle] = thrust_total > 0.0 ? static_cast<float>(throttle) : 0.0f;
        args[arg_thrust] = static_cast<float>(std::clamp(thrust_total / 80.0e6, 0.0, 1.0));
        args[arg_gimbal] = half(pitch);
        args[arg_gimbal + 1] = half(roll);
        args[arg_rcs] = half(rcs_on ? rcs_x / rcs_max : 0.0);
        args[arg_rcs + 1] = half(rcs_on ? rcs_z / rcs_max : 0.0);
    }
}

double param(unsigned index)
{
    if (index >= ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT &&
        index < ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT + 10 * POSTS) {
        const unsigned field = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) % 10;
        if (field == 0) return 1.0; // legs, not wheels: always fully braked
        if (field == 1 || field == 3) return 1.0; // fixed-down virtual posts
        return 0.0;
    }
    // Engine 1 (parameter block 100) = centre 3; engine 2 (block 200) = inner 10 + outer 20,
    // matching the descriptor nozzle groups.
    const unsigned engine = index / 100;
    if (engine == 1 || engine == 2) {
        const double count = engine == 1 ? double(lit_count[CENTER])
                                         : double(lit_count[INNER] + lit_count[OUTER]);
        const bool running = state.fuel > 0.0 && count > 0.0 && throttle > 0.0;
        const unsigned field = index - engine * 100;
        if (field == ED_FM_ENGINE_1_RPM - 100) return running ? 20.0 + 80.0 * throttle : 0.0;
        if (field == ED_FM_ENGINE_1_RELATED_RPM - 100) return running ? 0.2 + 0.8 * throttle : 0.0;
        if (field == ED_FM_ENGINE_1_THRUST - 100)
            return running ? engine_thrust * thrust_scale * throttle * count : 0.0;
        if (field == ED_FM_ENGINE_1_RELATED_THRUST - 100) return running ? throttle : 0.0;
    }
    return 0.0;
}
}
