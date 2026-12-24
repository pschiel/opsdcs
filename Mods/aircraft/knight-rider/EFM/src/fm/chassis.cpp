/*
 * fm/chassis.cpp - KITT: drive force, air, steering angle and the stability help, see chassis.h.
 */

#include "fm/chassis.h"

#include "dcs/dcs.h"
#include "fm/tunable.h"

#include <algorithm>
#include <cmath>

namespace kitt::chassis
{
namespace
{
using aircraft::state;

constexpr double PI = 3.14159265358979323846;
constexpr double G = 9.81;

// Geometry: FM/config.lua and KITT.lua
constexpr double REAR_X = -1.3882;               // m, rear axle
constexpr double TRACK = 1.549;                  // m, between the left and right wheels
constexpr double TRAVEL[WHEELS] = {0.180, 0.180, 0.200, 0.200}; // m, strut travel (physics_travel in FM/config.lua)
constexpr double STEER_ANGLE = 35.0 * PI / 180.0; // rad at full steering (wheel_steering_angle_max in KITT.lua)
constexpr double FALLBACK_MASS = 1700.0;         // kg, before DCS sends the mass
constexpr double LOAD = 1.0;                     // N: a wheel with more vertical force touches the ground

// Tuning values: Cockpit/Scripts/efm_settings.lua (tunable.h)
Tunable assist{"KITT_EFM_ASSIST"};
Tunable traction{"KITT_EFM_TRACTION"};
Tunable spin_grip{"KITT_EFM_SPIN_GRIP"};
Tunable traction_control{"KITT_EFM_TRACTION_CONTROL"};
Tunable drag_area{"KITT_EFM_DRAG_AREA"};
Tunable side_area{"KITT_EFM_SIDE_AREA"};
Tunable downforce{"KITT_EFM_DOWNFORCE"};
Tunable arb_front{"KITT_EFM_ARB_FRONT"};
Tunable arb_rear{"KITT_EFM_ARB_REAR"};
Tunable roll_damping{"KITT_EFM_ROLL_DAMPING"};
Tunable pitch_damping{"KITT_EFM_PITCH_DAMPING"};
Tunable anti_squat{"KITT_EFM_ANTI_SQUAT"};
Tunable low_cg{"KITT_EFM_LOW_CG"};
Tunable guard{"KITT_EFM_TOPPLE_GUARD"};
Tunable guard_start{"KITT_EFM_TOPPLE_START"};
Tunable steer_speed{"KITT_EFM_STEER_SPEED"};
Tunable steer_grip{"KITT_EFM_STEER_GRIP"};
Tunable yaw_assist{"KITT_EFM_YAW_ASSIST"};
Tunable yaw_max_g{"KITT_EFM_YAW_MAX_G"};
Tunable brake_rear{"KITT_EFM_BRAKE_REAR"};
Tunable abs_level{"KITT_EFM_ABS"};
Tunable air_level{"KITT_EFM_AIR_LEVEL"};
Tunable land_cushion{"KITT_EFM_LAND_CUSHION"};
Tunable slide_drive{"KITT_EFM_SLIDE_DRIVE"};
Tunable drift_time{"KITT_EFM_DRIFT_TIME"};
Tunable brake_help{"KITT_EFM_BRAKE_HELP"};


constexpr double WHEELBASE = 1.1768 - REAR_X;    // m
constexpr double FRONT_X = 1.1768;               // m, front axle
constexpr double STEER_MIN = 0.5 * PI / 180.0;   // rad: the grip limit never goes below this
constexpr double YAW_MIN_SPEED = 3.0;            // m/s
constexpr double SPIN_START = 0.5;               // drive request above the traction (x traction) where spin starts
constexpr double SPIN_RANGE = 1.0;               // ... and how much more for full spin
constexpr double LOAD_TIME = 0.1;                // s: rear load for the traction, smoothed (the wheels bounce)
double rear_load = 0.0;                          // N, smoothed
constexpr double SPIN_UP_TIME = 0.15, SPIN_DOWN_TIME = 0.3; // s to 63%
// Yaw assist: full up to this slip angle of the car, none from YAW_SLIP_END (sideways or spinning, the yaw rate the
// steering asks for means nothing)
constexpr double YAW_SLIP_START = 30.0 * PI / 180.0, YAW_SLIP_END = 60.0 * PI / 180.0;
double drift = 0.0;                              // drift window, 0..1: from the release of the handbrake
double rpm_spin = 0.0;                           // wheelspin for the engine RPM, 0..1
constexpr double BRAKE_HELP_SPEED = 1.0;         // m/s: below, the brake help fades out (no jitter at standstill)
bool was_handbrake = false;
double spin = 0.0;                               // wheelspin of the rear wheels, 0..1
// Air leveling: about 4 rad/s in roll and 1.5 rad/s in pitch, about 0.8 of critical damping (inertia: FM/config.lua)
constexpr double AIR_ROLL_SPRING = 9600.0, AIR_ROLL_DAMPING = 3800.0;    // N*m/rad, N*m*s/rad
constexpr double AIR_PITCH_SPRING = 6000.0, AIR_PITCH_DAMPING = 6000.0;  // weak spring: mostly holds the pitch
constexpr double AIR_YAW_DAMPING = 3000.0;
constexpr double CUSHION_MAX = 4.0 * G;          // m/s^2
constexpr double GROUND_RATE_TIME = 0.1;         // s: smoothing of how fast the ground under the car rises or falls
double last_surface = 0.0, ground_rate = 0.0;    // m, m/s (+ = rising): the ground under the car
bool surface_known = false;
// ABS: tire values of FM/config.lua (wheel_static_friction_factor, wheel_radius, wheel_brake_moment_max)
constexpr double STATIC_FRICTION = 1.0, WHEEL_RADIUS = 0.3175, BRAKE_MOMENT_MAX = 2000.0;
constexpr double ABS_LOAD_TIME = 0.05;           // s: wheel load, smoothed (the wheels bounce)
double wheel_load[WHEELS] = {};                  // N, smoothed
double abs_limit[WHEELS] = {1.0, 1.0, 1.0, 1.0}; // largest relative brake moment per wheel
constexpr double WHEEL_BOTTOM = 0.08;            // m: extended tires below the model origin (rest_compression)
const dcs::Param wings_param{"KITT_WINGS"};       // Systems/Wings.lua: 1 = open (flying mode, later)

Vec3 total_force, total_moment;
double steer = 0.0; // rad
double rear_brake = 0.7;
Diagnostics diag;
bool invalid_logged = false;

bool finite(const Vec3& v) { return std::isfinite(v.x) && std::isfinite(v.y) && std::isfinite(v.z); }
double sign(double v) { return v > 0.0 ? 1.0 : v < 0.0 ? -1.0 : 0.0; }
}

bool on_ground(int wheel)
{
    if (wheel < 0 || wheel >= WHEELS) return false;
    const aircraft::Wheel& w = state.wheels[wheel];
    return w.received && w.force.y > LOAD;
}

void reset()
{
    total_force = total_moment = {};
    steer = 0.0;
    spin = 0.0;
    drift = 0.0;
    rpm_spin = 0.0;
    ground_rate = 0.0;
    surface_known = false;
    was_handbrake = false;
    rear_load = 0.0;
    for (int i = 0; i < WHEELS; ++i) {
        wheel_load[i] = 0.0;
        abs_limit[i] = 1.0;
    }
    diag = {};
    invalid_logged = false;
}

void simulate(double dt, double drive_request, double steering, double traction_scale, bool pitch_free,
              bool roll_free, bool handbrake, double brake)
{
    const double mass = state.mass > 100.0 ? state.mass : FALLBACK_MASS;
    const Vec3& cg = state.cg;
    const Vec3& v = state.velocity;
    const Vec3& w = state.rates;
    const bool help = assist.value() > 0.5;
    diag = {};

    // Speed of the wheels and slip of the car
    diag.speed = v.x;
    diag.slip_angle = std::hypot(v.x, v.z) > 1.0 ? std::atan2(v.z, std::abs(v.x)) : 0.0;

    // Steering: less angle with speed, so a full input at speed does not throw the car over
    const double vs = steer_speed.value();
    const double ratio = vs > 0.0 ? v.x / vs : 0.0;
    double limit = STEER_ANGLE / (1.0 + ratio * ratio);
    const double grip = steer_grip.value();
    if (grip > 0.0 && v.x * v.x > 1.0) limit = std::min(limit, std::max(STEER_MIN, grip * G * WHEELBASE / (v.x * v.x)));
    // Direction of travel of the front axle (+ = to the right of the nose); steering towards it is countersteer
    const double front_vz = v.z - w.y * (FRONT_X - cg.x); // (v + w x r).z, r = front axle from the CG
    const double front_angle = std::hypot(v.x, front_vz) > 1.0 ? std::atan2(front_vz, std::abs(v.x)) : 0.0;
    const double input = std::clamp(steering, -1.0, 1.0);
    if (input * front_angle > 0.0) limit = std::min(STEER_ANGLE, limit + std::abs(front_angle));
    diag.steer_limit = limit;
    steer = input * limit;
    diag.steer_angle = steer;

    // Wheels: load, contacts, load transfer, roll moment of the tire side forces
    double left = 0.0, right = 0.0, rear_ground_y = 0.0, rear_side = 0.0;
    int rear_contacts = 0;
    for (int i = 0; i < WHEELS; ++i) {
        const aircraft::Wheel& wh = state.wheels[i];
        if (!on_ground(i)) continue;
        ++diag.contacts;
        (i % 2 == 0 ? left : right) += wh.force.y;
        if (i >= 2) {
            diag.rear_load += wh.force.y;
            rear_side += wh.force.z;
            rear_ground_y += wh.point.y;
            ++rear_contacts;
        }
        diag.roll_tires += (wh.point.y - cg.y) * wh.force.z; // r_y * F_z: part of (r x F).x
        // Slip angle: speed of the contact point (v + w x r), against the heading of the wheel
        const Vec3 r{wh.point.x - cg.x, wh.point.y - cg.y, wh.point.z - cg.z};
        const double vx = v.x + w.y * r.z - w.z * r.y;
        const double vz = v.z + w.x * r.y - w.y * r.x;
        if (std::hypot(vx, vz) > 1.0) diag.wheel_slip[i] = std::atan2(vz, std::abs(vx)) - (i < 2 ? steer : 0.0);
    }
    const double load = left + right;
    if (load > 0.1 * mass * G) diag.ltr = (right - left) / load;

    // Drive: at the rear axle on the ground, as much as the rear tires carry; nothing in the air
    diag.drive_request = drive_request;
    rear_load += (diag.rear_load - rear_load) * (1.0 - std::exp(-dt / LOAD_TIME));
    diag.drive_limit = rear_contacts ? std::max(0.0, traction.value() * traction_scale) * rear_load : 0.0;
    // Drift window: starts when the handbrake is released (while it is held, the locked rear wheels slide and the yaw
    // assist works as without it) and fades to 0 within KITT_EFM_DRIFT_TIME. In it the drive may push
    // KITT_EFM_SLIDE_DRIVE more than the traction (out of the slide)
    const double fade = std::max(0.05, drift_time.value());
    drift = handbrake ? 0.0 : std::max(0.0, drift - dt / fade);
    if (!handbrake && was_handbrake) drift = 1.0;
    was_handbrake = handbrake;
    const double push_limit = diag.drive_limit * (1.0 + std::max(0.0, slide_drive.value()) * drift);
    diag.drive = std::clamp(drive_request, -push_limit, push_limit);
    const double ground_y = rear_contacts ? rear_ground_y / rear_contacts : cg.y - 0.55;
    const double squat = help ? std::clamp(anti_squat.value(), 0.0, 1.0) : 0.0;
    const Vec3 drive_point{REAR_X, ground_y + squat * (cg.y - ground_y), 0.0};
    const Vec3 r_drive{drive_point.x - cg.x, drive_point.y - cg.y, drive_point.z - cg.z};

    // Loose rear: more drive than traction (traction control off) spins the rear wheels, and the drift window lets the
    // rear slide; both take KITT_EFM_SPIN_GRIP of the rear side grip. DCS makes the side force of the tires; the
    // chassis takes part of the rear one back at the rear axle (from the last feedback).
    const double excess = diag.drive_limit > 0.0 ? (std::abs(drive_request) - diag.drive_limit) / diag.drive_limit : 0.0;
    const bool controlled = traction_control.value() > 0.5;
    double spin_target =
        rear_contacts && !controlled ? std::clamp((excess - SPIN_START) / SPIN_RANGE, 0.0, 1.0) : 0.0;
    // The engine revs with the spinning wheels, and in the drift window with the gas
    const double pushing =
        diag.drive_limit > 0.0 ? std::clamp(std::abs(drive_request) / diag.drive_limit, 0.0, 1.0) : 0.0;
    const double rpm_target = rear_contacts ? std::max(spin_target, drift * pushing) : 0.0;
    spin_target = rear_contacts ? std::max(spin_target, drift) : 0.0;
    spin += (spin_target - spin) * (1.0 - std::exp(-dt / (spin_target > spin ? SPIN_UP_TIME : SPIN_DOWN_TIME)));
    const double rpm_time = rpm_target > rpm_spin ? SPIN_UP_TIME : SPIN_DOWN_TIME;
    rpm_spin += (rpm_target - rpm_spin) * (1.0 - std::exp(-dt / rpm_time));
    diag.spin = spin;
    diag.spin_side = -spin * std::clamp(spin_grip.value(), 0.0, 1.0) * rear_side;

    // Air: drag along each axis, downforce from the forward speed
    const Vec3 air{v.x - state.wind.x, v.y - state.wind.y, v.z - state.wind.z};
    const double half_rho = 0.5 * state.air_density;
    diag.aero.x = -half_rho * std::max(0.0, drag_area.value()) * air.x * std::abs(air.x);
    diag.aero.y = -half_rho * std::max(0.0, side_area.value()) * air.y * std::abs(air.y)
                  - half_rho * std::max(0.0, downforce.value()) * air.x * air.x;
    diag.aero.z = -half_rho * std::max(0.0, side_area.value()) * air.z * std::abs(air.z);

    // Brake help: the foot brake slows the car on top of the tires, against its direction of travel (also sideways in
    // a slide), at the CG: KITT_EFM_BRAKE_HELP g at full pedal, on the ground only
    const double ground_speed = std::hypot(v.x, v.z);
    if (diag.contacts > 0 && brake > 0.0 && ground_speed > 0.01) {
        const double help = std::max(0.0, brake_help.value()) * mass * G * std::clamp(brake, 0.0, 1.0)
                            * std::min(1.0, ground_speed / BRAKE_HELP_SPEED);
        diag.brake_help_x = -help * v.x / ground_speed;
        diag.brake_help_z = -help * v.z / ground_speed;
    }

    // Stability help, all about body X (+ = roll to the right)
    if (help && diag.contacts > 0 && !roll_free) { // in the air the strut values are stale; the ski mode holds the roll
        const double d_front = (state.wheels[0].compression - state.wheels[1].compression) * TRAVEL[0];
        const double d_rear = (state.wheels[2].compression - state.wheels[3].compression) * TRAVEL[2];
        // Left side compressed more = the car leans left: roll it back to the right
        diag.roll_arb = (arb_front.value() * d_front + arb_rear.value() * d_rear) * TRACK;
        {
            diag.roll_damping = -roll_damping.value() * w.x;
            if (!pitch_free) diag.pitch_damping = -pitch_damping.value() * w.z; // the boost damps its own pitch
            diag.roll_low_cg = -std::clamp(low_cg.value(), 0.0, 1.0) * diag.roll_tires;
            const double start = std::clamp(guard_start.value(), 0.0, 0.99);
            const double ramp = std::clamp((std::abs(diag.ltr) - start) / (1.0 - start), 0.0, 1.0);
            // More load on the right = the car rolls to the right: roll it to the left
            diag.roll_guard = -sign(diag.ltr) * ramp * guard.value() * mass * G * TRACK / 2.0;
        }
    }
    // Yaw assist: the yaw rate the steering asks for (single-track model, at most YAW_MAX_G); + yaw rate = to the left
    if (help && diag.contacts >= 2 && std::abs(v.x) > YAW_MIN_SPEED) {
        const double wanted_max = std::max(0.1, yaw_max_g.value()) * G / std::abs(v.x);
        diag.yaw_target = std::clamp(-v.x * std::tan(steer) / WHEELBASE, -wanted_max, wanted_max);
        // Loose rear (wheelspin, drift window) is on purpose: the assist lets the tail come around. Sideways it fades.
        const double slip = std::abs(diag.slip_angle);
        const double slip_fade = std::clamp((YAW_SLIP_END - slip) / (YAW_SLIP_END - YAW_SLIP_START), 0.0, 1.0);
        diag.yaw_assist = -(1.0 - spin) * slip_fade * yaw_assist.value() * (w.y - diag.yaw_target);
        const double yaw_limit = mass * G * WHEELBASE / 2.0;
        diag.yaw_assist = std::clamp(diag.yaw_assist, -yaw_limit, yaw_limit);
    }
    // Air leveling: no wheel on the ground, wings closed. Roll back to level, pitch and yaw mostly damped. While the
    // turbo boost holds its angle (pitch_free), the pitch is left to it.
    const double level = std::max(0.0, air_level.value());
    if (help && level > 0.0 && diag.contacts == 0 && state.wheels[0].received && wings_param.get() < 0.5) {
        diag.air_roll = std::clamp(-level * (AIR_ROLL_SPRING * state.roll + AIR_ROLL_DAMPING * w.x),
                                   -mass * G * TRACK / 2.0, mass * G * TRACK / 2.0);
        if (!pitch_free)
            diag.air_pitch = std::clamp(-level * (AIR_PITCH_SPRING * state.pitch + AIR_PITCH_DAMPING * w.z),
                                        -mass * G * WHEELBASE / 2.0, mass * G * WHEELBASE / 2.0);
        diag.air_yaw = -level * AIR_YAW_DAMPING * w.y;
    }
    // Landing cushion: the deceleration that brings the closing speed towards the ground down to `sink` within the
    // height left. Closing speed: the sink rate minus how fast the ground under the car falls away, so it does not
    // hold the car above a road that slopes down (driving fast downhill sinks fast, but not towards the road).
    if (surface_known && dt > 0.0) {
        const double rate = (state.surface_height - last_surface) / dt;
        ground_rate += (rate - ground_rate) * (1.0 - std::exp(-dt / GROUND_RATE_TIME));
    }
    last_surface = state.surface_height;
    surface_known = true;
    const double sink = land_cushion.value();
    const double closing = -state.vertical_speed + ground_rate;
    if (sink > 0.0 && diag.contacts == 0 && state.wheels[0].received && closing > sink) {
        const double height = std::max(0.1, state.position_y - state.surface_height - WHEEL_BOTTOM);
        const double needed = (closing * closing - sink * sink) / (2.0 * height);
        // Start once more than a quarter of the maximum is needed, so a normal hop is not touched
        if (needed > 0.25 * CUSHION_MAX) diag.cushion = mass * std::min(needed, CUSHION_MAX);
    }
    // World up in body axes (+ roll = right side down, + pitch = nose up)
    const Vec3 up{std::sin(state.pitch), std::cos(state.pitch) * std::cos(state.roll),
                  -std::cos(state.pitch) * std::sin(state.roll)};
    const double roll_limit = mass * G * TRACK;
    const double roll_help = std::clamp(diag.roll_arb + diag.roll_damping + diag.roll_low_cg + diag.roll_guard,
                                        -roll_limit, roll_limit);

    // Totals at the CG: the drive force off the CG adds its moment r x F
    // Side force of the wheelspin at the rear axle: (r x F) with F = (0, 0, spin_side)
    total_force = {diag.drive + diag.aero.x + diag.brake_help_x + diag.cushion * up.x,
                   diag.aero.y + diag.cushion * up.y,
                   diag.aero.z + diag.spin_side + diag.brake_help_z + diag.cushion * up.z};
    total_moment = {roll_help + r_drive.y * diag.spin_side + diag.air_roll,
                    r_drive.z * diag.drive + diag.yaw_assist - r_drive.x * diag.spin_side + diag.air_yaw,
                    -r_drive.y * diag.drive + diag.air_pitch + diag.pitch_damping};
    rear_brake = std::clamp(brake_rear.value(), 0.0, 1.0);

    // ABS: the brake moment each tire can carry now; without load (in the air) the wheel may lock
    const double abs = std::max(0.0, abs_level.value());
    for (int i = 0; i < WHEELS; ++i) {
        const double load = on_ground(i) ? state.wheels[i].force.y : 0.0;
        wheel_load[i] += (load - wheel_load[i]) * (1.0 - std::exp(-dt / ABS_LOAD_TIME));
        abs_limit[i] = abs > 0.0 ? std::clamp(abs * STATIC_FRICTION * wheel_load[i] * WHEEL_RADIUS / BRAKE_MOMENT_MAX,
                                              0.0, 1.0)
                                 : 1.0;
    }

    if (!finite(total_force) || !finite(total_moment)) {
        if (!invalid_logged) dcs::log(aircraft::LOG_CATEGORY, "chassis: invalid force, set to 0 (logged once)");
        invalid_logged = true;
        total_force = total_moment = {};
    }
}

Vec3 force() { return total_force; }
Vec3 moment() { return total_moment; }
double steer_angle() { return steer; }
double wheel_spin() { return rpm_spin; }
double brake_share(unsigned post)
{
    if (post >= WHEELS) return 0.0;
    return std::min(post < 2 ? 1.0 : rear_brake, abs_limit[post]);
}
const Diagnostics& diagnostics() { return diag; }
}
