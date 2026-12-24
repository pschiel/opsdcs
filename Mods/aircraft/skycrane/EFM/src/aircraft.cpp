/*
 * aircraft.cpp - S-64 Skycrane: simple test FM. Rotor thrust along the disc, which the cyclic
 * tilts, applied at the hub; blowback, rate lag, hub stiffness, translational lift, rotor torque,
 * tail-rotor thrust, fin and fuselage drag. No ground effect, vortex ring or autorotation.
 * Ground support is configured in FM/config.lua; gravity and contact reactions come from DCS.
 * Numbers are scaled from the earlier 10 t test helicopter to the S-64E (19 t max, about
 * twice the inertia); not tuned.
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>

namespace skycrane::aircraft
{
State state;

namespace
{
constexpr double max_lift = 250000.0; // N at sea level; 11.5 t hovers near 45%, 19 t near 75% collective
constexpr double yaw_limit = 0.45;    // rad, nose wheel
constexpr double rotor_rpm = 185.0;   // main rotor at 100 % (skycrane.lua rotor_RPM)
constexpr double tail_rpm = 850.0;    // tail rotor at 100 % (skycrane.lua tail_rotor_RPM, without its sign)
constexpr int arg_tail_phase = 42;    // procedural tail-blade phase, 0..1 per tail-rotor turn (as the AI writes)
constexpr double spin_up_s = 20.0;    // 0 -> 100 % rotor speed with the engines running
constexpr double spin_down_s = 40.0;  // 100 % -> 0 with the engines stopped
constexpr int arg_rotor = 37;         // rotor phase, 0..1 per main-rotor turn (EDM: tail rotor 5 turns)
constexpr int arg_engine = 1020;      // engine speed for the cockpit gauges: 0 off, 0.6 idle .. 1
constexpr int arg_power = 1021;       // rotor power / installed_power
constexpr double installed_power = 6.7e6; // W, 2 x 3,355 kW
constexpr int arg_rotor_hide = 447;   // DCS: 1 while it draws the procedural rotor (model rotor hidden)

// Rotor model (guesses, not tuned). Positions in body axes from the model origin (skycrane.lua).
constexpr Vec3 hub_pos = {2.622, 1.78, 0.0};
constexpr Vec3 tail_pos = {-11.114, 1.315, -1.058};
constexpr double rotor_radius = 10.97;    // m
constexpr double mast_tilt = 0.052;       // rad, mast tilted forward
constexpr double max_cyclic = 0.15;       // rad of disc tilt at full stick
constexpr double rigging = -0.07;         // rad, disc tilted left: offsets most of the tail rotor's side force in hover
constexpr double blowback = 0.0015;       // rad of disc tilt per m/s of edgewise wind
constexpr double flap_lag = 0.1;          // s, disc lag behind body pitch/roll rates
constexpr double hub_stiffness = 300000.0; // N*m per rad of flapping (hinge offset)
constexpr double heave_damping = 7000.0;  // N per m/s through the disc
constexpr double etl_gain = 0.15;         // translational lift: +15 % thrust ...
constexpr double etl_speed = 15.0;        // ... from this edgewise speed (m/s)
constexpr double profile_power = 600000.0; // W at 100 % rotor speed
constexpr double tail_neutral = 5000.0;   // N of tail-rotor thrust at neutral pedals (low power; more needs left pedal)
constexpr double pedal_force = 16000.0;   // N of tail-rotor thrust from full pedal
constexpr double fin_area = 5.0;          // m^2
constexpr double fin_lift_slope = 3.0;    // per rad
constexpr Vec3 drag_area = {6.0, 60.0, 35.0}; // m^2 (Cd x area): front, top, side

constexpr Vec3 add(const Vec3& a, const Vec3& b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
constexpr Vec3 sub(const Vec3& a, const Vec3& b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
constexpr Vec3 cross(const Vec3& a, const Vec3& b)
{
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}

// Controls
double pitch = 0.0, roll = 0.0, pedals = 0.0;
double collective = 0.0;
int collective_step = 0;
bool brakes = false;

// Engines and rotor: cold start = stopped, hot/air start = running at full rotor speed.
// Engines Start / Stop (309 / 310; Auto Start / Stop) run the rotor up or down.
bool engines_running = false;
double rotor = 0.0;       // relative rotor speed 0..1
double rotor_phase = 0.0; // 0..1
double tail_phase = 0.0;  // 0..1
double power_share = 0.0; // rotor power / installed power, for the cockpit gauges

// Outputs
Vec3 total_force;
Vec3 total_moment;

bool procedural_rotor = false; // arg 447 as DCS last set it: the procedural main rotor is drawn

void reset(bool running)
{
    procedural_rotor = false;
    pitch = roll = pedals = collective = 0.0;
    collective_step = 0;
    brakes = false;
    engines_running = running;
    rotor = running ? 1.0 : 0.0;
    total_force = {};
    total_moment = {};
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
    dcs::log(LOG_CATEGORY, "air start");
}

void release()
{
    dcs::log(LOG_CATEGORY, "release");
}

// Input and simulation -------------------------------------------------------------------

void command(int command, float value)
{
    switch (command) {
    case 2001: pitch = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2002: roll = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2003: pedals = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2004: collective = std::clamp((1.0 - value) * 0.5, 0.0, 1.0); break;
    case 66: collective = std::min(1.0, collective + 0.04); break;
    case 67: collective = std::max(0.0, collective - 0.04); break;
    case 1032: collective_step = 1; break;
    case 1033: collective_step = -1; break;
    case 1034: collective_step = 0; break;
    case 74: brakes = true; break;
    case 75: brakes = false; break;
    case 309: // iCommandEnginesStart (Auto Start; Cockpit/Scripts/Macro_sequencies.lua shows the messages)
        if (!engines_running) dcs::log(LOG_CATEGORY, "engines start");
        engines_running = true;
        break;
    case 310: // iCommandEnginesStop (Auto Stop)
        if (engines_running) dcs::log(LOG_CATEGORY, "engines stop");
        engines_running = false;
        break;
    default: break;
    }
}

void simulate(double dt)
{
    dt = std::max(0.0, dt);
    if (collective_step != 0)
        collective = std::clamp(collective + collective_step * dt * 0.25, 0.0, 1.0);
    rotor = engines_running ? std::min(1.0, rotor + dt / spin_up_s) : std::max(0.0, rotor - dt / spin_down_s);
    rotor_phase = std::fmod(rotor_phase + rotor * rotor_rpm / 60.0 * dt, 1.0);
    tail_phase = std::fmod(tail_phase + rotor * tail_rpm / 60.0 * dt, 1.0);

    const double rho = state.density;
    const Vec3 air = {state.velocity.x - state.wind.x, state.velocity.y - state.wind.y,
                      state.velocity.z - state.wind.z};
    const Vec3& w = state.rates;
    const Vec3 r_hub = sub(hub_pos, state.cg);
    const Vec3 r_tail = sub(tail_pos, state.cg);
    const Vec3 v_hub = add(air, cross(w, r_hub));
    const Vec3 v_tail = add(air, cross(w, r_tail));
    const double v_flat = std::hypot(v_hub.x, v_hub.z); // edgewise speed through the disc

    // Main rotor thrust, with translational lift in forward flight.
    const double etl = 1.0 + etl_gain * std::min(1.0, v_flat / etl_speed);
    const double thrust = max_lift * collective * rotor * rotor * rho / 1.225 * etl;

    // Rotor torque (counter-clockwise rotor from above: the fuselage yaws nose-right, -Y). Tail-rotor
    // thrust +Z pushes the tail right (nose left); it balances the torque only at low power, so more
    // collective needs left pedal. Right pedal = +pedals = less tail thrust = nose right.
    const double disc_area = 3.14159265 * rotor_radius * rotor_radius;
    const double induced = thrust > 0.0 ? std::pow(thrust, 1.5) / std::sqrt(2.0 * rho * disc_area) / 0.75 : 0.0;
    const double power = induced / (1.0 + 0.04 * v_flat) + profile_power * rotor * rotor * rotor;
    power_share = engines_running ? power / installed_power : 0.0;
    const double omega = std::max(0.2, rotor) * rotor_rpm * 2.0 * 3.14159265 / 60.0;
    const double torque = rotor > 0.0 ? power / omega : 0.0;
    const Vec3 tail_force = {0.0, 0.0, (tail_neutral - pedals * pedal_force) * rotor * rotor};

    // Disc tilt relative to the body (rad): mast tilt + cyclic + blowback away from the relative wind
    // + lag behind body rates (gives pitch and roll damping). Forward: + = disc tilted nose-down;
    // right: + = disc tilted to the right. Stick back = +pitch (nose up), stick right = +roll.
    // Lateral rigging tilts the disc left against the tail rotor's side force.
    const double flap_fwd = -pitch * max_cyclic - blowback * v_hub.x + flap_lag * w.z;
    const double flap_right = roll * max_cyclic - blowback * v_hub.z - flap_lag * w.x;
    const double tilt_fwd = mast_tilt + flap_fwd;
    const double tilt_right = rigging + flap_right;
    const Vec3 rotor_force = {thrust * std::sin(tilt_fwd) * std::cos(tilt_right),
                              thrust * std::cos(tilt_fwd) * std::cos(tilt_right) - heave_damping * v_hub.y,
                              thrust * std::sin(tilt_right)};
    // Hub moment from the flapping hinge offset: the disc tilted against the mast twists it as well.
    const Vec3 hub_moment = {hub_stiffness * flap_right * rotor * rotor, 0.0,
                             -hub_stiffness * flap_fwd * rotor * rotor};

    // Vertical fin at the tail: side force against sideslip in forward flight (weathervane).
    const double fin = -0.5 * rho * std::max(0.0, air.x) * fin_lift_slope * fin_area * v_tail.z;

    // Fuselage drag and a little low-speed damping.
    const Vec3 drag = {-0.5 * rho * drag_area.x * std::abs(air.x) * air.x - 500.0 * air.x,
                       -0.5 * rho * drag_area.y * std::abs(air.y) * air.y,
                       -0.5 * rho * drag_area.z * std::abs(air.z) * air.z - 500.0 * air.z};

    const Vec3 tail_total = {tail_force.x, tail_force.y, tail_force.z + fin};
    total_force = add(add(rotor_force, tail_total), drag);
    total_moment = add(add(cross(r_hub, rotor_force), cross(r_tail, tail_total)), hub_moment);
    total_moment.y -= torque;
    // Extra fuselage damping, not from the rotor model; keeps the test bed easy to fly.
    total_moment.x -= 60000.0 * w.x;
    total_moment.y -= 150000.0 * w.y;
    total_moment.z -= 100000.0 * w.z;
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
        // Slots follow FM/config.lua: 0 nose (steered), 1/2 mains (braked).
        const unsigned slot = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) / 10;
        const unsigned field = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) % 10;
        const bool front = slot < 1;
        if (field == 0) return front ? 0.0 : (brakes ? 1.0 : 0.0);
        if (field == 1 || field == 3) return 1.0; // fixed-down gear
        if (field == 4 && front) return -pedals * yaw_limit;
        return 0.0;
    }
    // Engines: at least 60 % while running (idle while the rotor spins up), then with the rotor.
    const double engine = engines_running ? std::max(0.6, rotor) : rotor;
    const double thrust = max_lift * collective * rotor * rotor * 0.5;
    switch (index) {
    case ED_FM_ENGINE_1_RPM: return 100.0 * engine;
    case ED_FM_ENGINE_1_RELATED_RPM: return engine;
    case ED_FM_ENGINE_1_THRUST: return thrust;
    case ED_FM_ENGINE_1_RELATED_THRUST: return collective * rotor;
    case ED_FM_ENGINE_2_RPM: return 100.0 * engine;
    case ED_FM_ENGINE_2_RELATED_RPM: return engine;
    case ED_FM_ENGINE_2_THRUST: return thrust;
    case ED_FM_ENGINE_2_RELATED_THRUST: return collective * rotor;
    case ED_FM_PROPELLER_0_RPM: return rotor * rotor_rpm; // rotor sound and procedural main rotor
    case ED_FM_PROPELLER_0_INTEGRITY_FACTOR: return 1.0;
    // Procedural tail rotor (tail_rotor table): tail speed in rev/min (DCS shows it on arg 448); the
    // blades turn with the phase on arg 42 (draw_args). DCS draws them whenever the speed is above 0, also
    // while the model rotor shows (arg 447 = 0), so it is sent only while DCS draws the procedural rotor.
    case ED_FM_PROPELLER_1_RPM: return procedural_rotor ? rotor * tail_rpm : 0.0;
    case ED_FM_PROPELLER_1_INTEGRITY_FACTOR: return 1.0;
    // Control positions for the cockpit gauges (mainpanel_init.lua) and the other crew seats, which receive
    // them as commands 2001/2002 = -pitch/-roll and 2003 = pedals.
    case ED_FM_FC3_STICK_PITCH: return -pitch;
    case ED_FM_FC3_STICK_ROLL: return -roll;
    case ED_FM_FC3_RUDDER_PEDALS: return pedals;
    default: return 0.0;
    }
}

void draw_args(float* args, size_t size)
{
    if (static_cast<size_t>(arg_rotor_hide) < size)
        procedural_rotor = args[arg_rotor_hide] > 0.5f;
    if (static_cast<size_t>(arg_rotor) < size)
        args[arg_rotor] = static_cast<float>(rotor_phase);
    if (static_cast<size_t>(arg_tail_phase) < size)
        args[arg_tail_phase] = static_cast<float>(tail_phase);
    // Engine gauges (Cockpit/Scripts/Systems/Instruments.lua): engine speed 0 off, 0.6 idle .. 1, and power share.
    if (static_cast<size_t>(arg_power) < size) {
        args[arg_engine] = static_cast<float>(engines_running ? std::max(0.6, rotor) : 0.0);
        args[arg_power] = static_cast<float>(power_share);
    }
}
}
