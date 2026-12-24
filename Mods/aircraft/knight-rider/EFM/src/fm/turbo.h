/*
 * fm/turbo.h - KITT: TURBO BOOST. Magic forces at the CG, at the angle of the Trajectory Guide (KITT_TRAJECTORY_ANGLE,
 * Displays/TV/Trajectory/guide.lua):
 *   - 0 degrees, ROAD: hard acceleration along the car on the road (KITT_EFM_TURBO_ROAD_ACCEL for _ROAD_TIME).
 *   - Above 0, a jump:
 *     - LAUNCH: the nose comes up towards the angle above the horizon (pitch hold), and an upward force lifts the
 *       car while it turns, so the tail does not hit the ground. At half the angle (or after LAUNCH_MAX_TIME) ...
 *     - BOOST: a push in the world, up and forward, until KITT climbs just fast enough to top out at the jump height
 *       (KITT_EFM_TURBO_HEIGHT at 45 degrees, x sin(angle) / sin(45), above the start) and flies forward with the
 *       speed of a take-off at the angle, and at least KITT_EFM_TURBO_SPEED faster than at the press. At most
 *       KITT_EFM_TURBO_ACCEL g. Once the nose has the angle, it gets one nose-down spin that reaches the landing
 *       pitch (nose down by KITT_EFM_TURBO_LAND x the angle, at most LAND_MAX) at the predicted touchdown, and then rotates freely, like a car off a ramp.
 *       The upward push stops for good once the climb speed is reached (no hovering); the push ends early when the
 *       forward speed drops by HIT_SPEED_LOSS (it hit something).
 *     - COAST: ends when a wheel touches, after COAST_MAX_TIME, or when KITT stands still without a wheel down
 *       (on its body on something). Free rotation; a guard corrects it only if it would land more than KITT_EFM_TURBO_GUARD degrees from
 *       the landing pitch. Roll and yaw: the air leveling of the chassis; the landing cushion catches the fall.
 *       Ends when a wheel touches the ground.
 * While the boost turns the car (holding()), the chassis leaves the pitch to it (no pitch leveling and damping).
 *
 * Start: Systems/Wheel.lua counts the presses of TURBO BOOST in KITT_TURBO_BOOST_REQUEST; a new count arms a boost
 * while it is idle, KITT has power (KITT_POWER) and the engine runs; it starts KITT_EFM_TURBO_DELAY s later (after the button tone).
 * Out: KITT_TURBO_BOOST_STATE 0 = idle, 1 = launch, 2 = boost, 3 = coast, 4 = road, 5 = armed (Wheel.lua: the red
 * lamp).
 * Tuning: KITT_EFM_TURBO_* (tunable.h), see turbo.cpp.
 */

#pragma once

#include "aircraft.h"

namespace kitt::turbo
{
using aircraft::Vec3;

void reset();
// contacts: wheels on the ground (chassis); engine_running: a boost starts only then
void simulate(double dt, int contacts, bool engine_running);

Vec3 force();   // N, body axes, at the CG
Vec3 moment();  // N*m, body axes (+Z pitch up)
bool holding(); // true while the boost turns the car: the chassis leaves the pitch to it
int phase();    // KITT_TURBO_BOOST_STATE
bool running(); // a boost runs (not idle, not armed): the sounder plays turbo-boost at its start
}
