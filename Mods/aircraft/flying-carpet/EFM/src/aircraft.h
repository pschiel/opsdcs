/*
 * aircraft.h - Flying Carpet aircraft: DCS inputs, starts, simulate order, commands, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include <cstddef>

struct ed_fm_simulation_event;

namespace flying_carpet::aircraft
{
inline constexpr char LOG_CATEGORY[] = "FlyingCarpet.EFM";

struct Vec3
{
    double x = 0.0, y = 0.0, z = 0.0;
};

// DCS inputs, written by exports.cpp before each simulate. Body frame: +X forward, +Y up, +Z right.
struct State
{
    double density = 1.225;      // kg/m^3
    double fuel = 0.0;           // kg, internal
    double mass = 0.0;           // kg
    Vec3 cg;                     // m
    Vec3 inertia;                // kg m^2, principal
    Vec3 position;               // m, world
    double surface_height = 0.0; // m, terrain or object (deck) under the carpet
    Vec3 velocity;               // m/s
    Vec3 wind;                   // m/s
    Vec3 rates;                  // rad/s
    double pitch = 0.0;          // rad
    double roll = 0.0;           // rad
    double aoa = 0.0;            // rad
    bool wheel_contact[3] = {};  // ground contact per suspension (nose, left, right)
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

// Input and simulation
void command(int command, float value);
void simulate(double dt);

// Gear
void suspension_feedback(int index, double vertical_force); // N, acting_force[1]

// Events (Supercarrier catapult)
bool push_event(const ed_fm_simulation_event& in);
bool pop_event(ed_fm_simulation_event& out);

// Outputs
Vec3 force();  // at the CG
Vec3 moment();
Vec3 global_force();       // world frame
Vec3 global_force_point(); // world frame
void draw_args(float* args, std::size_t size);
double param(unsigned index);
}
