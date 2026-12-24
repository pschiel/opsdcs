/*
 * fm/turbo.cpp - KITT: TURBO BOOST, see turbo.h.
 */

#include "fm/turbo.h"

#include "dcs/dcs.h"
#include "fm/tunable.h"

#include <algorithm>
#include <cmath>

namespace kitt::turbo
{
namespace
{
using aircraft::state;

constexpr double PI = 3.14159265358979323846;
constexpr double G = 9.81;
constexpr double DEG = PI / 180.0;
constexpr double FALLBACK_MASS = 1700.0;          // kg, before DCS sends the mass
constexpr double FALLBACK_PITCH_INERTIA = 2600.0; // kg*m^2, moment_of_inertia[3] in FM/config.lua

// Tuning values: Cockpit/Scripts/efm_settings.lua (tunable.h)
Tunable height{"KITT_EFM_TURBO_HEIGHT"};
Tunable accel{"KITT_EFM_TURBO_ACCEL"};
Tunable road_accel{"KITT_EFM_TURBO_ROAD_ACCEL"};
Tunable road_time{"KITT_EFM_TURBO_ROAD_TIME"};
Tunable lift{"KITT_EFM_TURBO_LIFT"};
Tunable pitch_speed{"KITT_EFM_TURBO_PITCH"};
Tunable land_share{"KITT_EFM_TURBO_LAND"};
Tunable speed_gain{"KITT_EFM_TURBO_SPEED"};
Tunable guard{"KITT_EFM_TURBO_GUARD"};
Tunable arm_time{"KITT_EFM_TURBO_DELAY"};

constexpr double PITCH_DAMPING_RATIO = 0.9;
constexpr double PITCH_MOMENT_MAX = 60000.0; // N*m: about 23 rad/s^2
constexpr double LAUNCH_SHARE = 0.5;         // the push starts at this part of the angle ...
constexpr double LAUNCH_MAX_TIME = 0.8;      // ... or after this many seconds
constexpr double BOOST_MAX_TIME = 1.5;       // s: the push ends after this, also short of its speeds
constexpr double HIT_SPEED_LOSS = 5.0;       // m/s below the fastest forward speed of the push: it hit something
constexpr double COAST_MAX_TIME = 10.0;      // s: the chassis takes over after this, also without a wheel down ...
constexpr double STILL_SPEED = 1.0;          // ... or when slower than this (m/s) ...
constexpr double STILL_TIME = 1.0;           // ... for this long (s)
constexpr double SPEED_TIME = 0.15;          // s: the push closes the speed difference at about this rate
constexpr double SPEED_TOLERANCE = 0.5;      // m/s: a speed this close to its target counts as reached
constexpr double REFERENCE_ANGLE = 45.0 * DEG; // KITT_EFM_TURBO_HEIGHT applies here
constexpr double MIN_ANGLE = 2.0 * DEG;      // below: the road boost
// Spin: one nose-down rotation rate for the flight, then the car rotates freely
constexpr double SPIN_START = 0.95;          // given when the nose has this part of the angle ...
constexpr double SPIN_START_TIME = 0.4;      // ... or this long after the push started
constexpr double SPIN_TIME = 0.3;            // s to give it ...
constexpr double SPIN_FOLLOW = 0.05;         // ... the rate follows within this time (s)
constexpr double CUSHION_SLOW = 1.1;         // the landing cushion makes the fall about this much longer
constexpr double LAND_MAX = 20.0 * DEG;      // the landing pitch is at most this far nose-down
constexpr double GUARD_GAIN = 4.0;           // 1/s: how firmly the guard corrects the rotation rate
constexpr double WHEEL_BOTTOM = 0.08;        // m: tires below the model origin (chassis.cpp)
constexpr double DEFAULT_ANGLE = 20.0;       // degrees, without the Trajectory Guide (guide.lua: M.DEFAULT)

const dcs::Param request_param{"KITT_TURBO_BOOST_REQUEST"}; // Systems/Wheel.lua: count of the presses
const dcs::Param angle_param{"KITT_TRAJECTORY_ANGLE"};      // Displays/TV/Trajectory/guide.lua: degrees
const dcs::Param power_param{"KITT_POWER"};
const dcs::Param state_param{"KITT_TURBO_BOOST_STATE"};

enum Phase { IDLE = 0, LAUNCH = 1, BOOST = 2, COAST = 3, ROAD = 4, ARMED = 5 };
Phase current = IDLE;
double phase_time = 0.0;
double angle = 0.0;           // rad above the horizon, from the Trajectory Guide
double apex = 0.0;            // m above sea level: the top of the jump (start height + jump height)
double forward_target = 0.0;  // m/s horizontal along the heading
bool left_ground = false;     // COAST: no wheel touched since the boost
bool climbed = false;         // BOOST: the climb speed was reached, no more upward push
double fastest = 0.0;         // BOOST: highest forward speed, to notice a hit
double still_time = 0.0;      // COAST: s without moving
double last_request = -1.0;   // -1: not read yet (the first value only sets the baseline)
int contacts_now = 0;
Vec3 total_force, total_moment;

void enter(Phase next, const char* what)
{
    current = next;
    phase_time = 0.0;
    dcs::log(aircraft::LOG_CATEGORY,
             "turbo boost: %s, pitch %.1f deg, speed %.1f m/s, climb %.1f m/s, angle %.0f deg", what, state.pitch / DEG,
             state.velocity.x, state.vertical_speed, angle / DEG);
}

// Pitch moment towards target (rad above the horizon); speed: natural frequency in rad/s
double pitch_hold(double target, double speed)
{
    const double inertia = state.inertia.z > 100.0 ? state.inertia.z : FALLBACK_PITCH_INERTIA;
    const double w = std::max(0.0, speed);
    const double moment = inertia * (w * w * (target - state.pitch) - 2.0 * PITCH_DAMPING_RATIO * w * state.rates.z);
    return std::clamp(moment, -PITCH_MOMENT_MAX, PITCH_MOMENT_MAX);
}

// Spin state: before it (the nose turns to the angle), while it is given (spin_time < SPIN_TIME), then free
bool spin_on = false;
double spin_time = 0.0, spin_rate = 0.0;

// Pitch in BOOST and COAST, like a car off a ramp: hold the angle until the nose has it, then give it one nose-down
// spin that reaches the landing pitch at the predicted touchdown, and let it rotate freely (no moment). The guard
// steps in only if the spin would land steeper than KITT_EFM_TURBO_GUARD from the landing pitch.
double pitch_spin(double dt, double climb)
{
    const double ground = state.surface_height + WHEEL_BOTTOM;
    const double agl = std::max(0.0, state.position_y - ground);
    const double landing = -std::min(LAND_MAX, std::max(0.0, land_share.value()) * angle);
    const double inertia = state.inertia.z > 100.0 ? state.inertia.z : FALLBACK_PITCH_INERTIA;
    if (!spin_on) {
        if (state.pitch < SPIN_START * angle && !(current == BOOST && phase_time > SPIN_START_TIME) &&
            current != COAST)
            return pitch_hold(angle, pitch_speed.value());
        // Flight time: up to the apex at the climb speed for it, and down from there
        const double up = std::sqrt(2.0 * std::max(0.0, apex - state.position_y) / G);
        const double down = std::sqrt(2.0 * std::max(0.0, apex - ground) / G) * CUSHION_SLOW;
        spin_on = true;
        spin_time = 0.0;
        spin_rate = (landing - state.pitch) / std::max(0.3, up + down);
        dcs::log(aircraft::LOG_CATEGORY, "turbo boost: spin %.1f deg/s for %.2f s, pitch %.1f deg", spin_rate / DEG,
                 up + down, state.pitch / DEG);
    }
    spin_time += dt;
    if (spin_time < SPIN_TIME) // give the spin: the rate follows within SPIN_FOLLOW
        return std::clamp(inertia * (spin_rate - state.rates.z) / SPIN_FOLLOW, -PITCH_MOMENT_MAX, PITCH_MOMENT_MAX);
    // Free; the guard: pitch at the touchdown at this rate, kept within the limit from the landing pitch
    const double to_ground = (climb + std::sqrt(climb * climb + 2.0 * G * agl)) / G * CUSHION_SLOW;
    const double limit = std::max(0.0, guard.value()) * DEG;
    const double predicted = state.pitch + state.rates.z * to_ground;
    if (std::abs(predicted - landing) <= limit) return 0.0;
    const double edge = landing + std::clamp(predicted - landing, -limit, limit);
    const double rate = (edge - state.pitch) / std::max(0.2, to_ground);
    return std::clamp(inertia * GUARD_GAIN * (rate - state.rates.z), -PITCH_MOMENT_MAX, PITCH_MOMENT_MAX);
}

void start()
{
    spin_on = false;
    const double degrees = angle_param.handle() ? angle_param.get(DEFAULT_ANGLE) : DEFAULT_ANGLE;
    angle = std::clamp(degrees, 0.0, 85.0) * DEG;
    left_ground = false;
    if (angle < MIN_ANGLE) {
        enter(ROAD, "road");
        return;
    }
    const double jump = std::max(0.0, height.value()) * std::sin(angle) / std::sin(REFERENCE_ANGLE);
    apex = state.position_y + jump;
    // The take-off speed in the direction of the angle, and at least the speed at the press + KITT_EFM_TURBO_SPEED
    const double takeoff = std::sqrt(2.0 * G * jump) / std::tan(angle);
    const double now = state.velocity.x * std::cos(state.pitch) - state.velocity.y * std::sin(state.pitch);
    forward_target = std::max(takeoff, now + std::max(0.0, speed_gain.value()));
    climbed = false;
    fastest = now;
    still_time = 0.0;
    enter(LAUNCH, "launch");
}
}

void reset()
{
    current = IDLE;
    phase_time = 0.0;
    angle = apex = forward_target = 0.0;
    left_ground = spin_on = climbed = false;
    spin_time = spin_rate = fastest = still_time = 0.0;
    last_request = -1.0;
    contacts_now = 0;
    total_force = total_moment = {};
}

void simulate(double dt, int contacts, bool engine_running)
{
    total_force = total_moment = {};
    phase_time += dt;
    contacts_now = contacts;
    const double mass = state.mass > 100.0 ? state.mass : FALLBACK_MASS;

    // A new press starts a boost (idle, with power and the engine running). The first value read only sets the
    // baseline.
    const double request = request_param.get();
    const bool pressed = last_request >= 0.0 && request != last_request;
    if (request_param.handle()) last_request = request;
    if (pressed && current == IDLE && power_param.get() > 0.5 && engine_running) enter(ARMED, "armed");

    // World up and the horizontal heading in body axes (+ roll = right side down, + pitch = nose up)
    const double sp = std::sin(state.pitch), cp = std::cos(state.pitch);
    const double sr = std::sin(state.roll), cr = std::cos(state.roll);
    const Vec3 up{sp, cp * cr, -cp * sr};
    const Vec3 ahead{cp, -sp * cr, sp * sr};
    const Vec3& v = state.velocity;
    const double climb = state.vertical_speed;                     // m/s, world up
    const double forward = v.x * ahead.x + v.y * ahead.y + v.z * ahead.z; // m/s, horizontal along the heading
    auto push = [&](double up_accel, double ahead_accel) {
        total_force = {mass * (up_accel * up.x + ahead_accel * ahead.x), mass * (up_accel * up.y + ahead_accel * ahead.y),
                       mass * (up_accel * up.z + ahead_accel * ahead.z)};
    };

    switch (current) {
    case IDLE: break;
    case ARMED: // the angle and the speeds count from the start, not from the press
        if (phase_time >= arm_time.value()) start();
        break;
    case ROAD:
        total_force.x = mass * G * std::max(0.0, road_accel.value());
        if (phase_time >= std::max(0.0, road_time.value())) enter(IDLE, "done");
        break;
    case LAUNCH:
        push(G + std::max(0.0, lift.value()) * std::sin(angle), 0.0);
        total_moment.z = pitch_hold(angle, pitch_speed.value());
        if (state.pitch >= LAUNCH_SHARE * angle) enter(BOOST, "boost");
        else if (phase_time > LAUNCH_MAX_TIME) enter(BOOST, "boost (launch timed out)");
        break;
    case BOOST: {
        // Upward: the climb speed that just reaches the apex, sqrt(2 g x height left), so the top of the jump stays
        // the same however long the push takes. Forward: up to its target, never slower. Speed differences closed
        // within about SPEED_TIME, together at most KITT_EFM_TURBO_ACCEL g; the upward push never pulls down.
        // Once the climb speed is reached, the upward push stops for good: from there the car flies up to the apex on
        // its own (no hovering while the forward push goes on).
        const double climb_target = std::sqrt(2.0 * G * std::max(0.0, apex - state.position_y));
        if (climb >= climb_target - SPEED_TOLERANCE) climbed = true;
        double up_accel = climbed ? 0.0 : std::max(0.0, (climb_target - climb) / SPEED_TIME + G); // with gravity
        double ahead_accel = std::max(0.0, forward_target - forward) / SPEED_TIME;
        const double limit = std::max(0.0, accel.value()) * G;
        const double total = std::hypot(up_accel, ahead_accel);
        if (total > limit) {
            up_accel *= limit / total;
            ahead_accel *= limit / total;
        }
        push(up_accel, ahead_accel);
        total_moment.z = pitch_spin(dt, climb);
        fastest = std::max(fastest, forward);
        if (climbed && forward >= forward_target - SPEED_TOLERANCE) enter(COAST, "coast");
        else if (fastest - forward > HIT_SPEED_LOSS) enter(COAST, "coast (hit something)");
        else if (phase_time > BOOST_MAX_TIME) enter(COAST, "coast (boost timed out)");
        break;
    }
    case COAST: {
        if (contacts == 0) left_ground = true;
        if (contacts > 0 && (left_ground || phase_time > 0.5)) {
            enter(IDLE, "done");
            break;
        }
        // Stuck (on its body on something) or too long: the chassis takes over again
        const double moving = std::sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
        still_time = moving < STILL_SPEED ? still_time + dt : 0.0;
        if (still_time > STILL_TIME) {
            enter(IDLE, "done (stopped without the wheels on the ground)");
            break;
        }
        if (phase_time > COAST_MAX_TIME) {
            enter(IDLE, "done (coast timed out)");
            break;
        }
        total_moment.z = pitch_spin(dt, climb);
        break;
    }
    }
    state_param.set(current);
}

Vec3 force() { return total_force; }
Vec3 moment() { return total_moment; }
bool holding() { return current == LAUNCH || current == BOOST || (current == COAST && contacts_now == 0); }
int phase() { return current; }
bool running() { return current != IDLE && current != ARMED; }
}
