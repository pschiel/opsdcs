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

using namespace curtiss_f;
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

EFM_EXPORT void ed_fm_set_surface(double h, double h_obj, unsigned surface_type,
                                  double nx, double ny, double nz)
{
    state.surface_height = h;
    state.surface_height_objects = h_obj;
    state.surface_type = surface_type;
    state.surface_normal = {nx, ny, nz};
    state.surface_seen = true;
}

EFM_EXPORT void ed_fm_set_current_state(double, double, double, double, double vy, double,
                                        double px, double py, double pz,
                                        double, double, double, double, double, double,
                                        double, double, double, double)
{
    state.position = {px, py, pz};
    state.vertical_speed = vy;
    state.position_seen = true;
}

EFM_EXPORT void ed_fm_set_current_mass_state(double, double x, double y, double z,
                                             double, double, double)
{
    state.cg = {x, y, z};
}

EFM_EXPORT void ed_fm_set_current_state_body_axis(
    double, double, double, double vx, double vy, double vz,
    double wind_x, double wind_y, double wind_z,
    double, double, double, double omega_x, double omega_y, double omega_z,
    double yaw, double pitch, double roll, double, double)
{
    state.yaw = yaw;
    state.pitch = pitch;
    state.roll = roll;
    state.velocity = {vx, vy, vz};
    state.wind = {wind_x, wind_y, wind_z};
    state.rates = {omega_x, omega_y, omega_z};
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

EFM_EXPORT void ed_fm_add_local_moment(double& x, double& y, double& z)
{
    const aircraft::Vec3 m = aircraft::moment();
    x = m.x; y = m.y; z = m.z;
}

// Mass/fuel ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_internal_fuel(double amount) { state.fuel = amount; }
EFM_EXPORT double ed_fm_get_internal_fuel() { return state.fuel; }

// Draw args ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_draw_args_v2(float* args, size_t size) { aircraft::draw_args(args, size); }

// Params ---------------------------------------------------------------------------------

EFM_EXPORT double ed_fm_get_param(unsigned index) { return aircraft::param(index); }
