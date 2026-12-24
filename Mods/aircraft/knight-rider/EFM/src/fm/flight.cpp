/*
 * fm/flight.cpp - KITT: flying mode, see flight.h.
 */

#include "fm/flight.h"

#include "fm/tunable.h"

#include <algorithm>
#include <cmath>

namespace kitt::flight
{
namespace
{
using aircraft::state;

constexpr double PI = 3.14159265358979323846;
constexpr double G = 9.81;

// Tuning values: Cockpit/Scripts/efm_settings.lua (tunable.h)
Tunable wing_area{"KITT_EFM_WING_AREA"};
Tunable pitch_control{"KITT_EFM_PITCH_CONTROL"};
Tunable roll_control{"KITT_EFM_ROLL_CONTROL"};
Tunable g_max{"KITT_EFM_G_MAX"};
Tunable g_min{"KITT_EFM_G_MIN"};
Tunable roll_rate{"KITT_EFM_ROLL_RATE"};
Tunable airbrake_area{"KITT_EFM_AIRBRAKE_AREA"};
Tunable airbrake_g{"KITT_EFM_AIRBRAKE_G"};
Tunable wave_drag{"KITT_EFM_WAVE_DRAG"};
Tunable drag_area{"KITT_EFM_DRAG_AREA"};

// Lift: CL = CL0 + CL_ALPHA x alpha, at most CL_MAX (about 15 degrees), falling to 0 within STALL_FADE above
constexpr double CL0 = 0.4, CL_ALPHA = 4.5, CL_MAX = 1.6; // 1/rad
constexpr double STALL_FADE = 0.35;                         // rad
constexpr double INDUCED = 1.0 / (PI * 4.0);                // CDi = CL^2 x INDUCED (aspect ratio x efficiency 4)
// Fly-by-wire keeps the angle of attack this far below the stall
constexpr double ALPHA_MARGIN = 0.02; // rad
// Stability: m^3 x dynamic pressure per rad of the angle of attack from the one asked for; damping, N*m*s/rad per m/s
// air speed (about 0.7 of critical at 140 mph)
constexpr double PITCH_STABILITY = 16.0, PITCH_DAMPING = 200.0;
constexpr double ROLL_DAMPING = 32.0;  // on the ground
constexpr double ROLL_RESPONSE = 8.0;  // 1/s: how firmly the roll rate follows the axis (x the roll inertia)
constexpr double FALLBACK_ROLL_INERTIA = 600.0; // kg*m^2, until DCS has sent the inertia
constexpr double YAW_STABILITY = 8.0, YAW_DAMPING = 160.0;
constexpr double FBW_BLEND_TIME = 1.0; // s after the lift-off until fly-by-wire has the pitch alone
// Path hold: with the pitch axis in the middle (below HOLD_DEADBAND) and less than HOLD_MAX_BANK, a load factor on
// top grows against the curving of the flight path (what the model misses: thrust, lags), 63% in 1 / HOLD_GAIN s;
// at most HOLD_MAX g either way. It keeps its value while the axis moves, and starts at 0 after each lift-off.
constexpr double HOLD_DEADBAND = 0.05, HOLD_GAIN = 1.0, HOLD_MAX = 0.5;
constexpr double HOLD_MAX_BANK = 60.0 * PI / 180.0;
constexpr double CLIMB_RATE_TIME = 0.2; // s: smoothing of the measured turn rate of the flight path
constexpr double MIN_AIR_SPEED = 2.0;  // m/s: below, no aerodynamics
// Drag rise: from MACH_RISE it climbs to its peak at MACH_PEAK, then falls back to half the peak at MACH_FALL
constexpr double MACH_RISE = 0.85, MACH_PEAK = 1.0, MACH_FALL = 1.4;
// Steering wheel: out to the middle with the flying mode, the pitch axis moves it in and out from there
constexpr double PULL_SPEED = 2.0; // argument per second

Vec3 total_force, total_moment;
double pull = 0.0;
double lift_now = 0.0, alpha_now = 0.0, airbrake_now = 0.0;
double fbw = 0.0; // 0 = the axis sets the angle of attack (ground), 1 = fly-by-wire
double hold_bias = 0.0;  // g, path hold
double last_climb = 0.0, climb_rate = 0.0; // rad, rad/s: the flight path angle and its smoothed rate
bool climb_known = false;

// Part of the drag rise at this Mach number: 0 below MACH_RISE, 1 at MACH_PEAK, 0.5 from MACH_FALL on
double wave(double mach)
{
    if (mach <= MACH_RISE) return 0.0;
    if (mach <= MACH_PEAK) {
        const double x = (mach - MACH_RISE) / (MACH_PEAK - MACH_RISE);
        return x * x * (3.0 - 2.0 * x);
    }
    const double x = std::min(1.0, (mach - MACH_PEAK) / (MACH_FALL - MACH_PEAK));
    return 1.0 - 0.5 * x * x * (3.0 - 2.0 * x);
}

// Load factor that holds the flight path: 1 g level, cos(climb), more in a bank (a level turn: 2 g at 60 degrees),
// back to 0 at 90 degrees and -1 g inverted. Smooth over the whole roll.
double path_load(double climb, double roll)
{
    const double c = std::cos(roll);
    return std::cos(climb) * c / std::max(c * c, 0.25);
}
}

void reset()
{
    total_force = total_moment = {};
    pull = 0.0;
    lift_now = alpha_now = airbrake_now = 0.0;
    fbw = 0.0;
    hold_bias = 0.0;
    climb_rate = 0.0;
    climb_known = false;
}

void simulate(double dt, bool air_mode, double steering, double pitch, double brake, int contacts, double other_y)
{
    total_force = total_moment = {};
    lift_now = alpha_now = airbrake_now = 0.0;
    pitch = std::clamp(pitch, -1.0, 1.0);
    steering = std::clamp(steering, -1.0, 1.0);

    const double wanted = air_mode ? 0.5 + 0.5 * pitch : 0.0;
    const double step = PULL_SPEED * dt;
    pull = std::clamp(wanted, pull - step, pull + step);

    const bool airborne = air_mode && contacts == 0;
    fbw = airborne ? std::min(1.0, fbw + dt / FBW_BLEND_TIME) : 0.0;
    if (!airborne) hold_bias = 0.0, climb_known = false;

    const Vec3 air{state.velocity.x - state.wind.x, state.velocity.y - state.wind.y, state.velocity.z - state.wind.z};
    const double speed = std::sqrt(air.x * air.x + air.y * air.y + air.z * air.z);
    if (!air_mode || speed < MIN_AIR_SPEED) return;

    const double q = 0.5 * state.air_density * speed * speed;
    const Vec3& w = state.rates;
    const double area = std::max(0.0, wing_area.value());

    // Lift and induced drag, in the plane of body X and Y: perpendicular and against the airflow
    const double in_plane = std::hypot(air.x, air.y);
    const double ux = in_plane > 0.1 ? air.x / in_plane : 1.0, uy = in_plane > 0.1 ? air.y / in_plane : 0.0;
    const double alpha = std::atan2(-air.y, air.x); // + = airflow from below (nose above the flight path)
    const double beta = std::atan2(air.z, in_plane); // + = airflow from the right
    double cl = std::clamp(CL0 + CL_ALPHA * alpha, -CL_MAX, CL_MAX);
    const double stall = (std::abs(CL0 + CL_ALPHA * alpha) - CL_MAX) / CL_ALPHA; // rad past the stall
    if (stall > 0.0) cl *= std::max(0.0, 1.0 - stall / STALL_FADE);
    const double lift = q * area * cl;
    const double induced = q * area * cl * cl * INDUCED;
    total_force.x += -uy * lift - ux * induced;
    total_force.y += ux * lift - uy * induced;

    // Drag rise near Mach 1 and the airbrake: against the airflow
    airbrake_now = airborne ? std::clamp(brake, 0.0, 1.0) : 0.0;
    const double mach = state.speed_of_sound > 1.0 ? speed / state.speed_of_sound : 0.0;
    const double wave_area = std::max(0.0, wave_drag.value()) * std::max(0.0, drag_area.value()) * wave(mach);
    const double brake_limit = std::max(0.0, airbrake_g.value()) * state.mass * G * airbrake_now;
    const double drag = q * wave_area + std::min(q * std::max(0.0, airbrake_area.value()) * airbrake_now, brake_limit);
    total_force.x -= drag * air.x / speed;
    total_force.y -= drag * air.y / speed;
    total_force.z -= drag * air.z / speed;

    // Pitch: the angle of attack asked for. Ground: from the axis. Fly-by-wire: the one that gives the load factor.
    const double ground_alpha = std::max(0.0, pitch_control.value()) * pitch / PITCH_STABILITY;
    double target_alpha = ground_alpha;
    // Fly-by-wire: the pitch and yaw rates of the flight it asks for (a turn, a pull); the damping works only against
    // the difference, so it does not brake the turn
    double turn_pitch_rate = 0.0, turn_yaw_rate = 0.0;
    if (fbw > 0.0) {
        const double climb = speed > 1.0 ? std::asin(std::clamp(state.vertical_speed / speed, -1.0, 1.0)) : 0.0;
        const double smoothing = 1.0 - std::exp(-dt / CLIMB_RATE_TIME);
        if (climb_known) climb_rate += ((climb - last_climb) / dt - climb_rate) * smoothing;
        last_climb = climb;
        climb_known = true;
        if (std::abs(pitch) < HOLD_DEADBAND && std::abs(state.roll) < HOLD_MAX_BANK && fbw >= 1.0) {
            // The path curves by g x (load error) / speed: the load factor that stops it, approached
            hold_bias = std::clamp(hold_bias - HOLD_GAIN * climb_rate * speed / G * dt, -HOLD_MAX, HOLD_MAX);
        }
        const double hold = path_load(climb, state.roll) + hold_bias;
        const double up = std::max(1.0, g_max.value()), down = std::max(0.0, g_min.value());
        const double load = std::clamp(hold + (pitch > 0.0 ? pitch * (up - 1.0) : pitch * (1.0 + down)), -down, up);
        const double needed_cl = (load * state.mass * G - other_y) / std::max(1.0, q * area);
        const double stall_alpha = (CL_MAX - CL0) / CL_ALPHA - ALPHA_MARGIN;
        const double fbw_alpha = std::clamp((needed_cl - CL0) / CL_ALPHA, (-CL_MAX - CL0) / CL_ALPHA + ALPHA_MARGIN,
                                            stall_alpha);
        target_alpha = ground_alpha + (fbw_alpha - ground_alpha) * fbw;
        // The path curves by g x (load - gravity across it) / speed: up in the body (pitch), sideways in a bank (yaw,
        // + = left)
        turn_pitch_rate = fbw * G * (load - std::cos(climb) * std::cos(state.roll)) / speed;
        turn_yaw_rate = -fbw * G * std::cos(climb) * std::sin(state.roll) / speed;
    }
    total_moment.z = q * PITCH_STABILITY * (target_alpha - alpha) - PITCH_DAMPING * speed * (w.z - turn_pitch_rate);

    // Roll: in the air the rate the axis asks for, limited by the dynamic pressure; on the ground damping
    if (contacts == 0) {
        const double inertia = state.inertia.x > 1.0 ? state.inertia.x : FALLBACK_ROLL_INERTIA;
        const double wanted_rate = steering * roll_rate.value() * PI / 180.0;
        const double limit = q * std::max(0.0, roll_control.value());
        total_moment.x = std::clamp(inertia * ROLL_RESPONSE * (wanted_rate - w.x), -limit, limit);
    } else {
        total_moment.x = -ROLL_DAMPING * speed * w.x;
    }
    total_moment.y = -q * YAW_STABILITY * beta - YAW_DAMPING * speed * (w.y - turn_yaw_rate);

    lift_now = lift;
    alpha_now = alpha;
}

Vec3 force() { return total_force; }
Vec3 moment() { return total_moment; }
double wheel_pull() { return pull; }
double lift() { return lift_now; }
double alpha() { return alpha_now; }
double airbrake() { return airbrake_now; }
}
