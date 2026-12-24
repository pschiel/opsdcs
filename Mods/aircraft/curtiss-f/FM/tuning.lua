-- Live tuning of the EFM (bin/curtiss_f_efm.dll). The EFM reads this file at every spawn and again whenever it
-- changes (checked once per second), so edits to the installed copy (Saved Games/DCS/Mods/aircraft/curtiss-f/
-- FM/tuning.lua) apply in flight, without a DCS or mission restart. dcs.log shows "tuning: ..." with the values
-- read, or the Lua error. A missing value keeps the EFM's default (EFM/src/aircraft.cpp Tune). Copy values that
-- work back into the repository file.
CURTISS_TUNE = {
    engine = {
        idle_rpm = 300,       -- OX/OXX: ~300-450
        max_rpm = 1400,       -- full throttle (100 hp)
        crank_rpm = 40,       -- propeller speed while cranking (well under one turn per second)
        crank_s = 5,          -- cranking time until the engine catches
        catch_s = 8,          -- run-up time constant after catching (cold engine; ~2.5x this to idle)
        spool_up_s = 4,       -- time constant, running engine speeding up
        spool_down_s = 6,     -- ... slowing down, also after Engine Stop
    },
    prop = {
        -- Real rpm at which DCS's blur disc replaces the model's blades. The EFM scales the engine speed it
        -- reports so that arg 475 reaches DCS's threshold (~67) here; the blur grows with 475 above it
        -- (at max_rpm: 475 = 67 x max_rpm / blur_rpm). Needs curtiss-f.lua Nominal_Fan_RPM = 1400.
        blur_rpm = 500,       -- above idle: idle shows the solid blades turning
    },
    water = {
        -- The EFM alone floats the hull on water: buoyancy, damping, planing lift and drag at points along the hull
        -- bottom (keel and chines, 13 stations) and under both wingtip floats (EFM/src/aircraft.cpp
        -- hull_stations). DCS's own hull contacts are lifted out of the water (EDM arg 1020). dcs.log:
        -- "water: draft ... volume ... buoyancy ..." twice a second while floating.
        enabled = 1,
        types = { 1, 7 },       -- ed_fm_set_surface surface types that count as water (measured: 1 = sea, 7 = lake)
        buoyancy = 1.0,         -- scale of rho g x immersed volume (1 = sea water)
        heave_damping = 1500,   -- N per m/s per m^2 of hull bottom, against vertical motion of each point
        ride_height = -0.15,    -- m: the hull floats this much higher than the plain buoyancy gives
        drag_lin = 150,         -- forward hull drag: N per m/s per m^3 immersed ...
        drag_quad = 11,         -- ... plus N per (m/s)^2 per m^3 immersed (the take-off "hump")
        drag_side = 15,         -- sideways drag = forward drag x this (keel)
        drag_idle = 6,          -- forward drag x this at idle power, x 1 at full power, once the gear lines are up on
                                -- water (brakes the slow run-out; touchdown and take-off at full power unaffected)
        runout_brake = 120,     -- N per m/s of forward speed at idle while the run-out is on the gear lines (at the CG; also
                                -- while planing high)
        drag_arm = 0.3,         -- water drag acts this fraction of the way from the CG height down to the hull (pitch)
        planing = 8,            -- N per (m/s)^2 per m^2 of immersed bottom: hydrodynamic lift at speed (lifts the hull
                                -- onto the step: less immersed volume, less drag)
        planing_max = 0.8,      -- the planing lift of the whole hull is capped at this x the weight (more: bouncy,
                                -- soft landings that skim on)
        afterbody = 0.25,       -- planing lift and forward drag of the hull behind the step x this (the water breaks away
                                -- at the step; 1 = like the forebody: the tail slams the nose down when it touches)
        rudder_water = 400,     -- N m of yaw per m/s of forward speed at full pedal, while floating
        -- Wobble: at low speed, small wave-like roll and pitch moments and a heave force (two sines per axis,
        -- uneven periods), full at a standstill, getting weaker linearly up to wobble_speed (half at half of it).
        wobble_speed = 8.3,     -- m/s (30 km/h)
        wobble_roll = 1800,     -- N m
        wobble_pitch = 1400,    -- N m
        wobble_heave = 2400,    -- N
        wobble_period = 2.2,    -- s: base period; the axes use 0.8 to 1.9 x this
    },
    collision = {
        -- DCS's collision helpers in three groups: 1 = in place, 0 = raised 20 m out of reach (EDM args
        -- 1020/1022/1023).
        gear = 1,               -- gear lines WHEEL_F/L/R (front under the forebody, two behind the CG)
        body = 1,               -- body lines: hull box corners, wingtip float lines
        shells = 0,             -- shells: hull box, wing box
        -- On water body lines and shells are always off (they anchor the boat and sink it). The gear lines are
        -- in place while airborne, so a touchdown runs on them (DCS splashes and brakes); raised once on the
        -- water and slower than gear_up_speed (the water drag brakes the rest; no splashes on the take-off run)
        -- and right after a spawn; lowered again after gear_down_after_s airborne. Never lowered on the water.
        gear_up_speed = 13.9,   -- m/s (50 km/h)
        gear_down_after_s = 1.0,-- s airborne ...
        gear_down_height = 1.0, -- m: ... and the lowest hull point this high above the water (lines reach below the keel)
    },
    sound = {
        -- ED_FM_ENGINE_1_GAIN (piston engine sound and exhaust stack fire): from gain_idle at idle power to
        -- gain_full at full power.
        gain_idle = 0.4,
        gain_full = 1.0,
        gain_crank = 0.2,     -- while cranking (Engines Start works only once the propeller has stopped)
    },
}
