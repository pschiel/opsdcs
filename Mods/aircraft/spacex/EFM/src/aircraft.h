/*
 * aircraft.h - Super Heavy booster: DCS inputs, starts, simulate order, commands, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include <cstddef>

struct ed_fm_suspension_info;

namespace super_heavy::aircraft
{
inline constexpr char LOG_CATEGORY[] = "SuperHeavy.EFM";

struct Vec3
{
    double x = 0.0, y = 0.0, z = 0.0;
};

// Suspension contacts in FM/config.lua order: 0-2 base posts WHEEL_F/L/R, 3-4 catch pins PIN_L/R.
inline constexpr int BASE_POSTS = 3, POSTS = 5;

// Suspension feedback of one contact; x, z = contact point, body axes.
struct Contact
{
    double force_y = 0.0, compression = 0.0, integrity = 0.0;
    double x = 0.0, z = 0.0;
};

// DCS inputs, written by exports.cpp before each simulate. Body frame: +X forward, +Y up
// (thrust axis), +Z right. World frame: +x north, +y up, +z east.
struct State
{
    // ed_fm_set_atmosphere
    double altitude = 0.0;      // m
    double density = 1.225;     // kg/m^3
    double pressure = 101325.0; // Pa

    // ed_fm_set_current_mass_state (set_mass_state)
    double mass = 0.0;                   // kg, DCS mass incl. the fuel given by change_mass
    Vec3 cg{0.0, 31.0, 0.0};             // m
    Vec3 inertia{1.2e9, 2.8e6, 1.2e9};   // kg m^2

    // Fuel: booster propellant (internal) and the ship store on station 1 (external)
    double fuel = 0.0;                   // kg, burned by simulate
    double external_fuel = 0.0;          // kg, not consumed
    Vec3 external_pos{0.0, 69.95, 0.0};  // m, store pylon

    // ed_fm_set_current_state_body_axis
    Vec3 velocity;           // m/s
    Vec3 wind;               // m/s
    Vec3 rates;              // rad/s
    double euler_pitch = 0.0, euler_roll = 0.0; // rad

    // ed_fm_set_current_state (world); position is the model origin (booster base), not the CG
    Vec3 position;
    Vec3 world_velocity;
    Vec3 world_rates;
    double quat[4] = {0.0, 0.0, 0.0, 1.0}; // x, y, z, w

    // ed_fm_set_surface, ed_fm_suspension_feedback
    double surface_height = 0.0; // m
    Contact contacts[POSTS];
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

// DCS inputs with bookkeeping
void set_mass_state(double mass, double x, double y, double z, double ix, double iy, double iz);
void set_external_fuel(int station, double amount, double x, double y, double z);
void suspension_feedback(int index, const ed_fm_suspension_info* info);
void damage(int element, double integrity); // ed_fm_on_damage

// Input and simulation
void command(int command, float value);
void simulate(double dt);

// Outputs
Vec3 force(); // at the CG
Vec3 moment();
bool change_mass(double& delta_mass, double& x, double& y, double& z,
                 double& moi_x, double& moi_y, double& moi_z);
void draw_args(float* args, std::size_t size);
double param(unsigned index);
}
