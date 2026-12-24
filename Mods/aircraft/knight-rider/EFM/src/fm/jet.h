/*
 * fm/jet.h - KITT: the jet turbine. It runs while KITT's ignition is on (the drive engine runs, or jet only in the
 * air, aircraft.cpp) and idles at IDLE_N1. While it pushes (the flying mode, no rear wheel on the ground) the gas
 * pedal spools it up; the thrust grows with N1 above idle, along body X at the CG, less in thin air (x the square root
 * of the density ratio). PURSUIT (KITT_DRIVE_MODE 3) adds the afterburner: more thrust. On the ground the gas spools it
 * up only KITT_EFM_JET_GROUND of the way (it sounds, but gives no thrust).
 *
 * Out: KITT_JET_N1 (0..1), KITT_JET_AFTERBURNER (0..1), KITT_JET_THRUST (N); the sounder gets N1 and the afterburner.
 * Ignition on: after KITT_EFM_JET_START_DELAY it rises evenly to idle in _JET_START_TIME; off: evenly to 0 in
 * _JET_STOP_TIME.
 * Tuning: KITT_EFM_AIR_THRUST (N at full gas), _PURSUIT_THRUST (N at full gas with the afterburner), _JET_GROUND,
 * _JET_START_DELAY, _JET_START_TIME, _JET_STOP_TIME (tunable.h).
 */

#pragma once

#include "aircraft.h"

namespace kitt::jet
{
using aircraft::Vec3;

void reset();
void hot(); // hot and air starts: at idle from the first step
// on: the ignition; pushing: it may give thrust; gas 0..1; pursuit: afterburner
void simulate(double dt, bool on, bool pushing, double gas, bool pursuit);

Vec3 force();       // N, body axes, at the CG
double n1();        // 0..1
double afterburner(); // 0..1
bool running();     // N1 above 0 (it burns fuel)
}
