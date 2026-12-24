# Helicopters

## Procedural rotor

- `rotor_animation` makes DCS draw the main rotor from FBX blades on a hub EDM. It needs a positive `rotor_RPM` and an even `blades_number` (tandem: blades of both rotors); an odd count logs `Odd number of rotor blades in twin rotor helicopter` and nothing is drawn.
- Hub EDM: `CONNECTOR` empties `BLADE_1`..`BLADE_n` under a node rotated by arg 40, one turn per arg 0..1. DCS attaches one blade per connector and turns the blades only through this node; without the connectors DCS crashes in `enlight HelicopterRotor::renderFar`. Tandem rotors counter-rotate with one hub EDM per rotor, each with its own arg 40 direction.
- Blade FBX: one blade along -X from the hub pivot. The FBX material name is the texture basename; DCS also loads `<name>_flir`. FBX export settings: `dcs-edm`.
- Tail rotor: `rotor_animation.tail_rotor = {blades_count, modelBlade_FBX, rotor_direction, rotor_locations = {{pos, yaw, roll}}}` draws blades only (no hub EDM). The blade FBX spins about its +X like a propeller, with the blade along +Z from the pivot; `yaw = math.rad(90)` turns the axis to the left side. Example: `$DCS_GAME_ROOT/CoreMods/aircraft/Mi-24P/Mi-24P.lua`.
- On the aircraft model DCS writes the rotor phase to arg 37 (0..1, cycling) and sets arg 447 = 1 while it draws the procedural rotor. Keep a model rotor for rest and spin-up on arg 37 and hide it from arg 447 = 0.5.
- A player EFM reports the rotor speeds in `ed_fm_get_param`: `ED_FM_PROPELLER_0_RPM` (main rotor; DCS switches to the procedural rotor and sets arg 447 from it) and `ED_FM_PROPELLER_1_RPM` (tail rotor). Without the tail rotor speed, DCS draws the procedural tail blades only as a shadow.
- Example: `build_rotor_assets()` in `$OPSDCS_ROOT/Mods/aircraft/skycrane/Shapes/Sources/build_s64.py` (blade FBX, hub EDM, LOD and bound FBX, cut from the aircraft model).

## Helicopter AI

- Parked stance: an AI helicopter's wheels touch the ground at the descriptor `*_gear_pos` fully extended, then the struts compress by about 0.48 × |`lead_stock_support`| (nose) and 0.48 × |`lead_stock_main`| (mains), writing ≈ 0.48 to args 1 (nose) and 4/6 (main), and the origin sinks by that compression: it rests at about -`nose_gear_pos.y` − 0.48 × |`lead_stock_support`| above ground. An EDM with the fully extended tire bottom at `*_gear_pos` and |`lead_stock_*`| metres of strut travel per arg unit then shows the wheels on the ground. A `nose_gear_pos.y` at or above 0 (origin at or below ground) destroys the helicopter at spawn.
- `MOI` and `moment_of_inertia` must fit the helicopter mass; inertia from a heavier donor makes the AI fly backwards or stall.
- Tuning order from a donor: mass, `MOI`/`moment_of_inertia`, `thrust_correction` until it lifts off, then `centering`.
- Examples: `$DCS_GAME_ROOT/CoreMods/aircraft/CH-47F/CH-47F.lua` (tandem), `$DCS_GAME_ROOT/CoreMods/aircraft/Ka-50/Ka-50.lua` (coaxial), `$DCS_GAME_ROOT/CoreMods/aircraft/Mi-24P/Mi-24P.lua` (main and tail rotor, `tail_rotor` blades).
- Set `H_din_two_eng` no higher than the altitude the helicopter reaches in a reduced-speed climb; above that the AI sinks into terrain while still climbing toward the ceiling.
- `centering` acts on a parked, cold helicopter too; large values pitch it over on the ground.
- Cold start: the rotor first turns about 75 s after spawn; `apu_rpm_delay`, `Startup_Prework` 10 and `Startup_Duration` 10 do not shorten this.
- Sling-load hookup needs the unit field `ropeLength`; the Mission Editor payload tab writes it (default 15) only for types with `helicopter_hook_pos`. Player hookup height follows `ropeLength`.
