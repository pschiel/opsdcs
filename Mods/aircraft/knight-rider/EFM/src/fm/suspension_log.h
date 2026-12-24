/*
 * fm/suspension_log.h - KITT: CSV log of the car and its four wheels, and driving events in dcs.log.
 *
 * File: Saved Games/DCS/Logs/kitt-suspension.csv. Every start overwrites it, so it only has the last run.
 * 20 rows per second of model time; the user environment variable KITT_LOG_INTERVAL (seconds, 0 = every step)
 * changes it, read at each start from the environment DCS got at launch.
 * Body axes (+X forward, +Y up, +Z right), positions from the model origin, angles in degrees, forces in N,
 * moments in N*m (+X = roll to the right). Columns:
 *   time, start                   model time (s), start mode
 *   steering, gas, brake, gear, auto_gear, rpm, hold      driver input and drivetrain (gear: -1 R, 0 N, 1 D, 2, 3 = 1)
 *   mass, cg_x/y/z                mass state
 *   speed, slip                   longitudinal speed (m/s, wheels), slip angle of the car
 *   v_x/y/z, a_x/y/z              velocity (m/s), acceleration (m/s^2)
 *   roll, pitch, yaw              attitude; roll_rate, yaw_rate, pitch_rate (deg/s)
 *   agl, normal_y, surface        height of the model origin above the ground, surface normal Y, surface type
 *   steer, steer_limit            front wheel angle and its limit at this speed
 *   drive_request, drive_limit, drive, rear_load     drive force: asked, possible (traction x rear_load), applied
 *   aero_x/y/z                    air drag and downforce
 *   contacts, ltr                 wheels with load; load transfer ratio (right - left) / total, +-1 = one side lifts
 *   roll_tires                    roll moment of the tire side forces about the CG (measured)
 *   roll_arb, roll_damping, roll_low_cg, roll_guard   stability help (chassis.h)
 *   yaw_target, yaw_assist        yaw rate the steering asks for (deg/s, + left), yaw assist
 *   spin, spin_side               wheelspin 0..1, side grip it takes from the rear wheels
 *   air_roll, air_pitch           air leveling; cushion (N, landing cushion), vertical_speed (m/s, world),
 *                                 pitch_damping (N*m)
 *   then for each wheel (fl, fr, rl, rr): force_x/y/z, point_x/y/z, compression (0..1), wheel_speed, slip (deg),
 *   integrity
 *
 * dcs.log, category KITT.EFM, once when it starts and when it ends: "wheel lift" (a wheel loses its load while
 * the others drive), "airborne" (no wheel touches), "bump stop" (compression above 0.98); both for 0.1 s or longer, "topple guard",
 * "roll over" (roll beyond 60 deg); each line has the time, speed, roll and LTR.
 */

#pragma once

namespace kitt::suspension_log
{
struct Inputs
{
    double steering, gas, brake;
    int gear, auto_gear;
    double rpm;
    bool hold;
};

void open(const char* start_mode);
void close();
void update(double dt, const Inputs& inputs); // once per simulation step, after the chassis
}
