/*
 * aircraft.h - S-64 Skycrane aircraft: DCS inputs, starts, simulate order, commands, outputs.
 *
 * exports.cpp stores DCS inputs in aircraft::state and forwards the FM callbacks here.
 */

#pragma once

#include <cstddef>

namespace skycrane::aircraft
{
inline constexpr char LOG_CATEGORY[] = "Skycrane.EFM";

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
void draw_args(float* args, size_t size); // exterior draw arguments (rotor phase)
}
