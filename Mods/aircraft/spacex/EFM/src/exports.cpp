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

using namespace super_heavy;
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

EFM_EXPORT void ed_fm_set_atmosphere(double h, double, double, double ro, double p,
                                     double, double, double)
{
    state.altitude = h;
    state.density = std::max(0.0, ro);
    state.pressure = std::max(0.0, p);
}

EFM_EXPORT void ed_fm_set_current_mass_state(double mass, double x, double y, double z,
                                             double ix, double iy, double iz)
{
    aircraft::set_mass_state(mass, x, y, z, ix, iy, iz);
}

EFM_EXPORT void ed_fm_set_current_state(
    double, double, double, double vx, double vy, double vz,
    double px, double py, double pz, double, double, double,
    double omega_x, double omega_y, double omega_z,
    double qx, double qy, double qz, double qw)
{
    state.world_velocity = {vx, vy, vz};
    state.position = {px, py, pz};
    state.world_rates = {omega_x, omega_y, omega_z};
    state.quat[0] = qx; state.quat[1] = qy; state.quat[2] = qz; state.quat[3] = qw;
}

EFM_EXPORT void ed_fm_set_current_state_body_axis(
    double, double, double, double vx, double vy, double vz,
    double wind_x, double wind_y, double wind_z, double, double, double,
    double omega_x, double omega_y, double omega_z, double, double pitch, double roll,
    double, double)
{
    state.velocity = {vx, vy, vz};
    state.wind = {wind_x, wind_y, wind_z};
    state.rates = {omega_x, omega_y, omega_z};
    state.euler_pitch = pitch;
    state.euler_roll = roll;
}

EFM_EXPORT void ed_fm_set_surface(double h, double, unsigned, double, double, double)
{
    state.surface_height = h;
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

EFM_EXPORT bool ed_fm_change_mass(double& delta_mass, double& x, double& y, double& z,
                                  double& moi_x, double& moi_y, double& moi_z)
{
    return aircraft::change_mass(delta_mass, x, y, z, moi_x, moi_y, moi_z);
}

EFM_EXPORT void ed_fm_set_internal_fuel(double amount) { state.fuel = amount; }
EFM_EXPORT double ed_fm_get_internal_fuel() { return state.fuel; }

EFM_EXPORT void ed_fm_set_external_fuel(int station, double amount, double x, double y, double z)
{
    aircraft::set_external_fuel(station, amount, x, y, z);
}

EFM_EXPORT double ed_fm_get_external_fuel() { return state.external_fuel; }

// Gear -----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info* info)
{
    aircraft::suspension_feedback(idx, info);
}

EFM_EXPORT void ed_fm_on_damage(int element, double integrity) { aircraft::damage(element, integrity); }

// Draw args ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_draw_args_v2(float* args, size_t size) { aircraft::draw_args(args, size); }

// Params ---------------------------------------------------------------------------------

EFM_EXPORT double ed_fm_get_param(unsigned index) { return aircraft::param(index); }
