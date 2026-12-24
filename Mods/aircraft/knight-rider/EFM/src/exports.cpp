/*
 * exports.cpp - DCS FM callbacks (API/include/FM/wHumanCustomPhysicsAPI.h).
 *
 * No logic: each export stores a DCS input in aircraft::state or forwards to the part that uses it.
 * Topic order, same in every mod: module lifecycle, FM lifecycle, DCS inputs, input,
 * simulation, forces, mass/fuel, gear, events, draw args, params, options/damage.
 */

#include "aircraft.h"
#include "fm/suspension_log.h"

// With the declarations of DCS, the compiler reports an ed_fm_* function with wrong parameters.
#define EXPORT_ED_FM_PHYSICS_IMP extern "C" __declspec(dllexport)
#include "FM/wHumanCustomPhysicsAPI_ImplementationDeclare.h"

#define EFM_EXPORT extern "C" __declspec(dllexport)

using namespace kitt;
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

EFM_EXPORT void ed_fm_set_current_mass_state(double mass, double x, double y, double z,
                                             double inertia_x, double inertia_y, double inertia_z)
{
    state.mass = mass;
    state.cg = {x, y, z};
    state.inertia = {inertia_x, inertia_y, inertia_z};
}

EFM_EXPORT void ed_fm_set_current_state(double, double, double, double, double vy, double,
                                        double, double py, double,
                                        double, double, double, double, double, double,
                                        double, double, double, double)
{
    state.position_y = py;
    state.vertical_speed = vy;
}

EFM_EXPORT void ed_fm_set_current_state_body_axis(
    double ax, double ay, double az, double vx, double vy, double vz,
    double wind_x, double wind_y, double wind_z,
    double, double, double, double omega_x, double omega_y, double omega_z,
    double yaw, double pitch, double roll, double, double)
{
    state.acceleration = {ax, ay, az};
    state.velocity = {vx, vy, vz};
    state.wind = {wind_x, wind_y, wind_z};
    state.rates = {omega_x, omega_y, omega_z};
    state.yaw = yaw;
    state.pitch = pitch;
    state.roll = roll;
}

EFM_EXPORT void ed_fm_set_surface(double h, double, unsigned surface_type, double nx, double ny, double nz)
{
    state.surface_height = h;
    state.surface_type = surface_type;
    state.surface_normal = {nx, ny, nz};
}

EFM_EXPORT void ed_fm_set_atmosphere(double, double t, double a, double ro, double, double, double, double)
{
    state.air_temperature = t;
    state.speed_of_sound = a;
    state.air_density = ro;
}

// Input ----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_command(int command, float value) { aircraft::command(command, value); }

// Simulation -----------------------------------------------------------------------------

EFM_EXPORT void ed_fm_simulate(double dt) { aircraft::simulate(dt); }

// Forces ---------------------------------------------------------------------------------

// Drive, air and stability help at the CG; moments carry the offsets (chassis.h)
EFM_EXPORT void ed_fm_add_local_force(double& x, double& y, double& z, double& px, double& py, double& pz)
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
                                  double& inertia_x, double& inertia_y, double& inertia_z)
{
    aircraft::Vec3 position;
    if (!aircraft::change_mass(delta_mass, position)) return false;
    x = position.x; y = position.y; z = position.z;
    inertia_x = inertia_y = inertia_z = 0.0;
    return true;
}

EFM_EXPORT void ed_fm_set_internal_fuel(double fuel) { state.fuel = fuel; }
EFM_EXPORT double ed_fm_get_internal_fuel() { return state.fuel; }
EFM_EXPORT void ed_fm_unlimited_fuel(bool value) { aircraft::set_unlimited_fuel(value); }

// Gear -----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info* info)
{
    if (!info) return;
    aircraft::Wheel wheel;
    wheel.force = {info->acting_force[0], info->acting_force[1], info->acting_force[2]};
    wheel.point = {info->acting_force_point[0], info->acting_force_point[1], info->acting_force_point[2]};
    wheel.compression = info->struct_compression;
    wheel.wheel_speed = info->wheel_speed_X;
    wheel.integrity = info->integrity_factor;
    aircraft::suspension_feedback(idx, wheel);
}

// Draw args ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_draw_args_v2(float* array, size_t size) { aircraft::draw_args(array, size); }

// Params ---------------------------------------------------------------------------------

EFM_EXPORT double ed_fm_get_param(unsigned index) { return aircraft::param(index); }

// Options/damage -------------------------------------------------------------------------

EFM_EXPORT void ed_fm_on_damage(int element, double integrity) { aircraft::damage(element, integrity); }
EFM_EXPORT void ed_fm_repair() { aircraft::repair(); }
EFM_EXPORT void ed_fm_set_immortal(bool value) { aircraft::set_immortal(value); }
