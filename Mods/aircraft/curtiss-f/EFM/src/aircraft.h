/*
 * aircraft.h - Curtiss Model F aircraft: DCS inputs, starts, simulate order, commands, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include <cstddef>

namespace curtiss_f::aircraft
{
inline constexpr char LOG_CATEGORY[] = "CurtissF.EFM";

struct Vec3
{
    double x = 0.0, y = 0.0, z = 0.0;
};

// DCS inputs, written by exports.cpp before each simulate. Body frame: +X forward, +Y up, +Z right.
struct State
{
    double density = 1.225; // kg/m^3
    double fuel = 0.0;      // kg, internal
    Vec3 cg;                // m
    Vec3 velocity;          // m/s
    Vec3 wind;              // m/s
    Vec3 rates;             // rad/s
    double yaw = 0.0, pitch = 0.0, roll = 0.0; // rad (ed_fm_set_current_state_body_axis)
    // World frame (ed_fm_set_current_state, ed_fm_set_surface): +X north, +Y up, +Z east
    Vec3 position;                       // m, model origin
    double vertical_speed = 0.0;         // m/s
    double surface_height = 0.0;         // m, terrain or water under the model origin
    double surface_height_objects = 0.0; // m, with objects
    unsigned surface_type = 0;
    Vec3 surface_normal;
    // Set by the exports when DCS sends them; cleared at every start (EFM globals survive a mission restart).
    bool position_seen = false;
    bool surface_seen = false;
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

// Outputs
Vec3 force();  // at the CG
Vec3 moment();
double param(unsigned index);
void draw_args(float* args, size_t size); // exterior draw arguments (propeller, control surfaces)
}
