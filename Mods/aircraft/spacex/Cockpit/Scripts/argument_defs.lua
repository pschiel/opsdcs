-- Exterior arguments that the EFM writes every frame as data for the cockpit scripts (EFM/src/aircraft.cpp, same
-- numbers; not animated in SuperHeavy.edm), grouped by what they carry. Lists start at the first cell.
arguments = {
    EFM = {
        ENGINE_LIT = 660,        -- 660 + n: engine n burning, 0/1 (n = engines_nozzles entry - 1, 33 engines)
        FUEL = 643,              -- booster propellant fraction 0..1
        THROTTLE = 647,          -- throttle of the lit engines, 0 when none burn
        THRUST = 648,            -- total thrust / 80 MN
        GIMBAL = { PITCH = 649, ROLL = 650 }, -- (command + 1) / 2
        RCS = { X = 651, Z = 652 },           -- (torque / rcs_max + 1) / 2
    },
}
