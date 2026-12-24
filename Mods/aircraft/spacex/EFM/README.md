# Super Heavy first in-game rig

The x64 EFM has vertical +Y thrust (73.5 MN total at full throttle, about 2.23 MN per engine), approximate drag, rate damping and three fixed-down virtual wheel posts. The 13 inner engines gimbal together up to ±15° under pitch/roll stick input; their lateral thrust and moments about the current CG match exterior args `600..625`. Both joystick axes (`2001`, `2002`) and the base keyboard profile's pitch/bank start/stop commands (`193..200`) are handled. The 20 outer engines remain fixed. Running engines burn internal fuel; `ed_fm_change_mass` adds the initial internal and external fuel mass and removes burned fuel. The EFM does **not** yet model grid-fin aerodynamics, yaw/roll about the rocket's upright axis, RCS, or the ship's own propulsion. Full-throttle flight is not calibrated.

`Stores/Starship25.lua` defines an optional stage-sized drop tank (120 t estimated empty mass plus 1,200 t external fuel). `ed_fm_set_external_fuel`/`ed_fm_get_external_fuel` retain its fuel amount but do not consume it. The EFM logs mass/CG assignments, external fuel callbacks and bounded 1–5 s force samples. Inject `Scripts/probe.lua` with `dcs_control.py lua --file Mods/aircraft/spacex/Scripts/probe.lua` during a mission for altitude/velocity/acceleration/draw-argument samples in `dcs.log`.

Contact line length is 0.8 m, virtual tire radius 0.15 m, and travel 0.25 m. `FM/config.lua` uses 80 MN/m per post so three supports with a ~3.2 m footprint can resist the overturning tendency of a 70 m booster with a high center of mass. Its mass, CG, inertia, stiffness, and damping are test estimates—not verified rocket data. Tune against actual ground-settling telemetry before flight tests.

From the repo root:

```text
cmake -S Mods/aircraft/spacex/EFM -B Mods/aircraft/spacex/EFM/build -G "Visual Studio 17 2022" -A x64 -DDCS_GAME_ROOT="$DCS_GAME_ROOT"
cmake --build Mods/aircraft/spacex/EFM/build --config Release
cmake --install Mods/aircraft/spacex/EFM/build --config Release --prefix "$OPSDCS_ROOT/Mods/aircraft/spacex"
```

Deploy `bin/superheavy_efm.dll` alongside the mod's Lua, exterior/cockpit EDMs and textures to `Saved Games/DCS/Mods/aircraft/spacex/`. Restart DCS after any plugin or DLL change. Select **Super Heavy (Booster 9)** as a player aircraft; start **Ground hot** with the throttle at idle. `dcs.log` logs `SuperHeavy.EFM` configure/start; Ctrl+Pause displays EFM watch text. No Mission Editor compatibility or settled stance has been validated in DCS yet.
