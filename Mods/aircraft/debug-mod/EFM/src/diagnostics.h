/*
 * diagnostics.h - dcs.log helpers for the neutral placeholder exports in exports.cpp
 * (category "DebugMod.EFM"): first-call logs and value-change logs of per-frame inputs.
 */

#pragma once

#include "aircraft.h"

#include "dcs/dcs.h"

#include <cmath>

// First call of a callback: logs "<name>: first call <details>".
#define FIRST_CALL(name, format, ...)                                                          \
    do {                                                                                       \
        static bool seen = false;                                                              \
        if (!seen) {                                                                           \
            seen = true;                                                                       \
            dcs::log(debug_mod::aircraft::LOG_CATEGORY, name ": first call " format, ##__VA_ARGS__); \
        }                                                                                      \
    } while (0)

namespace debug_mod::diagnostics
{
// ed_fm_set_surface: logs when the surface type changes or h_obj moves by more than 1 m.
inline void surface(double h, double h_obj, unsigned surface_type, double nx, double ny, double nz)
{
    static unsigned last_type = ~0u;
    static double last_h_obj = 1e30;
    if (!(surface_type != last_type || std::fabs(h_obj - last_h_obj) > 1.0)) return;
    dcs::log(aircraft::LOG_CATEGORY, "set_surface: h=%.3f h_obj=%.3f type=%u normal=(%.3f, %.3f, %.3f)",
             h, h_obj, surface_type, nx, ny, nz);
    last_type = surface_type;
    last_h_obj = h_obj;
}

// ed_fm_set_clouds_density: logs density or precipitation changes above 0.1.
inline void clouds(const atmo_clouds_and_precipation& info)
{
    static float last_density = -2.0f, last_precipitation = -2.0f;
    if (!(std::fabs(info.density - last_density) > 0.1f || std::fabs(info.precipation - last_precipitation) > 0.1f)) return;
    dcs::log(aircraft::LOG_CATEGORY, "set_clouds_density: density=%.2f precipitation=%.2f", info.density, info.precipation);
    last_density = info.density;
    last_precipitation = info.precipation;
}
}
