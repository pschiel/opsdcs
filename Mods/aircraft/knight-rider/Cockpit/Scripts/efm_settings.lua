-- Tuning values of the EFM (EFM/src/fm/chassis.cpp, flight.cpp, jet.cpp, turbo.cpp, ski.cpp): Systems/EFM_Settings.lua
-- writes each as the cockpit parameter KITT_EFM_<NAME> while the mission loads; the EFM only reads them, every step.
-- Change a value here and restart the mission; change it live from the Export environment, e.g.
-- get_param_handle("KITT_EFM_ASSIST"):set(0), until the next mission restart. No EFM rebuild, no DCS restart.
--   dofile(LockOn_Options.script_path .. "efm_settings.lua")
efm_settings = {
    -- Drivetrain (aircraft.cpp) ----------------------------------------------------------------------------------------
    -- Torque converter: at full gas with the wheels held the engine revs to this; the RPM then blends smoothly into
    -- the wheel RPM as sqrt(stall^2 + wheels^2), so it has no point where it suddenly climbs faster
    STALL_RPM = 4000.0,

    -- Chassis (chassis.cpp) --------------------------------------------------------------------------------------------
    ASSIST = 1.0,             -- 0: no stability help at all (ARB, damping, low CG, guard)
    TRACTION = 1.8,           -- drive force / load of the rear wheels
    -- Loose rear: spinning rear wheels (more gas than traction, traction control off) and the drift window lose this
    -- part of their side grip: the tail comes around (drifts, donuts)
    SPIN_GRIP = 0.35,
    -- Traction control: 1 = the drive stays at what the rear tires carry, no wheelspin from too much gas; 0 = more gas
    -- than grip spins the wheels
    TRACTION_CONTROL = 1.0,
    -- Drift window: when the handbrake is released the rear is loose, and it fades back within DRIFT_TIME; in it the
    -- drive may push SLIDE_DRIVE more than the traction (gas pushes out of the slide).
    DRIFT_TIME = 0.8,         -- s
    SLIDE_DRIVE = 0.5,
    DRAG_AREA = 0.40,         -- m^2, Cd x front area
    SIDE_AREA = 3.0,          -- m^2, Cd x side area (sideways and vertical)
    DOWNFORCE = 0.3,          -- m^2, Cl x area: pushes down with the square of the speed
    ARB_FRONT = 30000.0,      -- N/m: anti-roll bar, per metre of compression difference
    ARB_REAR = 15000.0,
    ROLL_DAMPING = 6000.0,    -- N*m*s/rad, while a wheel touches the ground
    PITCH_DAMPING = 10000.0,  -- N*m*s/rad, while a wheel touches the ground
    -- Anti-squat: 0 = the drive force acts on the ground at the rear axle (the nose lifts under gas), 1 = at the height
    -- of the CG (no pitch from the drive)
    ANTI_SQUAT = 0.7,
    LOW_CG = 0.3,             -- 0..1: part of the roll moment of the tire side forces removed
    TOPPLE_GUARD = 0.5,       -- moment at LTR 1, as part of mass x g x track / 2
    TOPPLE_START = 0.7,       -- LTR where the topple guard starts
    STEER_SPEED = 25.0,       -- m/s: half the steering angle at this speed, 0 = off
    -- Grip limit of the steering: at most this x the angle that turns with 1 g (g x wheelbase / speed^2), 0 = off.
    -- Steering into a slide (countersteer) gets the slip angle of the front axle on top.
    STEER_GRIP = 4.5,
    -- Yaw assist (like ESC): N*m*s/rad against the difference between the yaw rate and the one the steering asks for
    -- (limited to YAW_MAX_G), on the ground. 0 = free (drifting and spins as DCS gives them).
    YAW_ASSIST = 20000.0,
    YAW_MAX_G = 1.3,          -- g: the hardest turn the yaw assist aims for
    BRAKE_REAR = 0.7,         -- brake of the rear wheels, relative to the front
    -- Brake help: g of extra braking at full foot brake, against the direction of travel (the tires stay as they are)
    BRAKE_HELP = 0.4,
    -- ABS: each wheel brakes with at most this part of what its tire carries. 0 = off: the wheels lock and screech.
    -- DCS wheels lock earlier than this limit: at 0.9 they still locked.
    ABS = 0.0,
    -- Air leveling: without ground contact (and with the wings closed), roll and pitch are damped and the roll is
    -- levelled, so the car lands on its wheels after a jump. 1 = normal, 0 = off, 2 = twice as strong.
    AIR_LEVEL = 1.0,
    -- Landing cushion: in the air near the ground, an upward force brakes the fall so the wheels touch at no more than
    -- this sink rate (m/s). 0 = off. A 13 m jump landed at 15 m/s and destroyed the body.
    LAND_CUSHION = 5.0,

    -- Flying mode (flight.cpp) -----------------------------------------------------------------------------------------
    -- Lift = wing area x CL x dynamic pressure
    WING_AREA = 6.0,          -- m^2
    -- Pitch on the ground (take-off): angle of attack at full pull = PITCH_CONTROL / 16 rad
    PITCH_CONTROL = 4.0,
    -- Fly-by-wire in the air: load factor at full pull and (negative) at full push; roll rate at full steering, and
    -- the most roll moment for it, m^3 x dynamic pressure
    G_MAX = 6.0,
    G_MIN = 2.0,
    ROLL_RATE = 120.0,        -- deg/s
    ROLL_CONTROL = 1.3,
    AIRBRAKE_AREA = 1.0,      -- m^2 of drag area at full brake pedal, in the air ...
    AIRBRAKE_G = 0.8,         -- ... braking at most this many g
    WAVE_DRAG = 0.6,          -- drag rise at Mach 1, x DRAG_AREA on top of it

    -- Jet (jet.cpp) ----------------------------------------------------------------------------------------------------
    AIR_THRUST = 13000.0,     -- N at full gas and sea level, without rear wheels on the ground
    PURSUIT_THRUST = 50000.0, -- N with the afterburner (PURSUIT)
    JET_GROUND = 0.17,        -- on the ground the gas spools the jet up this part of the way (sound only, no thrust)
    JET_START_DELAY = 1.0,    -- s: ignition on, then the jet waits this long ...
    JET_START_TIME = 3.0,     -- s: ... and rises evenly to idle in this time (the roar fades in)
    JET_STOP_TIME = 2.0,      -- s: ignition off: evenly down to silent

    -- Turbo boost (turbo.cpp) ------------------------------------------------------------------------------------------
    TURBO_DELAY = 0.5,        -- s from the press to the start of the boost (and its sound): the button tone plays first
    -- m: jump height at 45 degrees; other angles x sin(angle) / sin(45)
    TURBO_HEIGHT = 15.0,
    TURBO_ACCEL = 4.0,        -- g: the strongest push of a jump
    TURBO_SPEED = 12.0,       -- m/s: every jump adds at least this much forward speed to the speed at the press
    TURBO_ROAD_ACCEL = 2.0,   -- g along the car at 0 degrees ...
    TURBO_ROAD_TIME = 2.0,    -- ... for this many seconds: + accel x 9.81 x time m/s
    TURBO_LIFT = 15.0,        -- m/s^2 upward beyond gravity while the nose comes up, x sin(angle): lifts the tail clear
    TURBO_PITCH = 7.0,        -- rad/s: how fast the nose turns up to the angle (natural frequency of the pitch hold)
    -- Nose-down pitch the spin aims for at the touchdown, as part of the jump angle (at most 20 degrees): small jumps land
    -- almost flat, big ones clearly nose-down
    TURBO_LAND = 2,
    -- degrees: the guard corrects the free rotation only if it would land further than this from the landing pitch
    TURBO_GUARD = 30.0,

    -- Ski mode (ski.cpp) -----------------------------------------------------------------------------------------------
    SKI_DELAY = 1.0,          -- s from the press to the lift (and its sound): the button tone plays first
    SKI_ANGLE = 55.0,         -- degrees of roll on the two right wheels
    SKI_TIME = 5.5,           -- s on two wheels
    SKI_ROLL = 6.0,           -- rad/s: how firmly the roll goes to the angle and holds it (natural frequency)
    SKI_PUSH = 30.0,          -- deg/s: the push back at the end; then gravity brings KITT down
}
