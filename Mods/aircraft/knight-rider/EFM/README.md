# KITT EFM

Flight model of a car. Gravity, springs, dampers, tire grip, brakes and ground contact come from DCS, with the values in `../FM/config.lua`. The EFM adds:

- the drive force of the rear wheels from the engine, the torque converter and the gear, limited by the grip of the rear tires and only while they touch the ground; in N the engine revs and the car stays put
- traction control (default): the drive stays at what the rear tires carry. Off (`KITT_EFM_TRACTION_CONTROL` 0): more drive than the rear tires carry spins them; they lose side grip and the engine revs up (donuts, power slides), and the yaw assist lets go
- PURSUIT (`KITT_DRIVE_MODE` 3): twice the torque and 2 x the traction (`PURSUIT_*` in `src/aircraft.cpp`)
- air drag and downforce
- air leveling: without ground contact (wings closed), roll and pitch are damped and the roll is levelled
- landing cushion: in the air near the ground, an upward force limits the touchdown sink rate (5 m/s)
- the brakes, front more than rear: the wheels lock and screech (ABS optional with `KITT_EFM_ABS`), a hold at standstill without drive, and the handbrake (rear wheels)
- a steering angle that gets smaller with speed
- stability help against rolling over: anti-roll bars, roll damping, low CG, topple guard (`src/fm/chassis.h`)
- the fuel in the mass, at a fixed position above the rear axle (`fuel_tank` in `src/aircraft.cpp`, the same as `fuel_x` in `../FM/config.lua`)
- the suspension and force log
- TURBO BOOST (button on the steering wheel): the nose comes up to the angle of the Trajectory Guide (`KITT_TRAJECTORY_ANGLE`) while the car is lifted, then a short thrust along the car; the air leveling and the landing cushion bring it down on its wheels (`src/fm/turbo.h`)
- flying mode, while the wings are fully open (`KITT_AIR_MODE`, `Systems/Wings.lua`): lift of the wings, pitch on its own axis (also on the ground, for the take-off), roll with the steering in the air, the car turns into the airflow, and jet thrust from the gas pedal while the rear wheels are off the ground. The steering wheel slides out of its column and moves with the pitch axis (`src/fm/flight.h`)

The speed is the longitudinal speed in body axes, the speed of the wheels: the speedometer shows it, also in a drift, and it is negative backwards.

## Tuning

Cockpit parameters `KITT_EFM_*`, with their values and meaning in `../Cockpit/Scripts/efm_settings.lua`. The cockpit device `Systems/EFM_Settings.lua` writes them while the mission loads; the EFM only reads them, every step, and logs `efm settings: loaded before the first step` in `dcs.log`. Change a value in `efm_settings.lua` and restart the mission (no rebuild, no DCS restart), or live in the Export environment, until the next mission restart:

```lua
get_param_handle("KITT_EFM_ASSIST"):set(0)        -- all stability help off, to see what DCS does alone
get_param_handle("KITT_EFM_TOPPLE_GUARD"):set(1)  -- stronger guard
get_param_handle("KITT_EFM_STEER_SPEED"):set(0)   -- full steering angle at any speed
get_param_handle("KITT_EFM_TURBO_ACCEL"):set(2)   -- turbo boost thrust in g (2.5), for KITT_EFM_TURBO_TIME s (0.8)
```

Turbo boost with the defaults, from 16-20 m/s: 45 degrees flies about 20 m high, 80 degrees about 50 m, 0 degrees adds about 19 m/s on the road.

## Build

Needs Visual Studio 2022 with the x64 C++ tools, CMake, and the environment variable `DCS_GAME_ROOT`. In this folder:

```text
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
cmake --install build --config Release --prefix ..
```

The last command copies the DLL to `../bin/`. Then copy `bin/kitt_efm.dll` to the installed mod. Exit DCS first: it locks the DLL.

## Files

| File | Content |
| --- | --- |
| `src/exports.cpp` | all functions that DCS calls; no logic |
| `src/aircraft.h`, `src/aircraft.cpp` | inputs from DCS, starts, engine, drivetrain, fuel, readings, values for DCS |
| `src/fm/chassis.h`, `src/fm/chassis.cpp` | drive force, air, steering angle, stability help, tuning parameters |
| `src/fm/flight.h`, `src/fm/flight.cpp` | flying mode: lift, pitch, roll, yaw stability, jet thrust, the steering wheel sliding out |
| `src/fm/turbo.h`, `src/fm/turbo.cpp` | TURBO BOOST: launch to the angle, thrust, coast |
| `src/fm/tunable.h` | the `KITT_EFM_*` tuning parameters |
| `src/fm/suspension_log.h`, `src/fm/suspension_log.cpp` | log and driving events; the header explains the columns |
| `src/cockpit/bake_indicator.cpp` | `KITT::ccBakeIndicator`: bakes the TV and LCD pages into their render targets; gives the camera pictures on the TV pages color or black and white, brightness and contrast |
| `src/cockpit/camera.cpp` | `KITT::avCamera1/2/3`, `ccCamera1/2/3`: the three TV cameras (mount, chase and world mode, IR) in render targets 5, 6 and 8 |
| `src/dcs/dcs.h` | log and cockpit parameters, the same file in every mod |

## Logs

- `Saved Games/DCS/Logs/kitt-suspension.csv`: 20 rows per second with the input, drivetrain, attitude, height above the ground, every force and moment of the EFM, the load transfer, and for each wheel the force, its position, the compression, the wheel speed and the slip angle. The user environment variable `KITT_LOG_INTERVAL` (seconds, `0` = every step) changes the rate. **Every start overwrites it.**
- `dcs.log`, as `KITT.EFM`: starts, releases, the first suspension feedback of each wheel, and the start and end of `wheel lift`, `airborne`, `bump stop`, `topple guard` and `roll over`, with time, speed, roll and load transfer.
