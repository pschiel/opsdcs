/*
 * aircraft.cpp - Debug Mod: small, deliberately approximate test FM for a conventional
 * three-gear aircraft. Coefficients are test-rig placeholders, not a tuned airframe.
 * Cockpit parts (cockpit/cockpit.h) run from the starts, simulate and the command chain.
 */

#include "aircraft.h"

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <utility>

namespace debug_mod::aircraft
{
State state;

namespace
{
constexpr double wing_area = 36.0;      // m^2
constexpr double max_thrust = 180000.0; // N, total
constexpr double gear_yaw_limit = 0.45; // radians

// Controls
double pitch_input = 0.0, roll_input = 0.0, rudder_input = 0.0;
double throttle = 0.0, throttle_left = 0.0, throttle_right = 0.0;
int throttle_step = 0;
// Wheel brakes per main gear: 74/75 both, 961/962 left, 963/964 right.
bool brake_left = false, brake_right = false;
// DEBUG_MOD_NOSE_CASTER=1 (user environment, read on start): the nose wheel
// castors (WHEEL_SELF_ATTITUDE 1) instead of following the rudder.
bool nose_caster = false;
// DEBUG_MOD_ANTI_SKID=1 (user environment, read on start): ED_FM_ANTI_SKID_ENABLE
// returns 1; DCS applies its anti-skid to posts with anti_skid_installed = true.
bool anti_skid = false;

// Engines: off after a cold start, running after a hot/air start; stock commands
// iCommandEnginesStart (309, RShift+Home) / iCommandEnginesStop (310, RShift+End).
// Stopped engines report zero RPM, thrust and combustion and give no thrust.
bool engines_running = true;

bool launch_bar = false; // Exterior arg 85: 0 retracted, 1 down (deck crew hookup).
// Arresting hook, exterior arg 25: 0 stowed, 1 down. iCommandPlaneHook (69)
// toggles it; it swings over hook_travel_time seconds. The EDM carries the
// "hook_point" connector and the "HOOK" collision line on this argument.
bool hook_down = false;
double hook_position = 0.0;
constexpr double hook_travel_time = 1.0;
// Refuelling probe, exterior arg 22: 0 retracted, 1 extended. iCommandPlaneAirRefuel (155)
// toggles it; it moves over probe_travel_time seconds. DCS extends arg 22 only on AI
// receivers; the EDM carries the AIR_REFUELING_RECEPTACLE connector under the probe node.
bool probe_out = false;
double probe_position = 0.0;
constexpr double probe_travel_time = 2.0;
// Landing gear, exterior args 0 (nose), 3 (right), 5 (left): 0 retracted, 1 down.
// iCommandPlaneGear (68) toggles, iCommandPlaneGearUp/Down (430/431) set it; the legs move
// over gear_travel_time seconds. Retraction is refused below gear_min_height above the surface.
bool gear_down = true;
double gear_position = 1.0;
constexpr double gear_travel_time = 4.0;
constexpr double gear_min_height = 5.0; // m, aircraft position above the surface

// Catapult handshake (ED_FM_EVENT_CARRIER_CATAPULT): DCS pushes 1 on the
// catapult, 2 at launch start, 3 off the deck; the EFM pops 0/1 for ready.
enum class Catapult { Off, NotReady, Waiting, Launching };
Catapult catapult = Catapult::Off;
bool catapult_sent = false;
constexpr double catapult_ready_throttle = 0.9; // afterburner range
constexpr float catapult_end_speed = 90.0f;     // m/s

// Startup effect (ED_FM_EVENT_EFFECT "JetEngineStartup"), popped from effect_queue as
// {subtype, gain}: command 3121 queues gain 1 with the current subtype and advances it
// 0 -> 1 -> 2 -> 0; 3122 queues gain 0 for subtypes 0..2 (stop all). With ttl set, every event
// with gain > 0 starts another flame. Subtype -1 (EXHAUST_1) is left out: other players do not see it.
int effect_subtype = 0;
std::deque<std::pair<int, float>> effect_queue;
// Piston stack fire (DebugMod-Piston): DCS draws pistonEnginePipeFire at EXHAUST_1_<p> from engine 1's
// GAIN (intensity), CORE_RPM (pulse rate, on above 150 RPM) and MIXTURE_ALPHA (colour, peak at 0.8).
// Commands 3141..3146 step them, 3140 resets; piston_rpm < 0 keeps the throttle-based CORE_RPM.
double piston_gain = 0.0, piston_rpm = -1.0, piston_mixture = 1.0;
// Engine 1 CORE_RELATED_RPM override (commands 3148/3149, < 0 = throttle-based): other clients
// drive the stack fire only from this replicated value (with descriptor Nmg and Nominal_RPM).
double piston_related_rpm = -1.0;

// Drag chute, args 35 (stage), 36 (pitch sway), 37 (yaw sway).
bool chute_deployed = false;
bool chute_released = false;
double chute_stage = 0.0, chute_time = 0.0;
double chute_pitch = 0.0, chute_yaw = 0.0;

// Outputs
Vec3 total_force;
Vec3 total_moment;

// Diagnostics: notification logs, capped per start.
bool fuel_logged = false;
double last_logged_fuel = 0.0;
unsigned fuel_logs = 0;
unsigned damage_logs = 0;
unsigned failure_logs = 0;
unsigned repair_logs = 0;
struct OptionLog { bool seen = false; bool value = false; };
OptionLog immortal_option, unlimited_fuel_option, easy_flight_option;
char last_plugin_path[1024] = {};

// Incremental air-to-air or ground refueling; without ed_fm_refueling_add_fuel DCS calls
// ed_fm_set_internal_fuel(ed_fm_get_internal_fuel() + amount) instead. KC135MPRS drogue
// refueling calls it every simulation step with +0.136 kg (about 22.7 kg/s).
// Logs one line when fuel starts flowing and a summary from simulate once no fuel
// arrived for 1 s of model time.
struct Refueling { bool active = false; double start_time = 0.0, last_time = 0.0, start_fuel = 0.0; unsigned calls = 0; };
Refueling refueling;

// Suspension force log: Saved Games/DCS/Logs/debug-mod-efm-forces-<time>.csv,
// opened on each start, 20 Hz of model time (environment variable
// DEBUG_MOD_FORCE_LOG_INTERVAL in seconds overrides it; 0 logs every
// simulation step), one row per contact with the
// mass state and the ed_fm_suspension_feedback values in DCS units and body
// axes. slot is the FM/config.lua suspension order: 0 nose, 1 left, 2 right.
constexpr int contact_count = 3;
double force_log_interval = 0.05; // seconds of model time
struct ContactSample {
    ed_fm_suspension_info info{};
    unsigned calls = 0;
};
ContactSample contacts[contact_count];
double sim_time = 0.0, next_force_log = 0.0;
const char* start_mode = "unknown";
FILE* force_log = nullptr;

void close_force_log()
{
    if (force_log) std::fclose(force_log);
    force_log = nullptr;
}

void open_force_log()
{
    close_force_log();
    char profile[MAX_PATH];
    const DWORD n = GetEnvironmentVariableA("USERPROFILE", profile, MAX_PATH);
    if (n == 0 || n >= MAX_PATH) return;
    SYSTEMTIME now;
    GetLocalTime(&now);
    char path[1024];
    std::snprintf(path, sizeof(path),
                  "%s\\Saved Games\\DCS\\Logs\\debug-mod-efm-forces-%04d%02d%02d-%02d%02d%02d.csv",
                  profile, now.wYear, now.wMonth, now.wDay, now.wHour, now.wMinute, now.wSecond);
    force_log = std::fopen(path, "w");
    force_log_interval = 0.05;
    if (const char* interval = std::getenv("DEBUG_MOD_FORCE_LOG_INTERVAL"))
        force_log_interval = std::atof(interval);
    const char* caster = std::getenv("DEBUG_MOD_NOSE_CASTER");
    nose_caster = caster && caster[0] == '1';
    const char* skid = std::getenv("DEBUG_MOD_ANTI_SKID");
    anti_skid = skid && skid[0] == '1';
    dcs::log(LOG_CATEGORY, "force log: %s%s (interval %.3f s)", force_log ? "" : "cannot open ", path, force_log_interval);
    if (force_log)
        std::fprintf(force_log,
                     "sim_time,start_mode,mass,cg_x,cg_y,cg_z,inertia_x,inertia_y,inertia_z,"
                     "slot,calls,force_x,force_y,force_z,point_x,point_y,point_z,"
                     "integrity_factor,struct_compression,wheel_speed_x\n");
}

void write_force_log()
{
    if (!force_log) return;
    for (int slot = 0; slot < contact_count; ++slot) {
        const ContactSample& contact = contacts[slot];
        if (contact.calls == 0) continue;
        const ed_fm_suspension_info& info = contact.info;
        std::fprintf(force_log,
                     "%.3f,%s,%.3f,%.4f,%.4f,%.4f,%.1f,%.1f,%.1f,%d,%u,"
                     "%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.5f,%.4f\n",
                     sim_time, start_mode, state.mass, state.cg.x, state.cg.y, state.cg.z,
                     state.inertia.x, state.inertia.y, state.inertia.z, slot, contact.calls,
                     info.acting_force[0], info.acting_force[1], info.acting_force[2],
                     info.acting_force_point[0], info.acting_force_point[1], info.acting_force_point[2],
                     info.integrity_factor, info.struct_compression, info.wheel_speed_X);
    }
    std::fflush(force_log);
}

void log_option_change(const char* name, bool value, OptionLog& option)
{
    if (option.seen && option.value == value) return;
    option.seen = true;
    option.value = value;
    dcs::log(LOG_CATEGORY, "%s=%d (notification only)", name, value);
}

// ed_fm_configure gets the path of FM/config.lua, not the Lua state of entry.lua. dcs::LuaFile runs the file again in
// a state of its own and reads one value from it.
void log_lua_config(const char* path)
{
    const dcs::LuaFile config(path);
    double y = 0.0;
    if (!config.ok()) dcs::log(LOG_CATEGORY, "Lua config failed: %s", config.error());
    else if (config.number("DEBUG_MOD_FM.center_of_mass.2", y)) dcs::log(LOG_CATEGORY, "Lua config: center_of_mass[2] = %.3f m", y);
    else dcs::log(LOG_CATEGORY, "Lua config: DEBUG_MOD_FM.center_of_mass[2] missing");
}

double axis_throttle(float value)
{
    // DCS common throttle axis: -1 = full, +1 = idle.
    return std::clamp((1.0 - value) * 0.5, 0.0, 1.0);
}

double afterburner(double lever)
{
    // Visual-only afterburner stage: 0 below 0.9 lever, 1 at full.
    return std::max(0.0, (lever - 0.9) * 10.0);
}

void set_gear(bool down)
{
    if (!down && state.position_y - state.surface_height < gear_min_height) {
        dcs::log(LOG_CATEGORY, "gear up refused: on the ground");
        return;
    }
    gear_down = down;
    dcs::log(LOG_CATEGORY, down ? "gear down" : "gear up");
}

void finish_refueling()
{
    if (!refueling.active || sim_time - refueling.last_time < 1.0) return;
    refueling.active = false;
    const double duration = refueling.last_time - refueling.start_time;
    const double added = state.fuel - refueling.start_fuel;
    dcs::log(LOG_CATEGORY, "refueling_add_fuel: stopped at %.1f kg, +%.1f kg in %.1f s (%.1f kg/s, %u calls)",
             state.fuel, added, duration, duration > 0.0 ? added / duration : 0.0, refueling.calls);
}

void reset()
{
    pitch_input = roll_input = rudder_input = 0.0;
    throttle = throttle_left = throttle_right = 0.0;
    throttle_step = 0;
    piston_gain = 0.0, piston_rpm = -1.0, piston_mixture = 1.0, piston_related_rpm = -1.0; // same as command 3140
    brake_left = brake_right = false;
    launch_bar = false;
    hook_down = false;
    hook_position = 0.0;
    probe_out = false;
    probe_position = 0.0;
    gear_down = true;
    gear_position = 1.0;
    catapult = Catapult::Off;
    catapult_sent = false;
    chute_deployed = false;
    chute_released = false;
    chute_stage = chute_time = chute_pitch = chute_yaw = 0.0;
    fuel_logged = false;
    fuel_logs = damage_logs = failure_logs = repair_logs = 0;
    immortal_option = unlimited_fuel_option = easy_flight_option = {};
    for (ContactSample& contact : contacts) contact = ContactSample{};
    sim_time = next_force_log = 0.0;
    open_force_log();
    dcs::reset_parameters();
}
}

// Lifecycle ------------------------------------------------------------------------------

void module_initialize()
{
    dcs::log(LOG_CATEGORY, "loaded");
    sync_device::register_factory();
    radar_texture::install();
}

void module_release()
{
    sync_device::unregister_factory();
    ground_radar::release();
    radar_texture::remove();
    dcs::log(LOG_CATEGORY, "module release");
}

void configure(const char* path)
{
    dcs::log(LOG_CATEGORY, "configure: %s", path ? path : "");
    log_lua_config(path);
}

void cold_start()
{
    start_mode = "cold";
    reset();
    radio::reset();
    ground_radar::reset();
    air_radar_pages::reset();
    engines_running = false;
    dcs::log(LOG_CATEGORY, "cold start");
}

void hot_start()
{
    start_mode = "hot";
    reset();
    radio::reset();
    ground_radar::reset();
    air_radar_pages::reset();
    engines_running = true;
    dcs::log(LOG_CATEGORY, "hot start");
}

void air_start()
{
    start_mode = "air";
    reset();
    radio::reset();
    ground_radar::reset();
    air_radar_pages::reset();
    engines_running = true;
    dcs::log(LOG_CATEGORY, "air start");
}

void release()
{
    // Do not dereference cockpit handles during teardown.
    radio::reset();
    ground_radar::release();
    close_force_log();
    sim_time = 0.0;
    dcs::log(LOG_CATEGORY, "release");
}

void set_plugin_path(const char* path)
{
    char value[sizeof(last_plugin_path)];
    std::snprintf(value, sizeof(value), "%s", path ? path : "<null>");
    if (std::strcmp(last_plugin_path, value) == 0) return;
    std::snprintf(last_plugin_path, sizeof(last_plugin_path), "%s", value);
    dcs::log(LOG_CATEGORY, "plugin_data_install_path: %s", last_plugin_path);
}

// Input and simulation -------------------------------------------------------------------

void command(int command, float value)
{
    // Cockpit parts first; the first part that handles the command ends the chain.
    if (radio::command(command, value)) return;
    if (ground_radar::command(command, value)) return;

    switch (command) {
    case 2001: pitch_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2002: roll_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2003: rudder_input = std::clamp(static_cast<double>(value), -1.0, 1.0); break;
    case 2004: throttle = throttle_left = throttle_right = axis_throttle(value); break;
    case 2005: throttle_left = axis_throttle(value); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 2006: throttle_right = axis_throttle(value); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 66: throttle = std::min(1.0, throttle + 0.08); throttle_left = throttle_right = throttle; break;
    case 67: throttle = std::max(0.0, throttle - 0.08); throttle_left = throttle_right = throttle; break;
    case 165: throttle_left = std::min(1.0, throttle_left + 0.08); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 166: throttle_left = std::max(0.0, throttle_left - 0.08); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 167: throttle_right = std::min(1.0, throttle_right + 0.08); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 168: throttle_right = std::max(0.0, throttle_right - 0.08); throttle = (throttle_left + throttle_right) * 0.5; break;
    case 1032: throttle_step = 1; break;
    case 1033: throttle_step = -1; break;
    case 1034: throttle_step = 0; break;
    case 3114: launch_bar = !launch_bar; break; // device_commands.EFM.LAUNCH_BAR_TOGGLE
    case 3121: // device_commands.EFM.EFFECT_START
        effect_queue.emplace_back(effect_subtype, 1.0f);
        effect_subtype = effect_subtype >= 2 ? 0 : effect_subtype + 1;
        break;
    case 3122: // device_commands.EFM.EFFECT_STOP: gain 0 on every subtype
        for (int subtype = 0; subtype <= 2; ++subtype) effect_queue.emplace_back(subtype, 0.0f);
        break;
    case 3140: case 3141: case 3142: case 3143: case 3144: case 3145: case 3146: case 3147:
    case 3148: case 3149: { // device_commands.EFM.PISTON
        if (command == 3140) { piston_gain = 0.0; piston_rpm = -1.0; piston_mixture = 1.0; piston_related_rpm = -1.0; }
        if (command == 3148 || command == 3149)
            piston_related_rpm = std::clamp(std::max(piston_related_rpm, 0.0) + (command == 3149 ? 0.05 : -0.05), 0.0, 1.275);
        if (command == 3147) piston_rpm = std::clamp(static_cast<double>(value), -1.0, 3000.0); // set RPM (LoSetCommand)
        if (command == 3141 || command == 3142) piston_gain = std::clamp(piston_gain + (command == 3142 ? 0.1 : -0.1), 0.0, 1.0);
        if (command == 3143 || command == 3144) piston_rpm = std::clamp(std::max(piston_rpm, 0.0) + (command == 3144 ? 50.0 : -50.0), 0.0, 3000.0);
        if (command == 3145 || command == 3146) piston_mixture = std::clamp(piston_mixture + (command == 3146 ? 0.05 : -0.05), 0.4, 1.4);
        dcs::log(LOG_CATEGORY, "piston exhaust: gain %.1f rpm %.0f mixture %.2f related rpm %.2f",
                 piston_gain, piston_rpm, piston_mixture, piston_related_rpm);
        break;
    }
    case 68: set_gear(!gear_down); break; // iCommandPlaneGear
    case 430: set_gear(false); break;     // iCommandPlaneGearUp
    case 431: set_gear(true); break;      // iCommandPlaneGearDown
    case 69: hook_down = !hook_down; dcs::log(LOG_CATEGORY, hook_down ? "hook down" : "hook up"); break; // iCommandPlaneHook
    case 155: probe_out = !probe_out; dcs::log(LOG_CATEGORY, probe_out ? "probe out" : "probe in"); break; // iCommandPlaneAirRefuel
    case 74: brake_left = brake_right = true; break;
    case 75: brake_left = brake_right = false; break;
    case 961: brake_left = true; break;
    case 962: brake_left = false; break;
    case 963: brake_right = true; break;
    case 964: brake_right = false; break;
    case 76: // The first press deploys; another press cuts the one-use chute.
        if (!chute_released) {
            if (chute_deployed) {
                chute_released = true;
                chute_deployed = false;
                chute_stage = chute_pitch = chute_yaw = 0.0;
            } else {
                chute_deployed = true;
            }
        }
        break;
    // Engines Start (309) runs the autostart sequence (Cockpit/Scripts/Macro_sequencies.lua),
    // which sends 3150 (device_commands.EFM.ENGINES_START) to start the engines.
    case 3150: engines_running = true; dcs::log(LOG_CATEGORY, "engines start"); break;
    case 310: engines_running = false; dcs::log(LOG_CATEGORY, "engines stop"); break;
    default: break;
    }
}

void simulate(double dt)
{
    sim_time += dt;
    if (sim_time >= next_force_log) {
        next_force_log = sim_time + force_log_interval;
        write_force_log();
    }
    radio::update();
    // Body-axis yaw turns about +Y (up), so positive yaw is to the left; heading is clockwise from north.
    ground_radar::set_state(state.position.x, state.position.y, state.position.z, -state.yaw);
    ground_radar::update(dt);
    air_radar_pages::update(dt);
    finish_refueling();
    if (chute_deployed && dt > 0.0) {
        // Arg 35: extract in the first half, unfold in the second half.
        chute_stage = std::min(1.0, chute_stage + dt / 3.0);
        chute_time += dt;
        const double opening = std::clamp((chute_stage - 0.5) * 2.0, 0.0, 1.0);
        chute_pitch = opening * 0.35 * std::sin(chute_time * 2.3);
        chute_yaw = opening * 0.35 * std::sin(chute_time * 1.7 + 0.8);
    }
    if (dt > 0.0) {
        const double step = dt / hook_travel_time;
        hook_position = hook_down ? std::min(1.0, hook_position + step)
                                  : std::max(0.0, hook_position - step);
        const double probe_step = dt / probe_travel_time;
        probe_position = probe_out ? std::min(1.0, probe_position + probe_step)
                                   : std::max(0.0, probe_position - probe_step);
        const double gear_step = dt / gear_travel_time;
        gear_position = gear_down ? std::min(1.0, gear_position + gear_step)
                                  : std::max(0.0, gear_position - gear_step);
    }
    if (throttle_step != 0) {
        throttle = std::clamp(throttle + throttle_step * std::max(0.0, dt) * 0.35, 0.0, 1.0);
        throttle_left = throttle_right = throttle;
    }
    const double air_x = state.velocity.x - state.wind.x;
    const double air_y = state.velocity.y - state.wind.y;
    const double air_z = state.velocity.z - state.wind.z;
    const double speed = std::sqrt(air_x * air_x + air_y * air_y + air_z * air_z);
    const double q = 0.5 * state.density * speed * speed;
    // Placeholder zero-angle lift; tune the coefficients for an actual airframe.
    const double cl = std::clamp(0.45 + 4.5 * state.aoa, -2.5, 2.5);
    const double drag = q * wing_area * (0.025 + 0.06 * cl * cl);
    // A 2.6 m diameter drag chute; the additional force follows relative wind.
    const double opening = std::clamp((chute_stage - 0.5) * 2.0, 0.0, 1.0);
    const double total_drag = drag + q * 5.3 * 1.2 * opening;
    total_force.x = max_thrust * (engines_running ? throttle : 0.0) - total_drag * air_x / std::max(1.0, speed);
    total_force.y = q * wing_area * cl - total_drag * air_y / std::max(1.0, speed);
    total_force.z = -total_drag * air_z / std::max(1.0, speed);

    // Basic static stability and rate damping; the pilot's stick commands moments.
    // Pitch stability holds the 1 g trim AoA (lift = weight; cl = 0.45 + 4.5 * aoa), not AoA 0:
    // at AoA 0 the cl of 0.45 lifts several times the weight at speed and the nose keeps rising.
    const double effectiveness = q * wing_area;
    const double trim_cl = effectiveness > 1.0 ? state.mass * 9.81 / effectiveness : 0.45;
    const double trim_aoa = std::clamp((trim_cl - 0.45) / 4.5, -0.1, 0.2);
    total_moment.x = effectiveness * 1.5 * roll_input - effectiveness * 1.5 * state.rates.x;
    total_moment.y = -effectiveness * rudder_input - effectiveness * 2.0 * state.rates.y; // +rudder = nose right
    total_moment.z = effectiveness * (1.5 * pitch_input - 2.0 * (state.aoa - trim_aoa) - 3.0 * state.rates.z);
}

// Mass/fuel ------------------------------------------------------------------------------

void set_internal_fuel(double amount)
{
    state.fuel = amount;
    if (!fuel_logged || std::fabs(amount - last_logged_fuel) >= 10.0) {
        fuel_logged = true;
        last_logged_fuel = amount;
        if (fuel_logs++ < 12) dcs::log(LOG_CATEGORY, "set_internal_fuel: %.2f kg", amount);
        else if (fuel_logs == 13) dcs::log(LOG_CATEGORY, "set_internal_fuel: further logs suppressed");
    }
}

void refuel(double amount)
{
    if (!refueling.active) {
        refueling = Refueling{true, sim_time, sim_time, state.fuel, 0};
        dcs::log(LOG_CATEGORY, "refueling_add_fuel: started at %.1f kg (+%.3f kg per call)", state.fuel, amount);
    }
    state.fuel += amount;
    refueling.last_time = sim_time;
    ++refueling.calls;
}

// Called once per fuel tank at spawn: station = zero-based pylon index (pylon 2 -> 1), fuel = tank fuel
// mass in kg (F-5 150 gal: 442 kg, without the tank's own mass), x/y/z = pylon position in body axes.
void set_external_fuel(int station, double fuel, double x, double y, double z)
{
    if (station >= 0 && station < MAX_EXTERNAL_STATIONS) {
        if (std::fabs(state.external_fuel[station] - fuel) >= 1.0 || fuel == 0.0)
            dcs::log(LOG_CATEGORY, "set_external_fuel: station %d = %.1f kg at (%.2f, %.2f, %.2f)", station, fuel, x, y, z);
        state.external_fuel[station] = fuel;
    } else dcs::log(LOG_CATEGORY, "set_external_fuel: station %d out of range (%.1f kg)", station, fuel);
}

double external_fuel()
{
    double total = 0.0;
    for (double station : state.external_fuel) total += station;
    return total;
}

// Gear -----------------------------------------------------------------------------------

void suspension_feedback(int index, const ed_fm_suspension_info* info)
{
    // index is the FM/config.lua suspension order: nose, left main, right main.
    if (!info || index < 0 || index >= contact_count) return;
    contacts[index].info = *info;
    ++contacts[index].calls;
}

// Events ---------------------------------------------------------------------------------

bool push_event(const ed_fm_simulation_event& in)
{
    if (in.event_type == ED_FM_EVENT_CARRIER_HOOKED) {
        // 1: hook caught a wire; 2: unhooked (arrestment finished or cancelled).
        dcs::log(LOG_CATEGORY, "hook event in: %.0f", in.event_params[0]);
        return true;
    }
    if (in.event_type != ED_FM_EVENT_CARRIER_CATAPULT) return false;
    dcs::log(LOG_CATEGORY, "catapult event in: %.0f", in.event_params[0]);
    const int phase = static_cast<int>(in.event_params[0]);
    if (phase == 1) { catapult = Catapult::NotReady; catapult_sent = false; }
    else if (phase == 2) catapult = Catapult::Launching;
    else if (phase == 3) catapult = Catapult::Off;
    return true;
}

bool pop_event(ed_fm_simulation_event& out)
{
    if (!effect_queue.empty()) {
        const auto [subtype, gain] = effect_queue.front();
        effect_queue.pop_front();
        out = {};
        out.event_type = ED_FM_EVENT_EFFECT;
        strcpy_s(out.event_message, sizeof(out.event_message), "JetEngineStartup");
        out.event_params[0] = static_cast<float>(subtype);
        out.event_params[1] = gain;
        dcs::log(LOG_CATEGORY, "effect event out: JetEngineStartup subtype %d gain %.1f", subtype, gain);
        return true;
    }
    const bool ready = std::max(throttle_left, throttle_right) >= catapult_ready_throttle;
    if (catapult == Catapult::NotReady && (!catapult_sent || ready)) {
        out = {};
        out.event_type = ED_FM_EVENT_CARRIER_CATAPULT;
        out.event_params[0] = ready ? 1.0f : 0.0f;
        if (ready) {
            // Start delay [s], end speed [m/s], mean engine thrust [N]. The box
            // airframe needs ~90 m/s for cl ~1 at 19 t (wing_area 36 m^2).
            out.event_params[1] = 3.0f;
            out.event_params[2] = catapult_end_speed;
            out.event_params[3] = static_cast<float>(max_thrust * throttle);
        }
        catapult_sent = true;
        if (ready) catapult = Catapult::Waiting;
        dcs::log(LOG_CATEGORY, ready ? "catapult event out: ready" : "catapult event out: not ready");
        return true;
    }
    if (catapult == Catapult::Waiting && !ready) {
        out = {};
        out.event_type = ED_FM_EVENT_CARRIER_CATAPULT;
        out.event_params[0] = 0.0f;
        catapult = Catapult::NotReady;
        dcs::log(LOG_CATEGORY, "catapult event out: not ready (throttle back)");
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

void draw_args(float* args, std::size_t size)
{
    // Gear extension args 0 (nose), 3 (right), 5 (left); the EDM folds each leg at 0.
    if (size > 5) args[0] = args[3] = args[5] = static_cast<float>(gear_position);
    // Standard exterior rudder argument.
    if (size > 17) args[17] = static_cast<float>(rudder_input);
    if (size > 35) args[35] = static_cast<float>(chute_stage);
    if (size > 36) args[36] = static_cast<float>(chute_pitch);
    if (size > 37) args[37] = static_cast<float>(chute_yaw);
    if (size > 85) args[85] = launch_bar ? 1.0f : 0.0f;
    if (size > 25) args[25] = static_cast<float>(hook_position);
    if (size > 22) args[22] = static_cast<float>(probe_position);
    // Piston exhaust test values for the cockpit display (Systems/Front_Panel.lua reads args 980..983, arguments.EXTERIOR.PISTON).
    if (size > 983) {
        args[980] = static_cast<float>(piston_gain);
        args[981] = static_cast<float>(piston_rpm);
        args[982] = static_cast<float>(piston_mixture);
        args[983] = static_cast<float>(piston_related_rpm);
    }
    // Afterburner flames: arg 28 right engine, arg 29 left engine.
    if (size > 29) {
        args[28] = static_cast<float>(afterburner(throttle_right));
        args[29] = static_cast<float>(afterburner(throttle_left));
    }
}

double param(unsigned index)
{
    // Control positions: mainpanel base_gauge_* controllers read them, and in multicrew DCS
    // sends them to the other crew clients as commands 2001-2003 (pitch and roll negated).
    if (index == ED_FM_FC3_STICK_PITCH) return -pitch_input;
    if (index == ED_FM_FC3_STICK_ROLL) return -roll_input;
    if (index == ED_FM_FC3_RUDDER_PEDALS) return rudder_input;
    // Each suspension parameter group has ten entries; FM/config.lua defines
    // nose, left main and right main contacts in that order.
    if (index >= ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT &&
        index < ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT + 30) {
        const unsigned slot = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) / 10;
        const unsigned field = (index - ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT) % 10;
        if (field == 0) return slot == 1 ? (brake_left ? 1.0 : 0.0) : slot == 2 ? (brake_right ? 1.0 : 0.0) : 0.0;
        if (field == 1) return gear_position;                    // GEAR_POST_STATE
        if (field == 2) return gear_position <= 0.0 ? 1.0 : 0.0; // UP_LOCK
        if (field == 3) return gear_position >= 1.0 ? 1.0 : 0.0; // DOWN_LOCK
        if (field == 4 && slot == 0) return nose_caster ? 0.0 : -rudder_input * gear_yaw_limit;
        if (field == 5 && slot == 0) return nose_caster ? 1.0 : 0.0;
        return 0.0;
    }
    const double on = engines_running ? 1.0 : 0.0;
    const double left = on * throttle_left;
    const double right = on * throttle_right;
    const double left_force = max_thrust * 0.5 * left;
    const double right_force = max_thrust * 0.5 * right;
    switch (index) {
    case ED_FM_CAN_ACCEPT_FUEL_FROM_TANKER: return 1.0;
    case ED_FM_ANTI_SKID_ENABLE: return anti_skid ? 1.0 : 0.0;
    case ED_FM_ENGINE_1_RPM: return on * (60.0 + 40.0 * left);
    case ED_FM_ENGINE_1_RELATED_RPM: return on * (0.6 + 0.4 * left);
    // Core values follow the throttle: LoGetEngineInfo().RPM and the
    // Supercarrier run-up check read them.
    // Idle 60 %: avSimpleElectricSystem AC generators supply power above 0.5 RELATED_RPM.
    // CORE_RPM: 60..100 here (percent-like). The header defines it as shaft RPM for piston
    // engines; the piston stack fire and sound read it as absolute RPM, so DebugMod-Piston
    // sets it with the piston keys (piston_rpm).
    case ED_FM_ENGINE_1_CORE_RPM: return piston_rpm >= 0.0 ? piston_rpm : on * (60.0 + 40.0 * left);
    case ED_FM_ENGINE_1_GAIN: return piston_gain;
    case ED_FM_ENGINE_1_MIXTURE_ALPHA: return piston_mixture;
    case ED_FM_ENGINE_1_CORE_RELATED_RPM: return piston_related_rpm >= 0.0 ? piston_related_rpm : on * (0.6 + 0.4 * left);
    case ED_FM_ENGINE_1_THRUST: return left_force;
    case ED_FM_ENGINE_1_CORE_THRUST: return left_force;
    case ED_FM_ENGINE_1_RELATED_THRUST: return left;
    case ED_FM_ENGINE_1_CORE_RELATED_THRUST: return left;
    case ED_FM_ENGINE_1_COMBUSTION: return on;
    case ED_FM_ENGINE_2_RPM: return on * (60.0 + 40.0 * right);
    case ED_FM_ENGINE_2_RELATED_RPM: return on * (0.6 + 0.4 * right);
    case ED_FM_ENGINE_2_CORE_RPM: return on * (60.0 + 40.0 * right);
    case ED_FM_ENGINE_2_CORE_RELATED_RPM: return on * (0.6 + 0.4 * right);
    case ED_FM_ENGINE_2_THRUST: return right_force;
    case ED_FM_ENGINE_2_CORE_THRUST: return right_force;
    case ED_FM_ENGINE_2_RELATED_THRUST: return right;
    case ED_FM_ENGINE_2_CORE_RELATED_THRUST: return right;
    case ED_FM_ENGINE_2_COMBUSTION: return on;
    default: return 0.0;
    }
}

// Options/damage -------------------------------------------------------------------------

void set_immortal(bool value)
{
    log_option_change("set_immortal", value, immortal_option);
}

void set_unlimited_fuel(bool value)
{
    log_option_change("unlimited_fuel", value, unlimited_fuel_option);
}

void set_easy_flight(bool value)
{
    log_option_change("set_easy_flight", value, easy_flight_option);
}

void planned_failure(const char* failure)
{
    if (failure_logs++ < 16) dcs::log(LOG_CATEGORY, "on_planned_failure: %.260s", failure ? failure : "<null>");
    else if (failure_logs == 17) dcs::log(LOG_CATEGORY, "on_planned_failure: further logs suppressed");
}

void damage(int element, double integrity)
{
    if (damage_logs++ < 32) dcs::log(LOG_CATEGORY, "on_damage: element=%d integrity=%.4f", element, integrity);
    else if (damage_logs == 33) dcs::log(LOG_CATEGORY, "on_damage: further logs suppressed");
}

void repair()
{
    if (repair_logs++ < 8) dcs::log(LOG_CATEGORY, "repair called");
    else if (repair_logs == 9) dcs::log(LOG_CATEGORY, "repair: further logs suppressed");
    // DCS calls this with the aircraft raised, about 10 s before lowering it: set the gear down
    // at once (no travel) so that after a gear-up landing it is set down on its wheels.
    gear_down = true;
    gear_position = 1.0;
}
}
