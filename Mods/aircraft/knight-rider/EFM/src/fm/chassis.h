/*
 * fm/chassis.h - KITT: the forces of the car that DCS does not make itself.
 *
 * DCS makes gravity, the springs and dampers, the tire friction (side grip, rolling, brakes) and the ground
 * contact from the suspension table in FM/config.lua. The chassis adds:
 *   - drive force of the rear wheels, limited by their grip (traction x their load from the suspension feedback),
 *     applied at the rear axle on the ground, and only while a rear wheel touches the ground
 *   - loose rear: the rear wheels lose side grip (SPIN_GRIP) while they spin with more drive than traction (traction
 *     control off; the engine revs with them), and in the drift window: from the release of the handbrake, fading out
 *     within DRIFT_TIME (while it is held, the locked rear wheels slide by themselves). In the drift window the drive
 *     may push more than the traction (SLIDE_DRIVE), out of the slide. Outside of it gas in a slide does not loosen the
 *     rear.
 *   - brake help: the foot brake adds BRAKE_HELP g against the direction of travel at the CG (the tires lock early in
 *     DCS and brake less than the drive accelerates); not the handbrake
 *   - air drag (forward and sideways) and downforce
 *   - anti-squat: the drive force acts partly above the ground, so the nose lifts less under gas
 *   - stability help against rolling over (DCS is not made for fast cars), each can be tuned or turned off:
 *       anti-roll bars (roll moment from the compression difference of an axle), roll and pitch damping on the ground,
 *       low CG (cancels part of the roll moment of the side forces of the tires), topple guard (a moment
 *       against the roll when the load moves to one side, from the load transfer ratio, LTR)
 *   - the steering angle, smaller with speed (STEER_SPEED) and limited by the grip (STEER_GRIP), with more angle
 *     when steering into a slide
 *   - yaw assist (like ESC): a yaw moment towards the yaw rate the steering asks for, against spins; off while the rear
 *     is loose, fading out between 30 and 60 degrees of slip angle (sideways it would push back and forth)
 *   - air leveling: in the air (wings closed) roll and pitch are damped and the roll levelled, to land on the wheels;
 *     the pitch not while the turbo boost holds it (turbo.h)
 *   - landing cushion: in the air near the ground, an upward force limits the closing speed towards the ground (the
 *     sink rate minus how fast the ground under the car falls away) at touchdown
 *
 * Speed: the longitudinal speed in body axes (state.velocity.x) is the speed of the wheels: it is what a real
 * speedometer shows, also while the car drifts (the side speed does not turn the wheels). Negative when it rolls
 * backwards.
 *
 * Tuning: cockpit parameters KITT_EFM_<NAME>, written with their default at the first frame of each mission;
 * change them live from the Export environment, e.g. get_param_handle("KITT_EFM_ASSIST"):set(0). See chassis.cpp.
 */

#pragma once

#include "aircraft.h"

namespace kitt::chassis
{
using aircraft::Vec3;

// What the log and the events need from the last step
struct Diagnostics
{
    double speed = 0.0;          // m/s, longitudinal (wheels), negative backwards
    double slip_angle = 0.0;     // rad, of the car: atan2(side speed, |forward speed|)
    double steer_angle = 0.0;    // rad of the front wheels, positive = right
    double steer_limit = 0.0;    // rad, the largest angle at this speed
    double drive_request = 0.0;  // N from the drivetrain
    double drive_limit = 0.0;    // N the rear tires can carry
    double drive = 0.0;          // N applied
    double rear_load = 0.0;      // N, vertical force of both rear wheels
    double spin = 0.0;           // wheelspin of the rear wheels, 0..1
    double spin_side = 0.0;      // N along Z at the rear axle: side grip lost to the wheelspin
    double brake_help_x = 0.0, brake_help_z = 0.0; // N at the CG: brake help (foot brake), against the travel
    Vec3 aero;                   // N, drag and downforce
    double ltr = 0.0;            // load transfer ratio: (right - left) / (right + left), -1..1, 0 in the air
    int contacts = 0;            // wheels with load
    double roll_arb = 0.0;       // N*m about X: anti-roll bars
    double roll_damping = 0.0;   // N*m: roll damping
    double pitch_damping = 0.0;  // N*m about Z: pitch damping on the ground
    double roll_low_cg = 0.0;    // N*m: low CG
    double roll_guard = 0.0;     // N*m: topple guard
    double roll_tires = 0.0;     // N*m: roll moment of the side forces of the tires about the CG (measured)
    double yaw_target = 0.0;     // rad/s the steering asks for (+ = left, as the yaw rate)
    double yaw_assist = 0.0;     // N*m about Y: yaw assist
    double air_roll = 0.0, air_pitch = 0.0, air_yaw = 0.0; // N*m: air leveling (no wheel on the ground)
    double cushion = 0.0;        // N, world up: landing cushion
    double wheel_slip[4] = {};   // rad, slip angle of each wheel (front: minus the steering angle)
};

void reset();
// dt: step; drive_request: N along body X from the drivetrain (negative in R); steering: -1..1;
// traction_scale: x KITT_EFM_TRACTION (PURSUIT); pitch_free: no pitch leveling in the air (the turbo boost holds
// the pitch, turbo.h); roll_free: no roll help on the ground (anti-roll bars, roll damping, low CG, topple guard:
// the ski mode holds the roll, ski.h)
// handbrake: held (its release starts the drift window); brake: foot brake 0..1 (brake help)
void simulate(double dt, double drive_request, double steering, double traction_scale, bool pitch_free, bool roll_free,
              bool handbrake, double brake);

Vec3 force();  // N, body axes, at the CG
Vec3 moment(); // N*m, body axes
double steer_angle(); // rad, positive = right
double wheel_spin();  // 0..1: the rear wheels spin (drive above the traction, or gas in the drift window)
double brake_share(unsigned post); // part of the brake pedal for this suspension post, limited by the ABS
const Diagnostics& diagnostics();

// Wheels from ed_fm_suspension_feedback (order of FM/config.lua: FL, FR, RL, RR)
inline constexpr int WHEELS = 4;
bool on_ground(int wheel);
}
