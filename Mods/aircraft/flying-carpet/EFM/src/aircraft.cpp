/*
 * aircraft.cpp - Flying Carpet: a small, deliberately approximate flight model based on
 * the Debug Mod EFM (thrust, placeholder lift/drag, rate damping, fixed-down gear), plus
 * vertical lift, the Supercarrier catapult handshake and the lifecycle of the native
 * cockpit parts (cockpit/cockpit.h).
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"
#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>

#ifdef FLYING_CARPET_LOCAL_FM_EXTENSION
// Optional extra source file (CMake FLYING_CARPET_LOCAL_FM_EXTENSION): true on
// configure, false on FM and module release.
void flying_carpet_local_fm_extension(bool enable);
#endif

namespace flying_carpet::aircraft
{
State state;

namespace
{
constexpr double wing_area = 56.5;      // m^2; player only (the descriptor's wing_area is the AI SFM's)
constexpr double max_thrust = 150000.0; // N, total; provisional in-air handling
constexpr double gear_yaw_limit = 0.45; // rad

// Controls
double pitch_input = 0.0, roll_input = 0.0, rudder_input = 0.0;
double throttle = 0.0; // -1..1: forward thrust > 0, reverse thrust < 0, 0 = no thrust
int throttle_step = 0;
bool brakes = false;
bool launch_bar = false; // exterior arg 85: 0 up, 1 down for the deck crew hookup
constexpr double throttle_dead_zone = 0.05;

// Supercarrier catapult handshake (ED_FM_EVENT_CARRIER_CATAPULT): DCS pushes
// 1 on the catapult, 2 at launch start, 3 off the deck; the EFM pops 0/1 ready.
enum class Catapult { Off, NotReady, Waiting, Launching };
Catapult catapult = Catapult::Off;
bool catapult_sent = false;
// Commands: device_commands.EFM in Cockpit/Scripts/command_defs.lua (same numbers).
constexpr int launch_bar_toggle_command = 3300; // Input profiles, no cockpit device
constexpr double catapult_ready_throttle = 0.9;
constexpr float catapult_end_speed = 90.0f;     // m/s; cl ~1 at 28 t, wing_area 56.5 m^2

// Vertical lift (world-up force near the CG), on top of the normal flight model:
// - hover support: carries the full weight at standstill, fading to 0 at hover_fade_speed
//   while wing lift takes over;
// - up/down input: axis 3301 (forward/-1 = up, like the throttle axis); keys 3302/3303
//   up press/release, 3304/3305 down press/release; +1 = 1.5 g up, -1 = 1 g down;
// - low-speed levelling: roll/pitch to level and rate damping, fading to 0 at level_fade_speed.
constexpr int lift_axis_command = 3301;
constexpr int lift_up_press = 3302, lift_up_release = 3303;
constexpr int lift_down_press = 3304, lift_down_release = 3305;
constexpr double lift_up_g = 1.5, lift_down_g = 1.0, gravity = 9.81;
constexpr double hover_fade_speed = 60.0; // m/s
constexpr double level_fade_speed = 40.0; // m/s
constexpr double level_omega = 3.0;       // rad/s, levelling stiffness
double airspeed = 0.0;
double lift_axis = 0.0;
bool lift_key_up = false, lift_key_down = false;

// Outputs
Vec3 total_force;
Vec3 total_moment;

bool on_catapult() { return catapult != Catapult::Off; }
bool on_ground() { return state.wheel_contact[0] || state.wheel_contact[1] || state.wheel_contact[2]; }

double axis_throttle(float value)
{
    // DCS common throttle axis: -1 = forward (full thrust), +1 = back (full reverse);
    // centre +-5 % is neutral.
    const double t = std::clamp(-static_cast<double>(value), -1.0, 1.0);
    if (std::fabs(t) <= throttle_dead_zone) return 0.0;
    return (t - std::copysign(throttle_dead_zone, t)) / (1.0 - throttle_dead_zone);
}

double vertical_lift_force()
{
    const double input = std::clamp(lift_axis + (lift_key_up ? 1.0 : 0.0) - (lift_key_down ? 1.0 : 0.0), -1.0, 1.0);
    // No support near the ground (fades in from 0.5 to 2 m above terrain or deck) or with
    // wheel contact: the carpet settles on its gear and DCS counts it as on the ground
    // (ground crew, Alt+'). Lift-off uses the up input.
    const double height = state.position.y - state.surface_height;
    const double near_ground = std::clamp((height - 0.5) / 1.5, 0.0, 1.0);
    const double support = on_ground() ? 0.0
        : near_ground * std::clamp(1.0 - airspeed / hover_fade_speed, 0.0, 1.0);
    return state.mass * gravity * (support + input * (input > 0.0 ? lift_up_g : lift_down_g));
}

void reset()
{
    pitch_input = roll_input = rudder_input = 0.0;
    throttle = 0.0;
    throttle_step = 0;
    brakes = false;
    launch_bar = false;
    catapult = Catapult::Off;
    catapult_sent = false;
    state.wheel_contact[0] = state.wheel_contact[1] = state.wheel_contact[2] = false;
    lift_axis = 0.0;
    lift_key_up = lift_key_down = false;
    dcs::reset_parameters();
}
}

// Lifecycle ------------------------------------------------------------------------------

// Registers the native cockpit classes before device_init.lua runs.
void module_initialize()
{
    dcs::log(LOG_CATEGORY, "loaded");
    bake_indicator::register_factory();
    camera::register_factories();
    moving_map::register_factories();
    texture_replace::install();
}

void module_release()
{
    dcs::log(LOG_CATEGORY, "module release");
    link16::release();
    texture_replace::remove();
#ifdef FLYING_CARPET_LOCAL_FM_EXTENSION
    flying_carpet_local_fm_extension(false);
#endif
    moving_map::unregister_factories();
    camera::unregister_factories();
    bake_indicator::unregister_factory();
}

void configure(const char* path)
{
    dcs::log(LOG_CATEGORY, "configure: %s", path ? path : "");
#ifdef FLYING_CARPET_LOCAL_FM_EXTENSION
    flying_carpet_local_fm_extension(true);
#endif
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
    throttle = 0.70;
    dcs::log(LOG_CATEGORY, "air start");
}

void release()
{
    dcs::log(LOG_CATEGORY, "release");
    link16::release();
#ifdef FLYING_CARPET_LOCAL_FM_EXTENSION
    flying_carpet_local_fm_extension(false);
#endif
}

// Input and simulation -------------------------------------------------------------------

void command(int command, float value)
{
    switch (command) {
    case 2001: pitch_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2002: roll_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2003: rudder_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2004: throttle = axis_throttle(value); break;
    case 66: throttle = std::min(1.0, throttle + 0.08); break;
    case 67: throttle = std::max(-1.0, throttle - 0.08); break;
    case 1032: throttle_step = 1; break;
    case 1033: throttle_step = -1; break;
    case 1034: throttle_step = 0; break;
    case 74: brakes = true; break;
    case 75: brakes = false; break;
    case launch_bar_toggle_command: launch_bar = !launch_bar; break;
    case lift_axis_command: lift_axis = std::clamp(-static_cast<double>(value), -1.0, 1.0); break;
    case lift_up_press: lift_key_up = true; break;
    case lift_up_release: lift_key_up = false; break;
    case lift_down_press: lift_key_down = true; break;
    case lift_down_release: lift_key_down = false; break;
    default: break;
    }
}

void simulate(double dt)
{
    texture_replace::update(dt);
    link16::update(dt);
    if (throttle_step != 0)
        throttle = std::clamp(throttle + throttle_step * std::max(0.0, dt) * 0.35, -1.0, 1.0);

    const double air_x = state.velocity.x - state.wind.x;
    const double air_y = state.velocity.y - state.wind.y;
    const double air_z = state.velocity.z - state.wind.z;
    const double speed = std::sqrt(air_x * air_x + air_y * air_y + air_z * air_z);
    const double q = 0.5 * state.density * speed * speed;
    const double sideslip = std::clamp(air_z / std::max(30.0, speed), -0.5, 0.5);
    // Placeholder lift and drag; tune the coefficients for the carpet.
    const double cl = std::clamp(0.45 + 4.5 * state.aoa, -1.5, 1.5);
    const double drag = q * wing_area * (0.10 + 0.06 * cl * cl);
    total_force.x = max_thrust * throttle - drag * air_x / std::max(1.0, speed);
    total_force.y = q * wing_area * cl - drag * air_y / std::max(1.0, speed);
    // Resist lateral drift; without a side force rudder mostly yaws while the
    // carpet keeps sliding along its old path.
    total_force.z = -q * wing_area * 1.1 * sideslip - drag * air_z / std::max(1.0, speed);

    // Basic static stability and rate damping; the pilot's stick commands moments.
    const double effectiveness = q * wing_area;
    const Vec3& rates = state.rates;
    // Rudder banks gently into its turn; sideslip also tends to align the nose
    // with the flight path. Stick roll remains the main way to turn.
    total_moment.x = effectiveness * (1.5 * (roll_input - 0.22 * rudder_input) - 1.5 * rates.x);
    total_moment.y = effectiveness * (rudder_input - 0.5 * sideslip - 2.0 * rates.y);
    total_moment.z = effectiveness * (1.5 * pitch_input - 2.0 * state.aoa - 3.0 * rates.z);

    // Low-speed levelling (no aerodynamic stability at hover): spring to level plus damping;
    // stick input still commands a share so the pilot can tilt the carpet.
    airspeed = speed;
    const double level = std::clamp(1.0 - speed / level_fade_speed, 0.0, 1.0);
    if (level > 0.0) {
        const double k = level_omega * level_omega, d = 2.0 * level_omega;
        total_moment.x += level * state.inertia.x * (k * (0.4 * roll_input - state.roll) - d * rates.x);
        total_moment.y += level * state.inertia.y * (k * 0.3 * rudder_input - d * rates.y);
        total_moment.z += level * state.inertia.z * (k * (0.3 * pitch_input - state.pitch) - d * rates.z);
    }
}

// Gear -----------------------------------------------------------------------------------

void suspension_feedback(int index, double vertical_force)
{
    if (index >= 0 && index < 3) state.wheel_contact[index] = vertical_force > 1.0;
}

// Events ---------------------------------------------------------------------------------

bool push_event(const ed_fm_simulation_event& in)
{
    if (in.event_type != ED_FM_EVENT_CARRIER_CATAPULT) return false;
    const int phase = static_cast<int>(in.event_params[0]);
    if (phase == 1) { catapult = Catapult::NotReady; catapult_sent = false; }
    else if (phase == 2) catapult = Catapult::Launching;
    else if (phase == 3) { catapult = Catapult::Off; launch_bar = false; }
    return true;
}

bool pop_event(ed_fm_simulation_event& out)
{
    const bool ready = throttle >= catapult_ready_throttle;
    if (catapult == Catapult::NotReady && (!catapult_sent || ready)) {
        out = {};
        out.event_type = ED_FM_EVENT_CARRIER_CATAPULT;
        out.event_params[0] = ready ? 1.0f : 0.0f;
        if (ready) {
            out.event_params[1] = 3.0f;                                     // start delay, s
            out.event_params[2] = catapult_end_speed;                        // end speed, m/s
            out.event_params[3] = static_cast<float>(max_thrust * throttle); // mean thrust, N
            catapult = Catapult::Waiting;
        }
        catapult_sent = true;
        return true;
    }
    if (catapult == Catapult::Waiting && !ready) {
        out = {};
        out.event_type = ED_FM_EVENT_CARRIER_CATAPULT;
        out.event_params[0] = 0.0f;
        catapult = Catapult::NotReady;
        return true;
    }
    return false;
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

Vec3 global_force()
{
    return {0.0, vertical_lift_force(), 0.0};
}

// Above the body origin at CG height; the levelling moments cover the small offset when
// the carpet is tilted.
Vec3 global_force_point()
{
    return {state.position.x, state.position.y + state.cg.y, state.position.z};
}

void draw_args(float* args, std::size_t size)
{
    // Arg 85 launch bar; DCS holds it while the bar is seated in the shuttle.
    if (size > 85) args[85] = launch_bar ? 1.0f : 0.0f;
}

double param(unsigned index)
{
    // Each suspension parameter group has ten entries; FM/config.lua defines
    // nose, left and right contacts in that order.
    if (index >= ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT &&
        index < ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT + 30) {
        const unsigned slot = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) / 10;
        const unsigned field = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) % 10;
        if (field == 0) return slot == 0 ? 0.0 : (brakes ? 1.0 : 0.0);
        if (field == 1 || field == 3) return 1.0; // fixed-down gear and down lock
        if (field == 4 && slot == 0) return -rudder_input * gear_yaw_limit;
        return 0.0;
    }
    // No physical engine on the carpet: in flight the engine values stay 0,
    // which keeps DCS engine audio/visuals off. On the ground and on the
    // catapult both engines report throttle-following values; the Supercarrier
    // crew waits for them at engine startup and at catapult run-up.
    if (on_catapult() || on_ground()) {
        // Engine values follow the amount of thrust, forward or reverse.
        const double power = std::fabs(throttle);
        const double rpm = 20.0 + 80.0 * power;
        const double thrust = 0.5 * max_thrust * power;
        switch (index) {
        case ED_FM_ENGINE_1_RPM: case ED_FM_ENGINE_2_RPM:
        case ED_FM_ENGINE_1_CORE_RPM: case ED_FM_ENGINE_2_CORE_RPM: return rpm;
        case ED_FM_ENGINE_1_RELATED_RPM: case ED_FM_ENGINE_2_RELATED_RPM:
        case ED_FM_ENGINE_1_CORE_RELATED_RPM: case ED_FM_ENGINE_2_CORE_RELATED_RPM: return rpm / 100.0;
        case ED_FM_ENGINE_1_THRUST: case ED_FM_ENGINE_2_THRUST:
        case ED_FM_ENGINE_1_CORE_THRUST: case ED_FM_ENGINE_2_CORE_THRUST: return thrust;
        case ED_FM_ENGINE_1_RELATED_THRUST: case ED_FM_ENGINE_2_RELATED_THRUST:
        case ED_FM_ENGINE_1_CORE_RELATED_THRUST: case ED_FM_ENGINE_2_CORE_RELATED_THRUST: return power;
        case ED_FM_ENGINE_1_COMBUSTION: case ED_FM_ENGINE_2_COMBUSTION: return 1.0;
        default: break;
        }
    }
    return 0.0;
}
}
