/*
 * fm/ski.cpp - KITT: SKI MODE, see ski.h.
 */

#include "fm/ski.h"

#include "dcs/dcs.h"
#include "fm/chassis.h"
#include "fm/tunable.h"

#include <algorithm>
#include <cmath>

namespace kitt::ski
{
namespace
{
using aircraft::state;

constexpr double PI = 3.14159265358979323846;
constexpr double G = 9.81;
constexpr double DEG = PI / 180.0;
constexpr double FALLBACK_MASS = 1700.0;        // kg, before DCS sends the mass
constexpr double FALLBACK_ROLL_INERTIA = 600.0; // kg*m^2, moment_of_inertia[1] in FM/config.lua

// Tuning values: Cockpit/Scripts/efm_settings.lua (tunable.h)
Tunable ski_angle{"KITT_EFM_SKI_ANGLE"};
Tunable ski_time{"KITT_EFM_SKI_TIME"};
Tunable ski_roll{"KITT_EFM_SKI_ROLL"};
Tunable ski_push{"KITT_EFM_SKI_PUSH"};
Tunable arm_time{"KITT_EFM_SKI_DELAY"};

// Right wheels' contacts without feedback: half the track (chassis.cpp TRACK), tire bottom (WHEEL_BOTTOM)
constexpr double RIGHT_Z = 1.549 / 2.0, WHEEL_BOTTOM = 0.08;
constexpr double DAMPING_RATIO = 0.9;
constexpr double ROLL_MOMENT_MAX = 40000.0; // N*m: about 65 rad/s^2
constexpr double LIFT_SHARE = 0.95;         // LIFT ends at this part of the angle ...
constexpr double LIFT_MAX_TIME = 2.0;       // ... or after this many seconds
constexpr double PUSH_TIME = 0.25;          // s: DROP pushes back this long, then the roll is free
constexpr double PUSH_FOLLOW = 0.1;         // s: the roll rate follows the push within this time
constexpr double DROP_MAX_TIME = 3.0;       // s: DROP ends after this, also without all wheels down
constexpr double START_ROLL = 10.0 * DEG;   // a start needs less roll than this
constexpr double ABORT_ROLL = 75.0 * DEG;   // beyond this, the ski mode lets go
constexpr double AIR_TIME = 0.3;            // s without a wheel on the ground: it lets go

const dcs::Param request_param{"KITT_SKI_MODE_REQUEST"}; // Systems/Wheel.lua: count of the presses
const dcs::Param power_param{"KITT_POWER"};
const dcs::Param state_param{"KITT_SKI_MODE_STATE"};

enum Phase { IDLE = 0, LIFT = 1, HOLD = 2, DROP = 3, ARMED = 4 };
Phase current = IDLE;
double phase_time = 0.0;
double angle = 0.0;         // rad, the roll to hold (+ = right side down)
double air_time = 0.0;      // s without a wheel on the ground
double last_request = -1.0; // -1: not read yet (the first value only sets the baseline)
Vec3 total_moment;

void enter(Phase next, const char* what)
{
    current = next;
    phase_time = 0.0;
    dcs::log(aircraft::LOG_CATEGORY, "ski mode: %s, roll %.1f deg, speed %.1f m/s", what, state.roll / DEG,
             state.velocity.x);
}

// Moment about body X that cancels gravity about the right wheels' contacts (their feedback, else the geometry)
double gravity_hold(double mass)
{
    Vec3 contact{0.0, -WHEEL_BOTTOM, RIGHT_Z};
    int n = 0;
    double y = 0.0, z = 0.0;
    for (int i : {1, 3}) {
        if (!chassis::on_ground(i)) continue;
        y += state.wheels[i].point.y;
        z += state.wheels[i].point.z;
        ++n;
    }
    if (n) contact = {0.0, y / n, z / n};
    const double r_y = state.cg.y - contact.y, r_z = state.cg.z - contact.z;
    // Gravity in body axes: -mass x g x world up (+ roll = right side down)
    const double cp = std::cos(state.pitch);
    const double f_y = -mass * G * cp * std::cos(state.roll);
    const double f_z = mass * G * cp * std::sin(state.roll);
    return -(r_y * f_z - r_z * f_y); // minus (r x F).x
}

double roll_hold(double target, double mass)
{
    const double inertia = state.inertia.x > 50.0 ? state.inertia.x : FALLBACK_ROLL_INERTIA;
    const double w = std::max(0.0, ski_roll.value());
    const double moment =
        inertia * (w * w * (target - state.roll) - 2.0 * DAMPING_RATIO * w * state.rates.x) + gravity_hold(mass);
    return std::clamp(moment, -ROLL_MOMENT_MAX, ROLL_MOMENT_MAX);
}
}

void reset()
{
    current = IDLE;
    phase_time = angle = air_time = 0.0;
    last_request = -1.0;
    total_moment = {};
}

void simulate(double dt, int contacts, bool engine_running, bool turbo_busy)
{
    total_moment = {};
    phase_time += dt;
    const double mass = state.mass > 100.0 ? state.mass : FALLBACK_MASS;
    air_time = contacts == 0 ? air_time + dt : 0.0;

    // A new press starts it; the first value read only sets the baseline
    const double request = request_param.get();
    const bool pressed = last_request >= 0.0 && request != last_request;
    if (request_param.handle()) last_request = request;
    // It can start: checked at the press (ARMED) and again when the delay is over (LIFT)
    const bool can_start = power_param.get() > 0.5 && engine_running && !turbo_busy && contacts >= 3 &&
                           std::abs(state.roll) < START_ROLL;
    if (pressed && current == IDLE) {
        if (can_start) enter(ARMED, "armed");
        else dcs::log(aircraft::LOG_CATEGORY, "ski mode: not started (power, engine, wheels, roll or turbo)");
    }
    if (current != IDLE && (turbo_busy || air_time > AIR_TIME || std::abs(state.roll) > ABORT_ROLL)) {
        enter(IDLE, turbo_busy ? "ended (turbo boost)" : air_time > AIR_TIME ? "ended (in the air)" : "ended (rolled over)");
    }

    switch (current) {
    case IDLE: break;
    case ARMED:
        if (phase_time < arm_time.value()) break;
        if (!can_start) {
            enter(IDLE, "not started (power, engine, wheels, roll or turbo)");
            break;
        }
        angle = std::clamp(ski_angle.value(), 5.0, 70.0) * DEG;
        enter(LIFT, "lift");
        break;
    case LIFT:
        total_moment.x = roll_hold(angle, mass);
        if (state.roll >= LIFT_SHARE * angle) enter(HOLD, "hold");
        else if (phase_time > LIFT_MAX_TIME) enter(HOLD, "hold (lift timed out)");
        break;
    case HOLD:
        total_moment.x = roll_hold(angle, mass);
        if (phase_time >= std::max(0.0, ski_time.value())) enter(DROP, "drop");
        break;
    case DROP: {
        if (phase_time < PUSH_TIME) {
            const double inertia = state.inertia.x > 50.0 ? state.inertia.x : FALLBACK_ROLL_INERTIA;
            const double rate = -std::max(0.0, ski_push.value()) * DEG;
            total_moment.x = std::clamp(inertia * (rate - state.rates.x) / PUSH_FOLLOW, -ROLL_MOMENT_MAX, ROLL_MOMENT_MAX);
        }
        if (phase_time > PUSH_TIME && contacts == chassis::WHEELS) enter(IDLE, "done");
        else if (phase_time > DROP_MAX_TIME) enter(IDLE, "done (drop timed out)");
        break;
    }
    }
    state_param.set(current);
}

Vec3 moment() { return total_moment; }
bool holding() { return current == LIFT || current == HOLD; }
bool running() { return current != IDLE && current != ARMED; }
int phase() { return current; }
}
