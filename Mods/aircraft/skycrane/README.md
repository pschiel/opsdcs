# S-64 Skycrane

Helicopter skeleton and test bed: a Sikorsky S-64E Skycrane that spawns, sits on its gear and can be flown,
built to try out helicopter features in DCS. It is not a finished module. The flight model in particular is a
placeholder: a simple force model (rotor thrust along a disc tilted by the cyclic, applied at the hub; rotor
torque and tail-rotor thrust; fuselage drag) with guessed numbers, no blade-element rotor aerodynamics,
engines or systems. The AI values are scaled from the Mi-24P and not tuned. The cockpit
is a static model without working instruments or clickable controls.

## What it covers

| Feature | Where |
| --- | --- |
| Main and tail rotor descriptor (`scheme = 0`), AI helicopter values from a donor | `skycrane.lua` |
| Procedural main and tail rotor: blade FBX on a hub EDM, tail blades on a location; model blades hidden on arg 447 | `skycrane.lua` `rotor_animation`, `build_rotor_assets()` in `Shapes/Sources/build_s64.py` |
| Player engines and rotor run-up: cold/hot start, Auto Start/Stop (LWin+Home/End), rotor speeds to DCS | `EFM/src/aircraft.cpp`, `Cockpit/Scripts/Macro_sequencies.lua` |
| Sling load: rope from the hoist outlet under the winch, cargo menu and keys | `skycrane.lua` `helicopter_hook_pos`, `comm.lua`, `Input/` |
| Optional anti-rotation frame (Mission Editor checkbox, arg 1000, player aircraft) | `skycrane.lua` `AddPropAircraft`, `Cockpit/Scripts/Systems/Mission_Options.lua` |
| Exterior lights: position, red beacons, white strobe, steerable landing light and searchlight (keys as the UH-1H); AI via `lights_data` | `Cockpit/Scripts/Systems/Lights.lua`, `skycrane.lua`, `build_s64.py` `rig_lights` |
| Nose wheel steering (arg 2) | `build_s64.py` `rig_gear`, `skycrane.lua` `wheel_steering_angle_max` |
| Cab doors: left/right open and close (LCtrl+C / RCtrl+C), exterior and cockpit | `Cockpit/Scripts/Systems/Doors.lua`, `Input/` |
| Three seats: pilot, copilot, aft-facing crane operator; keys 1-3 | `skycrane.lua` `crew_members`, `Views.lua`, `Input/` |
| Own input profile: only the shared DCS commands plus the S-64 commands and axes | `Input/S-64E/` |
| Fixed gear with strut compression, torque links and wheel spin; three FM wheel contacts | `Shapes/Sources/build_s64.py`, `FM/config.lua` |
| Cockpit animations: sticks, pedals and boots, aft side-stick (args 201-203, every seat); 102 clickable switches, knobs and levers (args 300+, `cockpit_controls.lua`); 62 needles and instrument parts (args 470+, 500+, `cockpit_gauges.lua`), the flight instruments driven from the flight data | `Shapes/Sources/s64_cockpit.py`, `Cockpit/Scripts/clickabledata.lua`, `Systems/Cockpit_Panel.lua`, `Systems/Instruments.lua`, `mainpanel_init.lua` |
| Separate cockpit model, exterior cab hidden in the cockpit view (arg 114) | `Cockpit/Scripts/mainpanel_init.lua`, `build_s64.py` |
| Lighter exterior: flat cab panels as rendered texture cards, heavy cab parts low poly | `build_s64.py` |
| Suspension telemetry CSV for gear tuning (`Logs/S-64E-suspension-<time>.csv`) | `Cockpit/Scripts/Systems/Suspension_Telemetry.lua` |

## Use

Copy the folder to `Saved Games/DCS/Mods/aircraft/` and restart DCS; Instant Action has a cold start, a hot start and an evening hot start.
Arguments: cab doors 38 (left) and 600 (right), struts 1/4/6, wheel spin 101-103, rotor 37, nose wheel 2, anti-rotation frame 1000, lights 190-192/200/202/83/208/209, lamp steering 1010-1012.

## Notes

- Models and textures are build output of `Shapes/Sources/build_s64.py`, which reads the downloaded original
  model (path in the script header). EFM build: `EFM/CMakeLists.txt` (`bin/skycrane_efm.dll`).
- Not done yet: switch functions (the switches only move), engine and system gauges (animated, not driven), clock digits, collective lever (not in the source model), FM and suspension tuning, cockpit lighting file and ILV, sounds beyond the donor's,
  damage effects.
- Credits: `ATTRIBUTION.md`.
