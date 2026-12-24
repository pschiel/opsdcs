/*
 * fm/suspension_log.cpp - CSV log of the car and its wheels, driving events, see suspension_log.h.
 */

#include "fm/suspension_log.h"

#include "aircraft.h"
#include "fm/chassis.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>

namespace kitt::suspension_log
{
namespace
{
using aircraft::state;

constexpr double DEFAULT_INTERVAL = 0.05; // s of model time
constexpr const char* wheel_names[chassis::WHEELS] = {"fl", "fr", "rl", "rr"};
constexpr double DEG = 180.0 / 3.14159265358979323846;
constexpr double BUMP_STOP = 0.98;   // compression
constexpr double ROLL_OVER = 60.0;   // deg
constexpr double MOVING = 1.0;       // m/s: wheel lifts only count while moving
constexpr unsigned MAX_EVENTS = 300; // lines per start

const char* mode = "";
double interval = DEFAULT_INTERVAL;
double time = 0.0, next_row = 0.0;
std::FILE* file = nullptr;

// Event state
constexpr double LIFT_TIME = 0.1; // s before a wheel lift or a bump stop counts
bool lifted[chassis::WHEELS] = {}, bumped[chassis::WHEELS] = {};
double lift_time[chassis::WHEELS] = {}, bump_time[chassis::WHEELS] = {};
bool airborne = false, guarding = false, rolled = false;
unsigned events = 0;

void event(const char* what, bool on, int wheel = -1)
{
    if (events > MAX_EVENTS) return;
    if (events++ == MAX_EVENTS) {
        dcs::log(aircraft::LOG_CATEGORY, "events: further events suppressed until the next start");
        return;
    }
    const chassis::Diagnostics& d = chassis::diagnostics();
    dcs::log(aircraft::LOG_CATEGORY, "event %s %s%s%s: t=%.2f speed=%.1f m/s roll=%.1f ltr=%.2f contacts=%d", what,
             on ? "start" : "end", wheel >= 0 ? " " : "", wheel >= 0 ? wheel_names[wheel] : "", time, d.speed,
             state.roll * DEG, d.ltr, d.contacts);
}

void check_events(double dt)
{
    const chassis::Diagnostics& d = chassis::diagnostics();
    const bool moving = std::abs(d.speed) > MOVING;
    for (int i = 0; i < chassis::WHEELS; ++i) {
        // Short hops on bumps (below LIFT_TIME) are not events; the CSV has them
        const bool off = moving && d.contacts >= 2 && !chassis::on_ground(i);
        lift_time[i] = off ? lift_time[i] + dt : 0.0;
        const bool lift = lift_time[i] >= LIFT_TIME;
        if (lift != lifted[i] && (lift || !off)) event("wheel lift", lifted[i] = lift, i);
        const bool hit = state.wheels[i].compression > BUMP_STOP;
        bump_time[i] = hit ? bump_time[i] + dt : 0.0;
        const bool bump = bump_time[i] >= LIFT_TIME;
        if (bump != bumped[i] && (bump || !hit)) event("bump stop", bumped[i] = bump, i);
    }
    const bool air = d.contacts == 0 && state.wheels[0].received;
    if (air != airborne) event("airborne", airborne = air);
    const bool guard = d.roll_guard != 0.0;
    if (guard != guarding) event("topple guard", guarding = guard);
    const bool over = std::abs(state.roll * DEG) > ROLL_OVER;
    if (over != rolled) event("roll over", rolled = over);
}

void write_row(const Inputs& in)
{
    const aircraft::State& s = state;
    const chassis::Diagnostics& d = chassis::diagnostics();
    std::fprintf(file, "%.3f,%s,%.3f,%.3f,%.3f,%d,%d,%.0f,%d,%.2f,%.4f,%.4f,%.4f,%.3f,%.2f,",
                 time, mode, in.steering, in.gas, in.brake, in.gear, in.auto_gear, in.rpm, in.hold ? 1 : 0,
                 s.mass, s.cg.x, s.cg.y, s.cg.z, d.speed, d.slip_angle * DEG);
    std::fprintf(file, "%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.4f,%.4f,%u,",
                 s.velocity.x, s.velocity.y, s.velocity.z, s.acceleration.x, s.acceleration.y, s.acceleration.z,
                 s.roll * DEG, s.pitch * DEG, s.yaw * DEG, s.rates.x * DEG, s.rates.y * DEG, s.rates.z * DEG,
                 s.position_y - s.surface_height, s.surface_normal.y, s.surface_type);
    std::fprintf(file, "%.2f,%.2f,%.0f,%.0f,%.0f,%.0f,%.0f,%.0f,%.0f,%d,%.3f,%.0f,%.0f,%.0f,%.0f,%.0f,%.2f,%.0f,%.2f,%.0f,%.0f,%.0f,%.0f,%.2f,%.0f",
                 d.steer_angle * DEG, d.steer_limit * DEG, d.drive_request, d.drive_limit, d.drive, d.rear_load,
                 d.aero.x, d.aero.y, d.aero.z, d.contacts, d.ltr, d.roll_tires, d.roll_arb, d.roll_damping,
                 d.roll_low_cg, d.roll_guard, d.yaw_target * DEG, d.yaw_assist, d.spin, d.spin_side, d.air_roll, d.air_pitch, d.cushion, s.vertical_speed, d.pitch_damping);
    for (int i = 0; i < chassis::WHEELS; ++i) {
        const aircraft::Wheel& w = s.wheels[i];
        std::fprintf(file, ",%.1f,%.1f,%.1f,%.4f,%.4f,%.4f,%.5f,%.3f,%.2f,%.3f", w.force.x, w.force.y, w.force.z,
                     w.point.x, w.point.y, w.point.z, w.compression, w.wheel_speed, d.wheel_slip[i] * DEG,
                     w.integrity);
    }
    std::fputc('\n', file);
    std::fflush(file); // readable while DCS is running, and complete if DCS crashes
}
}

void open(const char* start_mode)
{
    close();
    mode = start_mode;
    time = next_row = 0.0;
    for (int i = 0; i < chassis::WHEELS; ++i) {
        lifted[i] = bumped[i] = false;
        lift_time[i] = bump_time[i] = 0.0;
    }
    airborne = guarding = rolled = false;
    events = 0;
    interval = DEFAULT_INTERVAL;
    if (const char* value = std::getenv("KITT_LOG_INTERVAL")) interval = std::max(0.0, std::atof(value));

    char profile[MAX_PATH];
    const DWORD length = GetEnvironmentVariableA("USERPROFILE", profile, MAX_PATH);
    if (length == 0 || length >= MAX_PATH) return;
    char path[MAX_PATH + 64];
    std::snprintf(path, sizeof(path), "%s\\Saved Games\\DCS\\Logs\\kitt-suspension.csv", profile);
    file = std::fopen(path, "w");
    dcs::log(aircraft::LOG_CATEGORY, "suspension log: %s%s (every %.3f s)", file ? "" : "cannot open ", path,
             interval);
    if (!file) return;

    std::fputs("time,start,steering,gas,brake,gear,auto_gear,rpm,hold,mass,cg_x,cg_y,cg_z,speed,slip,"
               "v_x,v_y,v_z,a_x,a_y,a_z,roll,pitch,yaw,roll_rate,yaw_rate,pitch_rate,agl,normal_y,surface,"
               "steer,steer_limit,drive_request,drive_limit,drive,rear_load,aero_x,aero_y,aero_z,contacts,ltr,"
               "roll_tires,roll_arb,roll_damping,roll_low_cg,roll_guard,yaw_target,yaw_assist,spin,spin_side,air_roll,air_pitch,cushion,vertical_speed,pitch_damping", file);
    for (const char* name : wheel_names)
        std::fprintf(file, ",%s_force_x,%s_force_y,%s_force_z,%s_point_x,%s_point_y,%s_point_z,"
                           "%s_compression,%s_wheel_speed,%s_slip,%s_integrity",
                     name, name, name, name, name, name, name, name, name, name);
    std::fputc('\n', file);
}

void close()
{
    if (file) std::fclose(file);
    file = nullptr;
}

void update(double dt, const Inputs& inputs)
{
    time += dt;
    check_events(dt);
    if (!file || time < next_row) return;
    next_row = time + interval;
    write_row(inputs);
}
}
