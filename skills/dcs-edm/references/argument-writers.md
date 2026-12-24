# Who writes an argument in DCS

ModelViewer's `Args` panel sets arguments by hand; in DCS an argument moves only when one of these writers sets it. To find the writer of a live argument, scan with `../../dcs-export/examples/draw-arg-diff.lua`. Arguments DCS writes itself (SFM/AI, view direction, ground handling, propulsion, mission data) have fixed numbers: animate them or keep other Actions off them. Device, EFM and gauge writers use numbers the mod chooses.

| Model | Writer | Owner |
| --- | --- | --- |
| Exterior | Cockpit device `set_aircraft_draw_argument_value(arg, v)`; runs only in the local player's cockpit, not for AI or other players' aircraft | `dcs-device` |
| Exterior | Object API of a plugin DLL (`ed_set_single_arg`): AI and player aircraft whose type the plugin declares | `dcs-cpp` |
| Exterior | EFM `ed_fm_set_draw_args_v2` (afterburner 28/29 included) | `dcs-fm`; afterburner: `../../dcs-aircraft/references/effects.md` |
| Exterior | Gun mount `effects` `FireEffect` `arg` (`fire_effect(arg)`): muzzle-flash geometry in the model, animated while the gun fires; no geometry on that arg = no flash mesh. Stock: `CoreMods/WWII Units/P-47D-30/Shapes/P-47D_LOD0.edm` (flash meshes on 432–436); `P-51D/Shapes/P-51D-25-NA.edm` has none | `dcs-aircraft` |
| Exterior | Afterburner geometry in the model on 29 (engine 1, left or single engine) and 28 (engine 2, right), the same args as the `engines_nozzles` particle flame. Stock: `CoreMods/aircraft/F-16C/Shapes/f-16c_bl50.edm` (29 only), `CoreMods/aircraft/FA-18C/Shapes/fa-18c.edm`, `Bazar/World/Shapes/F-15E.EDM`: glowing flame holder and liner inside the nozzle, in stages over 0..1 | `../../dcs-aircraft/references/effects.md` |
| Exterior | SFM/AI flight control, every frame: gear 0–6, control surfaces 9–20, AI spoilers 120–125, speed brake 21/182, AI gear doors 115–117, AI radar 41, AI wing flex/torsion 338–341 and 280 from load factor | `dcs-aircraft` "AI limits and AI flight" |
| Exterior | DCS ground handling: nose-wheel steering 2 (EFM: from the nose post's wheel yaw) | `dcs-aircraft` |
| Exterior | DCS from the view direction: head yaw 39 (left −1, right 1) and pitch 99 (up 1) on the player; the AI writes 39 and 337 (crew 2) | `aircraft-exterior-arguments.md` |
| Exterior | DCS draws the player's exterior with 114 = 1 in the pilot's cockpit view, and with 0.5 in its mirrors | "Cockpit model" in `../SKILL.md` |
| Exterior | FM suspension `arg_amortizer`, `arg_wheel_rotation`, `arg_wheel_yaw`, `arg_post`, `arg_wheel_damage` | `dcs-suspension` |
| Exterior | `mechanimations` `Arg` steps (gear, doors, `Door0` canopy, `CrewLadder`, bomb bay 26) | `dcs-aircraft` "Mechanical animations" |
| Exterior | Descriptor event fields: `canopy_arg`, `pilot_body_arg`, `ejection_play_arg`, launch bar 85 | `dcs-aircraft` "Crew, canopy and ejection", `../../dcs-aircraft/references/carrier.md` |
| Exterior | Propulsion: engine fan 324+ from engine RPM, piston 370+, propeller 407+/413+/475+, rotor 37/40/447 | `aircraft-exterior-arguments.md`, `../../dcs-aircraft/references/helicopter.md` |
| Exterior | Mission data: country 27 = country ID / 100; `onboard_num` digits on 31/32/52, 442–445, 463–466; AI `lights_data` `argumentlight`; `Damage` cell `args` | `dcs-aircraft` |
| Cockpit | Mainpanel `CreateGauge` (controller, parameter, or exterior argument; built-in controllers such as `mirrors_draw` and `pilot_draw` carry stock-command values to a mod-chosen argument); `GetDevice(0):set_argument_value`; clickable `arg`; `args_initial_state` start values; EFM `ed_fm_set_fc3_cockpit_draw_args_v2` (after gauges, overrides them). Separate channel from exterior arguments | `dcs-cockpit`, `dcs-fm` |
| Ground unit | `animation_arguments`, `drawArgument1/2`, `fireAnimationArgument`, `area_arg`, infantry | `dcs-surface-unit` |
