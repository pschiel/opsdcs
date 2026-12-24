/*
 * exports.cpp - DCS FM callbacks (API/include/FM/wHumanCustomPhysicsAPI.h).
 *
 * No logic: each export stores a DCS input in aircraft::state or forwards to aircraft::.
 * Topic order, same in every mod: module lifecycle, FM lifecycle, DCS inputs, input,
 * simulation, forces, mass/fuel, gear, events, draw args, params, options/damage.
 *
 * Debug Mod implements every public callback (API/include/FM/wHumanCustomPhysicsAPI_ImplementationDeclare.h).
 * Placeholders are neutral diagnostics (diagnostics.h): they log their first call to dcs.log
 * ("DebugMod.EFM"), per-frame inputs also log meaningful value changes, and the FM stays unchanged:
 * - *_component and ed_fm_change_mass: DCS calls them while they return true; they return false.
 * - global forces/moments: zero.
 * - legacy ed_fm_set_draw_args / ed_fm_set_fc3_cockpit_draw_args(_v2): read only; ed_fm_set_draw_args_v2
 *   writes the exterior args.
 * - ed_fm_wind_vector_field_update_request: requests no points (field_points_count stays 0).
 */

#include "aircraft.h"
#include "diagnostics.h"

#include "FM/wHumanCustomPhysicsAPI.h"

#include <algorithm>

#define EFM_EXPORT extern "C" __declspec(dllexport)

using namespace debug_mod;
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
EFM_EXPORT void ed_fm_set_plugin_data_install_path(const char* path) { aircraft::set_plugin_path(path); }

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

EFM_EXPORT void ed_fm_set_current_state_body_axis(
    double, double, double, double vx, double vy, double vz,
    double wind_x, double wind_y, double wind_z,
    double, double, double, double omega_x, double omega_y, double omega_z,
    double yaw, double, double, double alpha, double)
{
    state.yaw = yaw;
    state.velocity = {vx, vy, vz};
    state.wind = {wind_x, wind_y, wind_z};
    state.rates = {omega_x, omega_y, omega_z};
    state.aoa = alpha;
}

EFM_EXPORT void ed_fm_set_current_state(double ax, double ay, double az, double vx, double vy, double vz,
                                        double px, double py, double pz,
                                        double, double, double, double, double, double,
                                        double qx, double qy, double qz, double qw)
{
    state.position_y = py;
    state.position = {px, py, pz};
    FIRST_CALL("set_current_state", "a=(%.2f, %.2f, %.2f) v=(%.2f, %.2f, %.2f) p=(%.1f, %.1f, %.1f) q=(%.3f, %.3f, %.3f, %.3f)",
               ax, ay, az, vx, vy, vz, px, py, pz, qx, qy, qz, qw);
}

EFM_EXPORT void ed_fm_set_surface(double h, double h_obj, unsigned surface_type,
                                  double nx, double ny, double nz)
{
    state.surface_height = h;
    diagnostics::surface(h, h_obj, surface_type, nx, ny, nz);
}

EFM_EXPORT void ed_fm_set_clouds_density(const atmo_clouds_and_precipation& info) { diagnostics::clouds(info); }

EFM_EXPORT void ed_fm_wind_vector_field_update_request(wind_vector_field& in_out)
{
    FIRST_CALL("wind_vector_field_update_request", "(points=%u point_size=%u space=%d; requests none)",
               in_out.field_points_count, in_out.field_point_size_in_bytes, static_cast<int>(in_out.space));
}

EFM_EXPORT void ed_fm_wind_vector_field_done() { FIRST_CALL("wind_vector_field_done", ""); }

EFM_EXPORT void ed_fm_set_property_numeric(const char* name, float value)
{
    dcs::log(aircraft::LOG_CATEGORY, "set_property_numeric: %s = %g", name ? name : "(null)", value);
}

EFM_EXPORT void ed_fm_set_property_string(const char* name, const char* value)
{
    dcs::log(aircraft::LOG_CATEGORY, "set_property_string: %s = %s", name ? name : "(null)", value ? value : "(null)");
}

// Input ----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_command(int command, float value) { aircraft::command(command, value); }

// Simulation -----------------------------------------------------------------------------

EFM_EXPORT void ed_fm_simulate(double dt) { aircraft::simulate(dt); }

// Called once on an air start (after ed_fm_hot_start_in_air), with zero yaw/pitch/roll.
EFM_EXPORT bool ed_fm_make_balance(double&, double&, double&, double&, double&, double&,
                                   double&, double&, double&, double&, double&, double&,
                                   double& yaw, double& pitch, double& roll)
{
    dcs::log(aircraft::LOG_CATEGORY, "make_balance: yaw=%.3f pitch=%.3f roll=%.3f (returns false)", yaw, pitch, roll);
    return false;
}

EFM_EXPORT bool ed_fm_enable_debug_info()
{
    FIRST_CALL("enable_debug_info", "(returns false)");
    return false;
}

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

EFM_EXPORT void ed_fm_add_global_force(double& x, double& y, double& z, double& px, double& py, double& pz)
{
    FIRST_CALL("add_global_force", "(returns zero)");
    x = y = z = 0.0;
    px = py = pz = 0.0;
}

EFM_EXPORT void ed_fm_add_global_moment(double& x, double& y, double& z)
{
    FIRST_CALL("add_global_moment", "(returns zero)");
    x = y = z = 0.0;
}

EFM_EXPORT bool ed_fm_add_local_force_component(double&, double&, double&, double&, double&, double&)
{
    FIRST_CALL("add_local_force_component", "(returns false)");
    return false;
}

EFM_EXPORT bool ed_fm_add_global_force_component(double&, double&, double&, double&, double&, double&)
{
    FIRST_CALL("add_global_force_component", "(returns false)");
    return false;
}

EFM_EXPORT bool ed_fm_add_local_moment_component(double&, double&, double&)
{
    FIRST_CALL("add_local_moment_component", "(returns false)");
    return false;
}

EFM_EXPORT bool ed_fm_add_global_moment_component(double&, double&, double&)
{
    FIRST_CALL("add_global_moment_component", "(returns false)");
    return false;
}

// Mass/fuel ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_internal_fuel(double amount) { aircraft::set_internal_fuel(amount); }
EFM_EXPORT double ed_fm_get_internal_fuel() { return state.fuel; }
EFM_EXPORT void ed_fm_refueling_add_fuel(double amount) { aircraft::refuel(amount); }

EFM_EXPORT void ed_fm_set_external_fuel(int station, double fuel, double x, double y, double z)
{
    aircraft::set_external_fuel(station, fuel, x, y, z);
}

EFM_EXPORT double ed_fm_get_external_fuel()
{
    const double total = aircraft::external_fuel();
    FIRST_CALL("get_external_fuel", "(%.1f kg)", total);
    return total;
}

EFM_EXPORT bool ed_fm_change_mass(double&, double&, double&, double&, double&, double&, double&)
{
    FIRST_CALL("change_mass", "(returns false)");
    return false;
}

// Gear -----------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info* info)
{
    aircraft::suspension_feedback(idx, info);
}

// Events ---------------------------------------------------------------------------------

EFM_EXPORT bool ed_fm_push_simulation_event(const ed_fm_simulation_event& in) { return aircraft::push_event(in); }
EFM_EXPORT bool ed_fm_pop_simulation_event(ed_fm_simulation_event& out) { return aircraft::pop_event(out); }

// Draw args ------------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_draw_args_v2(float* args, size_t size) { aircraft::draw_args(args, size); }

EFM_EXPORT void ed_fm_set_draw_args(EdDrawArgument* array, size_t size)
{
    FIRST_CALL("set_draw_args (legacy)", "size=%zu arg0=%.2f (read only)", size, size ? array[0].f : 0.0f);
}

EFM_EXPORT void ed_fm_set_fc3_cockpit_draw_args(EdDrawArgument*, size_t size)
{
    FIRST_CALL("set_fc3_cockpit_draw_args (legacy)", "size=%zu (read only)", size);
}

EFM_EXPORT void ed_fm_set_fc3_cockpit_draw_args_v2(float*, size_t size)
{
    FIRST_CALL("set_fc3_cockpit_draw_args_v2", "size=%zu (read only)", size);
}

EFM_EXPORT bool ed_fm_LERX_vortex_update(unsigned idx, LERX_vortex&)
{
    FIRST_CALL("LERX_vortex_update", "idx=%u (returns false)", idx);
    return false;
}

// Params ---------------------------------------------------------------------------------

EFM_EXPORT double ed_fm_get_param(unsigned index) { return aircraft::param(index); }

EFM_EXPORT double ed_fm_get_shake_amplitude()
{
    FIRST_CALL("get_shake_amplitude", "(returns 0)");
    return 0.0;
}

// Options/damage -------------------------------------------------------------------------

EFM_EXPORT void ed_fm_set_immortal(bool value) { aircraft::set_immortal(value); }
EFM_EXPORT void ed_fm_unlimited_fuel(bool value) { aircraft::set_unlimited_fuel(value); }
EFM_EXPORT void ed_fm_set_easy_flight(bool value) { aircraft::set_easy_flight(value); }
EFM_EXPORT void ed_fm_on_planned_failure(const char* failure) { aircraft::planned_failure(failure); }
EFM_EXPORT void ed_fm_on_damage(int element, double integrity) { aircraft::damage(element, integrity); }
EFM_EXPORT void ed_fm_repair() { aircraft::repair(); }

// Not observed: no call after explosion damage (ed_fm_on_damage is called) or during a ground-crew
// repair (ed_fm_repair and the cockpit "repair" event are called).
EFM_EXPORT bool ed_fm_need_to_be_repaired()
{
    FIRST_CALL("need_to_be_repaired", "(returns false)");
    return false;
}
