/*
 * aircraft.h - Debug Mod aircraft: DCS inputs, starts, simulate order, commands, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include "FM/wHumanCustomPhysicsAPI.h"

#include <cstddef>

namespace debug_mod::aircraft
{
inline constexpr char LOG_CATEGORY[] = "DebugMod.EFM";

struct Vec3
{
    double x = 0.0, y = 0.0, z = 0.0;
};

inline constexpr int MAX_EXTERNAL_STATIONS = 64;

// DCS inputs, written by exports.cpp before each simulate. Body frame: +X forward, +Y up, +Z right.
struct State
{
    double density = 1.225; // kg/m^3
    double fuel = 0.0;      // kg, internal
    double mass = 0.0;      // kg
    Vec3 cg;                // m
    Vec3 inertia;           // kg m^2
    Vec3 velocity;          // m/s
    Vec3 wind;              // m/s
    Vec3 rates;             // rad/s
    double aoa = 0.0;       // rad
    // Height of the aircraft position above the surface under it: ed_fm_set_current_state py
    // minus ed_fm_set_surface h. Gear retraction is refused near the ground.
    double position_y = 1e6;    // m, world
    double surface_height = 0.0; // m, world
    Vec3 position;               // m, world (x north, y up, z east): ed_fm_set_current_state
    double yaw = 0.0;            // rad: ed_fm_set_current_state_body_axis
    // ed_fm_set_external_fuel: zero-based pylon index -> tank fuel in kg. Kept across starts.
    double external_fuel[MAX_EXTERNAL_STATIONS] = {};
};

extern State state;

// Lifecycle
void module_initialize(); // DLL loaded, before cockpit scripts
void module_release();
void configure(const char* path);
void cold_start();
void hot_start();
void air_start();
void release();
void set_plugin_path(const char* path);

// Input and simulation
void command(int command, float value);
void simulate(double dt);

// Mass/fuel
void set_internal_fuel(double amount);
void refuel(double amount);
void set_external_fuel(int station, double fuel, double x, double y, double z);
double external_fuel();

// Gear
void suspension_feedback(int index, const ed_fm_suspension_info* info);

// Events
bool push_event(const ed_fm_simulation_event& in);
bool pop_event(ed_fm_simulation_event& out);

// Outputs
Vec3 force();  // at the CG
Vec3 moment();
void draw_args(float* args, std::size_t size);
double param(unsigned index);

// Options/damage: notifications, logged only
void set_immortal(bool value);
void set_unlimited_fuel(bool value);
void set_easy_flight(bool value);
void planned_failure(const char* failure);
void damage(int element, double integrity);
void repair();
}
