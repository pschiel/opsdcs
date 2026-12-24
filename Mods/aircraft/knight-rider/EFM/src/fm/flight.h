/*
 * fm/flight.h - KITT: flying mode, while the wings are fully open (KITT_AIR_MODE, Systems/Wings.lua). Simple magic
 * aerodynamics on top of the car (chassis.h), at the CG:
 *   - lift of the wings, perpendicular to the airflow: wing area x CL, CL linear in the angle of attack up to CL_MAX,
 *     fading out above the stall; induced drag with it
 *   - drag rise near Mach 1 (KITT_EFM_WAVE_DRAG x the car's drag area at its peak) on top of the car's drag
 *   - airbrake: the brake pedal adds drag area (KITT_EFM_AIRBRAKE_AREA) while no wheel touches the ground, at most
 *     KITT_EFM_AIRBRAKE_G of braking
 *   - pitch, fly-by-wire in the air: the pitch axis asks for a load factor (pull up to KITT_EFM_G_MAX, push down to
 *     -KITT_EFM_G_MIN); in the middle it holds the flight path (1 g level, a level turn up to 60 degrees of bank, and
 *     level inverted). It sets the angle of attack for it, at most up to the stall. On the ground the axis sets the
 *     angle of attack directly (lifts the nose for the take-off); after the lift-off it blends over to fly-by-wire.
 *   - roll, fly-by-wire in the air: the steering axis asks for a roll rate (KITT_EFM_ROLL_RATE at full); the moment
 *     for it is limited by the dynamic pressure (KITT_EFM_ROLL_CONTROL). On the ground only damping.
 *   - yaw: the car turns into the airflow (weathervane), with damping
 * Pitch and yaw damping work against the difference to the rates of the flight fly-by-wire asks for (a turn, a pull),
 * so they do not brake a turn.
 * Thrust: jet.h.
 * The steering wheel slides out of its column with the flying mode and moves with the pitch axis (wheel_pull()).
 *
 * Tuning: KITT_EFM_WING_AREA, _PITCH_CONTROL, _ROLL_CONTROL, _G_MAX, _G_MIN, _ROLL_RATE, _AIRBRAKE_AREA, _AIRBRAKE_G,
 * _WAVE_DRAG, _DRAG_AREA (chassis) (tunable.h), see flight.cpp.
 */

#pragma once

#include "aircraft.h"

namespace kitt::flight
{
using aircraft::Vec3;

void reset();
// air_mode: wings fully open; steering, pitch: -1..1 (pitch + = pull, nose up); brake 0..1 (the airbrake in the air);
// contacts: wheels on the ground; other_y: N along body Y from the rest of the car (the chassis' downforce and drag),
// which fly-by-wire makes up for
void simulate(double dt, bool air_mode, double steering, double pitch, double brake, int contacts, double other_y);

Vec3 force();  // N, body axes, at the CG
Vec3 moment(); // N*m, body axes
double wheel_pull(); // 0..1: the steering wheel out of its column (argument)
double lift();       // N, last step
double alpha();      // rad, last step
double airbrake();   // 0..1, last step
}
