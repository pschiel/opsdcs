/*
 * aircraft.h - KITT: DCS inputs, starts, simulation, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include <cstddef>

namespace kitt::aircraft
{
inline constexpr char LOG_CATEGORY[] = "KITT.EFM";

struct Vec3
{
    double x = 0.0, y = 0.0, z = 0.0;
};

// One wheel from ed_fm_suspension_feedback, body axes, positions from the model origin
struct Wheel
{
    Vec3 force;               // N on the car (Y up = load)
    Vec3 point;               // m, where it acts (the ground contact)
    double compression = 0.0; // 0..1 of the travel, same as the strut argument
    double wheel_speed = 0.0; // m/s
    double integrity = 0.0;   // 0 = undamaged
    bool received = false;
};

// DCS inputs, written by exports.cpp. Body frame: +X forward, +Y up, +Z right.
struct State
{
    double fuel = 0.0; // kg, internal
    double mass = 0.0; // kg, total
    Vec3 cg;           // m, from the model origin
    Vec3 inertia;      // kg*m^2
    Vec3 velocity;     // m/s
    Vec3 wind;         // m/s
    Vec3 acceleration; // m/s^2
    Vec3 rates;        // rad/s: roll (+ right side down), yaw, pitch
    double yaw = 0.0, pitch = 0.0, roll = 0.0; // rad
    double position_y = 0.0;      // m above sea level, model origin
    double vertical_speed = 0.0;  // m/s, world Y (+ = up)
    double surface_height = 0.0;  // m, ground under the car
    Vec3 surface_normal{0.0, 1.0, 0.0}; // world axes
    unsigned surface_type = 0;
    double air_temperature = 288.15; // K, outside
    double air_density = 1.225;      // kg/m^3
    double speed_of_sound = 340.3;   // m/s
    Wheel wheels[4];                 // FL, FR, RL, RR (FM/config.lua)
};

extern State state;

// Lifecycle
void module_initialize();
void module_release();
void configure(const char* path);
void cold_start();
void hot_start();
void air_start();
void release();

// Input: the axes bound without cockpit_device_id (device_commands.EFM in Cockpit/Scripts/command_defs.lua)
void command(int command, double value);

// Simulation
void simulate(double dt);

// Gear: ed_fm_suspension_feedback
void suspension_feedback(int wheel, const Wheel& info);

// Outputs
Vec3 force();  // N, body axes, at the CG
Vec3 moment(); // N*m, body axes
// Exterior arguments of the controls: steering wheel and pedals.
void draw_args(float* args, size_t size);
// Next change of the fuel mass in kg and its position; false when there is none.
bool change_mass(double& delta, Vec3& position);
double param(unsigned index);

// Damage: integrity of a damage cell (1 = intact), and the repair of all
void damage(int element, double integrity);
void repair();
// ed_fm_set_immortal: DCS's immortal mode for this unit (Options > Gameplay > Immortal, or SSE SetImmortal)
void set_immortal(bool value);
// ed_fm_unlimited_fuel: DCS's unlimited fuel for this unit; the engine burns no fuel then
void set_unlimited_fuel(bool value);
}
