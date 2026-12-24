/*
 * fm/ski.h - KITT: SKI MODE. A gimmick for a straight road: KITT rolls onto its two right wheels, drives on them for a
 * while, and drops back. A roll moment at the CG:
 *   - LIFT: rolls the left side up to KITT_EFM_SKI_ANGLE (pivoting on the right wheels).
 *   - HOLD: holds that angle for KITT_EFM_SKI_TIME s: a spring and damper towards the angle, plus the moment that
 *     cancels gravity about the right wheels' contacts.
 *   - DROP: a short push back (KITT_EFM_SKI_PUSH deg/s roll rate), then free: gravity and the chassis bring it down.
 *     Ends when all four wheels touch again (or after DROP_MAX_TIME).
 * It starts only with power (KITT_POWER), the engine running, at least three wheels on the ground, nearly level and no
 * turbo boost; it ends early when KITT leaves the ground, rolls too far, or a turbo boost starts.
 * While LIFT and HOLD run (holding()), the chassis leaves the roll to it (no anti-roll bars, roll damping, low CG,
 * topple guard).
 *
 * Start: Systems/Wheel.lua counts the presses of SKI MODE in KITT_SKI_MODE_REQUEST; a new count arms it (ARMED, if it
 * can start), and it lifts KITT_EFM_SKI_DELAY s later (after the button tone), if it still can.
 * Out: KITT_SKI_MODE_STATE 0 = idle, 1 = lift, 2 = hold, 3 = drop, 4 = armed (Wheel.lua: the yellow and green lamps).
 * Tuning: KITT_EFM_SKI_* (tunable.h), see ski.cpp.
 */

#pragma once

#include "aircraft.h"

namespace kitt::ski
{
using aircraft::Vec3;

void reset();
// contacts: wheels on the ground (chassis); engine_running and turbo_busy: a start needs the first and not the second
void simulate(double dt, int contacts, bool engine_running, bool turbo_busy);

Vec3 moment();  // N*m, body axes (+X roll right side down)
bool holding(); // LIFT and HOLD: the chassis leaves the roll to it
int phase();    // KITT_SKI_MODE_STATE
bool running(); // lift, hold or drop (not idle, not armed): the sounder plays ski-mode at its start
}
