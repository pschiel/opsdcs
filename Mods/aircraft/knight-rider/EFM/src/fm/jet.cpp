/*
 * fm/jet.cpp - KITT: the jet turbine, see jet.h.
 */

#include "fm/jet.h"

#include "dcs/dcs.h"
#include "fm/tunable.h"

#include <algorithm>
#include <cmath>

namespace kitt::jet
{
namespace
{
using aircraft::state;

Tunable air_thrust{"KITT_EFM_AIR_THRUST"};
Tunable pursuit_thrust{"KITT_EFM_PURSUIT_THRUST"};
Tunable ground_share{"KITT_EFM_JET_GROUND"};
// Ignition on: after JET_START_DELAY it rises evenly to idle in JET_START_TIME; off: evenly down to 0 in JET_STOP_TIME
Tunable start_delay{"KITT_EFM_JET_START_DELAY"};
Tunable start_time{"KITT_EFM_JET_START_TIME"};
Tunable stop_time{"KITT_EFM_JET_STOP_TIME"};

constexpr double IDLE_N1 = 0.3;
constexpr double SPOOL_UP_TIME = 1.2;   // s until 63% of a change, up
constexpr double SPOOL_DOWN_TIME = 0.8; // and down
constexpr double MIN_TIME = 0.05; // s: the shortest start and stop
constexpr double BURNER_TIME = 0.4;     // s until 63% of the afterburner
constexpr double SEA_LEVEL_DENSITY = 1.225;

const dcs::Param n1_param{"KITT_JET_N1"};
const dcs::Param burner_param{"KITT_JET_AFTERBURNER"};
const dcs::Param thrust_param{"KITT_JET_THRUST"};

double spool = 0.0, burner = 0.0, thrust = 0.0;
bool was_on = false;
double on_time = 0.0;     // s since the ignition went on
double stop_from = 0.0;   // N1 when the ignition went off

double approach(double value, double target, double dt, double time)
{
    return value + (target - value) * (1.0 - std::exp(-dt / time));
}
}

void reset()
{
    spool = burner = thrust = 0.0;
    was_on = false;
    on_time = stop_from = 0.0;
}
void hot()
{
    spool = IDLE_N1;
    was_on = true;
    on_time = 1.0e9; // started long ago
}

void simulate(double dt, bool on, bool pushing, double gas, bool pursuit)
{
    gas = std::clamp(gas, 0.0, 1.0);
    // On the ground the gas spools it up a part of the way (sound only: no thrust there)
    const double share = pushing ? 1.0 : std::clamp(ground_share.value(), 0.0, 1.0);
    const double target = on ? IDLE_N1 + gas * share * (1.0 - IDLE_N1) : 0.0;
    if (on && !was_on) on_time = 0.0;
    if (!on && was_on) stop_from = spool;
    was_on = on;
    if (!on) {
        spool = std::max(0.0, spool - std::max(stop_from, IDLE_N1) / std::max(MIN_TIME, stop_time.value()) * dt);
    } else if (spool < IDLE_N1) {
        on_time += dt;
        if (on_time >= start_delay.value())
            spool = std::min(IDLE_N1, spool + IDLE_N1 / std::max(MIN_TIME, start_time.value()) * dt);
    } else {
        spool = approach(spool, target, dt, target > spool ? SPOOL_UP_TIME : SPOOL_DOWN_TIME);
    }
    burner = approach(burner, on && pushing && pursuit ? gas : 0.0, dt, BURNER_TIME);

    const double above_idle = std::clamp((spool - IDLE_N1) / (1.0 - IDLE_N1), 0.0, 1.0);
    const double normal = std::max(0.0, air_thrust.value());
    const double full = normal + burner * std::max(0.0, pursuit_thrust.value() - normal);
    const double air = std::sqrt(std::max(0.0, state.air_density) / SEA_LEVEL_DENSITY);
    thrust = pushing ? above_idle * full * air : 0.0;

    n1_param.set(spool);
    burner_param.set(burner);
    thrust_param.set(thrust);
}

Vec3 force() { return {thrust, 0.0, 0.0}; }
double n1() { return spool; }
double afterburner() { return burner; }
bool running() { return spool > 0.01; }
}
