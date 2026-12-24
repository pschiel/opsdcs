# Curtiss Model F

Aircraft skeleton: the Curtiss Model F flying boat (1914-1918 US Navy trainer, 100 hp Curtiss OXX-3 pusher) that
spawns, sits on its hull and can be flown. It is not a finished module. The flight model is a placeholder EFM:
one lifting surface with a soft stall, a drag polar, stability and damping derivatives, control moments and a
pusher propeller (thrust = power / speed, limited to the static thrust) above the centre of mass, with guessed
numbers. On water the EFM floats the hull (buoyancy, planing, drag, a wobble at low speed); on land it stands on
three contacts that act like a beaching cradle. The AI flies a placeholder `SFM_Data`.

## What it covers

| Feature | Where |
| --- | --- |
| Exterior and cockpit EDM rebuilt from the downloaded model by one script | `Shapes/Sources/build_curtiss_f.py` |
| Propeller (407), ailerons (11/12), elevator (15), rudder (17), written by the EFM | `build_curtiss_f.py` `rig`, `EFM/src/aircraft.cpp` `draw_args` |
| Collision helpers in three switchable groups: gear lines WHEEL_F/L/R (beaching cradle), body lines at the hull box corners and floats, two shells (args 1020/1022/1023) | `build_curtiss_f.py` `build_helpers`, `FM/config.lua`, `curtiss-f.lua` `Damage` |
| Water: buoyancy, planing, hull drag, water rudder, run-out brake and wobble at the hull and float points; sea and lake surfaces | `EFM/src/aircraft.cpp` `water_forces` |
| DCS splashes from the gear lines at touchdown down to 50 km/h; lifted for slow taxiing and the take-off run; body lines and shells off on water | `EFM/src/aircraft.cpp` `update_gear`, `draw_args` |
| DCS's water splash cooldown is reset at each start (otherwise no splashes after a mission restart until the old splash time passes). Experimental: finds the value by a code pattern in `DCS.exe` that can change with any DCS update; without a match it logs `splash cooldown: code not found` and does nothing | `EFM/src/aircraft.cpp` `reset_splash_cooldown` |
| Live tuning without a restart | `FM/tuning.lua` (installed copy, re-read on change) |
| Placeholder EFM: aerodynamics, engine on/off, throttle, cradle steering and brakes | `EFM/src/aircraft.cpp` (`bin/curtiss_f_efm.dll`) |
| Open cockpit: separate cockpit EDM, exterior parts hidden on arg 114 | `Cockpit/Scripts/mainpanel_init.lua`, `build_curtiss_f.py` `split_cockpit` |
| Control wheels turn with the roll, columns with the pitch (cockpit args 200/201; exterior on 11 and 15) | `mainpanel_init.lua`, `build_curtiss_f.py` `rig` |
| Control cables stay on their horns: turned and stretched on the surface's argument | `build_curtiss_f.py` `rig_cables` |
| Rev counter, altimeter, speed, vertical speed, compass card, ball (cockpit args 210-215) | `Cockpit/Scripts/Systems/Instruments.lua`, `cockpit_gauges.lua` (generated) |
| Radio menu (UHF set and intercom; the real boat had no radio) | `comm.lua`, `Cockpit/Scripts/Radio/` |

## How the real boat was flown

- One control wheel per seat on columns that rock together on a torque shaft across the cockpit floor (the
  rod with a horn at each end; the horns carry the elevator cables). Push/pull = elevator; turning the wheel
  = rudder, like a car. There were no rudder pedals.
- Ailerons: interplane, hinged at their leading-edge rod behind the rear struts (the model's horn stands at
  mid-chord; Flight 1914 describes the boat's ailerons as pivoted near their centre of pressure), worked by the Curtiss shoulder yoke (the pilot leans toward the
  high wing) and interconnected, one up and one down. The yoke is not in the model. Late (1917-18) boats changed
  to the Deperdussin system: wheel = ailerons, rudder bar = rudder.
- Engine: throttle (a foot throttle on the Curtiss system), ignition switch; started with a hand crank at the
  rear of the crankshaft or by swinging the propeller. No mixture or propeller control (fixed pitch).

## Use

Copy the folder to `Saved Games/DCS/Mods/aircraft/` and restart DCS. Missions: Instant Action -> Curtiss Model F
(`Missions/QuickStart/`: Cold Start on the water, Landing). `Scripts/set_ground_start.py` sets a cold ground start
(also on water) for a group in a `.miz` after the Mission Editor reset it.

Input profile (`Input/Curtiss-F/`): the shared DCS commands only (no FC3 modes or weapons) plus the Curtiss
commands in `commands.lua`: pitch, roll and rudder axes and arrow keys / Z / X, throttle axis, Num+/Num- (hold)
and PageUp/PageDown (steps), engine start/stop RShift+Home / RShift+End, cradle brakes W.

## Notes

- Models, textures and `Cockpit/Scripts/cockpit_gauges.lua` are build output of `Shapes/Sources/build_curtiss_f.py`,
  which reads the downloaded original model (path in the script header). EFM build: `EFM/CMakeLists.txt`
  (`bin/curtiss_f_efm.dll`).
- Not done yet: FM tuning, the rudder sign (arg 17 = 1 is trailing edge right) and the compass and ball
  directions to check in DCS, the speed dial's scale, cockpit lighting file and ILV, pilot figure, sounds.
- Credits: `ATTRIBUTION.md`.
