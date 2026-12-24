/*
 * exports.cpp - DCS FM callbacks (API/include/FM/wHumanCustomPhysicsAPI.h).
 *
 * No logic: each export stores a DCS input in aircraft::state or forwards to aircraft::.
 * Topic order, same in every mod: module lifecycle, FM lifecycle, DCS inputs, input,
 * simulation, forces, mass/fuel, gear, events, draw args, params, options/damage.
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"

#include <algorithm>

#define EFM_EXPORT extern "C" __declspec(dllexport)

using namespace flying_carpet;
using aircraft::state;

// Module lifecycle -----------------------------------------------------------------------

EFM_EXPORT void ed_module_initialize() { aircraft::module_initialize(); }
EFM_EXPORT void ed_module_release() { aircraft::module_release(); }
EFM_EXPORT void* ed_module_get_interface() { return nullptr; }

// FM lifecycle ---------------------------------------------------------------------------

EFM_EXPORT void ed_fm_configure(const char* cfg_path) { aircraft::configure(cfg_path); }
EFM_EXPORT void ed_fm_release() { aircraft::release(); }
EFM_EXPORT void ed_fm_cold_start() { aircraft::cold_start(); }
EFM_EXPORT void ed_fm_hot_start() { aircraft::hot_start(); }
EFM_EXPORT void ed_fm_hot_start_in_air() { aircraft::air_start(); }

// DCS inputs -----------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_atmosphere(double, double, double, double ro, double,
                                     double, double, double)
{
    state.density = std::max(0.0, ro);
}

EFM_EXPORT void ed_fm_set_current_mass_state(double mass, double x, double y, double z,
                                             double ix, double iy, double iz)
{
    state.mass = mass;
    state.cg = {x, y, z};
    state.inertia = {ix, iy, iz};
}

EFM_EXPORT void ed_fm_set_surface(double h, double h_obj, unsigned, double, double, double)
{
    state.surface_height = std::max(h, h_obj);
}

EFM_EXPORT void ed_fm_set_current_state(double, double, double, double, double, double,
                                        double px, double py, double pz,
                                        double, double, double, double, double, double,
                                        double, double, double, double)
{
    state.position = {px, py, pz};
}

EFM_EXPORT void ed_fm_set_current_state_body_axis(
    double, double, double, double vx, double vy, double vz,
    double wind_x, double wind_y, double wind_z,
    double, double, double, double omega_x, double omega_y, double omega_z,
    double, double pitch, double roll, double alpha, double)
{
    state.velocity = {vx, vy, vz};
    state.wind = {wind_x, wind_y, wind_z};
    state.rates = {omega_x, omega_y, omega_z};
    state.pitch = pitch;
    state.roll = roll;
    state.aoa = alpha;
}

// Input ----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_command(int command, float value) { aircraft::command(command, value); }

// Simulation -----------------------------------------------------------------------------

EFM_EXPORT void ed_fm_simulate(double dt) { aircraft::simulate(dt); }

// Forces ---------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_add_local_force(double& x, double& y, double& z,
                                      double& px, double& py, double& pz)
{
    const aircraft::Vec3 f = aircraft::force();
    x = f.x; y = f.y; z = f.z;
    px = state.cg.x; py = state.cg.y; pz = state.cg.z;
}

EFM_EXPORT void ed_fm_add_global_force(double& x, double& y, double& z,
                                       double& px, double& py, double& pz)
{
    const aircraft::Vec3 f = aircraft::global_force();
    const aircraft::Vec3 p = aircraft::global_force_point();
    x = f.x; y = f.y; z = f.z;
    px = p.x; py = p.y; pz = p.z;
}

EFM_EXPORT void ed_fm_add_local_moment(double& x, double& y, double& z)
{
    const aircraft::Vec3 m = aircraft::moment();
    x = m.x; y = m.y; z = m.z;
}

// Mass/fuel ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_internal_fuel(double amount) { state.fuel = amount; }
EFM_EXPORT double ed_fm_get_internal_fuel() { return state.fuel; }

// Gear -----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info* info)
{
    if (info) aircraft::suspension_feedback(idx, info->acting_force[1]);
}

// Events ---------------------------------------------------------------------------------

EFM_EXPORT bool ed_fm_push_simulation_event(const ed_fm_simulation_event& in) { return aircraft::push_event(in); }
EFM_EXPORT bool ed_fm_pop_simulation_event(ed_fm_simulation_event& out) { return aircraft::pop_event(out); }

// Draw args ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_draw_args_v2(float* args, size_t size) { aircraft::draw_args(args, size); }

// Params ---------------------------------------------------------------------------------

EFM_EXPORT double ed_fm_get_param(unsigned index) { return aircraft::param(index); }
