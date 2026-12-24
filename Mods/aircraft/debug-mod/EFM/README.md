# Debug Mod EFM

Minimal x64 MSVC DLL using DCS's installed public EFM header. The example
provides retractable gear for a conventional three-gear aircraft (see
"Landing gear and suspension logs"), a simple
throttle-driven thrust force, basic lift/drag and pilot pitch/roll/yaw response.
It does not model fuel burn or damage. Coefficients are
test-rig placeholders, not a tuned aircraft model.

Engines are off after a cold start and running after a hot or air start.
Engines Start (RShift+Home `309`) runs the autostart sequence
(`Cockpit/Scripts/Macro_sequencies.lua`), which starts both engines with EFM command
`3150`; Engines Stop (RShift+End `310`) stops them. Stopped engines report zero RPM,
thrust and combustion, give no thrust, and silence the engine sound.

Press `P` (the inherited `Dragging Chute` binding, also bindable on a joystick)
to deploy the drag chute. A second `P` press releases it; the inherited
binding is the only chute binding for this aircraft.
The EFM advances exterior argument 35 from 0 to 1 over three seconds: extraction
finishes at 0.5 and the canopy opens from 0.5 to 1. Arguments 36 and 37 sway
within approximately 3.5 degrees in either direction; the EDM supports up to
10 degrees at their full argument range. The opening canopy adds aerodynamic
drag. Release clears arguments 35–37 and removes player-EFM chute drag. The EFM
does not return legacy FC3 brake-chute parameters. The aircraft descriptor
names `debug-mod_landed-chute` as a released visual EDM, but this custom EFM
does not spawn the detached shape.
The chute is one-use until the aircraft is respawned. AI chute control belongs
to the built-in AI path.

Throttle axes use `2004`–`2006` (`-1` = full thrust, `+1` = idle). Hold the
base-profile Throttle Up/Down keys for gradual changes (`1032`–`1034`), or use
PageUp/PageDown for 8% steps (`66`/`67`); separate left/right steps are also
supported (`165`–`168`). From 90 % lever the EFM drives afterburner args 28
(right) and 29 (left) from 0 to 1 (visual only; total thrust unchanged).
Total maximum thrust is 180 kN; the zero-lift drag coefficient is 0.025 and lift
is limited to `cl` ±2.5, enough for sustained 7 G turns. Pitch stability holds the
1 G trim AoA (lift = weight, clamped to -0.1..0.2 rad), so the aircraft flies level
hands-off at any speed; the stick commands pitch around it. Running engines report
60–100 % RPM following the throttle (Export `LoGetEngineInfo().RPM`); above 50 %
the `avSimpleElectricSystem` AC generators supply power, so AC is available at idle.

Build with Visual Studio 2022 C++ tools and CMake.

From the repository root:

```text
cmake -S Mods/aircraft/debug-mod/EFM -B Mods/aircraft/debug-mod/EFM/build -G "Visual Studio 17 2022" -A x64 -DDCS_GAME_ROOT="$DCS_GAME_ROOT"
cmake --build Mods/aircraft/debug-mod/EFM/build --config Release
cmake --install Mods/aircraft/debug-mod/EFM/build --config Release --prefix "$OPSDCS_ROOT/Mods/aircraft/debug-mod"
```

The source builds `bin/debug_efm.dll`, selected by Debug Mod's `entry.lua` and
`FM/config.lua`. Sources: `src/exports.cpp` (all FM callbacks), `src/aircraft.cpp` (FM, starts,
simulate order, command chain, outputs; log category `DebugMod.EFM`), `src/cockpit/radio.cpp`
(`DebugMod.Radio`), `src/cockpit/sync_device.cpp`
(`DebugMod.Sync`). Deploy the DLL with the mod to Saved Games; native DLL changes
require a full DCS restart. The EFM returns the gear position as gear-post state for three
contacts; brake input goes to the two main gears (zero-based slots 1 and 2):
`iCommandPlaneWheelBrakeOn/Off` (74/75) both, `...LeftOn/Off` (961/962) slot 1,
`...RightOn/Off` (963/964) slot 2. With the user environment variable
`DEBUG_MOD_NOSE_CASTER=1` at DCS start the nose wheel castors
(`ED_FM_SUSPENSION_0_WHEEL_SELF_ATTITUDE` 1, wheel yaw 0) instead of steering.
`DEBUG_MOD_ANTI_SKID=1` makes `ED_FM_ANTI_SKID_ENABLE` return 1; DCS anti-skid then
acts on posts with `anti_skid_installed = true` (none in `FM/config.lua`).
Its sounder-facing engine values are synthetic test signals, not tuned engine
outputs. Validate gear contacts and flight behavior before using this as a
tuned FM example.

`entry.lua` sets the global `DEBUG_MOD_FM` table's `config_path` to `FM/config.lua`.
`ed_fm_configure` logs the received filename, runs that file again with `dcs::LuaFile` (`src/dcs/dcs.h`) and logs
`Lua config: center_of_mass[2] = 1.600 m` (`DEBUG_MOD_FM.center_of_mass[2]`). The FM does not use the value.

Callback diagnostics log the plugin install path once per distinct value,
the first internal-fuel assignment and changes of at least 10 kg (up to 12
values per start), and immortal/unlimited-fuel/easy-flight notifications only
when their values change. Planned failures, damage notifications, and repair
calls are capped at 16, 32, and 8 messages per start, respectively; each cap
emits one suppression notice. Apart from repair, these are observations only: the
EFM does not implement option effects, failures, or damage. `ed_fm_repair` sets
the gear down at once, so DCS sets a repaired aircraft down on its wheels after a belly landing.

## Sound test fixtures

- `debug-mod.lua` registers the aircraft's Lua sounder with `sounderName`.
  `Sounds/Sounders/Aircraft/Planes/DebugMod.lua` creates sources with
  `ED_AudioAPI` and reads EFM-derived values in `onUpdate(params)`.
- `audibleProbe` and `callbackProbe` in that sounder default to `false`. Set
  either to `true` for audible tests; its header maps probe tones to values.
- `Sounds/sdef/Aircrafts/Engines/DebugMod/` silences DCS's generic jet cockpit
  engine sounds (`LeftIn`, `LeftIn2`, `AmbientLeft`, `RightIn`, `RightIn2`,
  `AmbientRight`); see the dcs-sound skill. External engine sounds stay at the
  generic default.
- Descriptor and sound-file edits need a DCS restart. EFM output changes also
  require rebuilding and deploying `bin/debug_efm.dll` before restarting.

## Wing damage and breakoff fixture

- Each wing is an inner quarter (stump) and an outer 3/4 on the outer-wing cell
  argument: left `WING_L_OUT` (cell 23) arg `223`, right `WING_R_OUT` (cell 24)
  arg `213`. The outer 3/4 is hidden from `0.99`; `COLLISION_SHELL` objects named
  `WING_L_OUT` / `WING_R_OUT` bind hits to the cells. Both cells use
  `critical_damage = 10` and `droppable = true`; `droppable` not set behaves
  as `true`; with `false` the argument stops at `0.9` and the wing never breaks off.
- One wing per debris style: the left wing uses the old built-in slot
  (`DamageParts[2] = "debug-mod_oblomok_wing_l"`); the right wing uses the new
  per-cell `droppable_shape = "debug-mod_oblomok_wing_r"` with `DamageParts[1]`
  empty. A cell's `droppable_shape` needs no `DamageParts` entry and replaces
  its slot.
- Inner cells `WING_L_IN` (35, `deps_cells = {23}`) and `WING_R_IN` (36, no deps)
  sit on the stumps (args 225/215, stump hidden from 0.99). Destroying the inner
  cell lights fire slot 3/2; the outer slot 7 fire goes out on the left
  (dependency) and the slot 6 fire keeps burning on the right.
- Outer-cell fire slots 6/7 sit on the stump tip (|z| 1.65), so the fire from a
  destroyed outer cell stays on the aircraft after the outer wing breaks off.
- Damage mask stages on both wing pieces: R (`0.1..<0.4`) one red column, G
  (`0.4..<0.7`) two, B (`0.7..<1.0`) three plus one hole, A (`1.0`) four plus two
  holes on the stump. The debris shows the stage DCS gives it.
- Rebuild: `build_debug_wing_damage_textures.py` (system Python), then
  `build_debug_mod.py` (Blender); deploy the EDMs, textures, and
  `debug-mod.lua`, then restart DCS.
- Test in the air; ground tests produce glitched debris. Explosion at the left
  outer wing from SSE (`r = 2.96` for the right wing):

  ```lua
  local u = world.getPlayer()
  local p, o = u:getPoint(), u:getPosition()
  local r, up = -2.96, 1.72
  trigger.action.explosion({x = p.x + o.z.x * r + o.y.x * up,
                            y = p.y + o.z.y * r + o.y.y * up,
                            z = p.z + o.z.z * r + o.y.z * up}, 0.2)
  return u:getDrawArgumentValue(223), u:getLife()
  ```

- Ballpark with `critical_damage = 10`: power `0.2` adds `0.11..0.34` to the
  argument per hit, `0.05` adds `0.056..0.11`; the first hit costs 1 of 18 unit
  life. Two `0.05` hits reach R, then `0.2` + `0.05` steps reach G and B.
  The argument holds at `0.9` until the cell is destroyed, then jumps to `1.0`,
  unit life drops to 1, and the outer wing falls off. Power `0.5` destroys a
  wing at `0.9`. Use power `0.05`-`0.2` to step through the stages.

## X-ray damage fixture

- `Shapes/Sources/build_debug_xray.py` (Blender) builds `debug-mod_x-ray.edm`: `XArmor00`/`XArmor01` plates,
  `XCrew0`, `XFuelTank0`/`XFuelTank1`, engine 0 parts in a row from the front (`XEng0WaterRadiator`,
  `XEng0OilTank`, `XEng0Carb`, `XEng0Case`), `XJoint` at the right outer-wing root, `XSparWRHOut` along the right
  outer wing.
- Descriptor: `variants.lua` (loaded by `entry.lua`) registers `DebugMod` unchanged, then AI-only variants
  `DebugMod-<name>` from a copy of its table. `DebugMod-XRay` = `piston_engine` (Merlin piston SFM engine; a hit
  on `XEng0Case` crashes DCS on the jet) + `xray_damage` (`XRayShape = "debug-mod_x-ray"`, innards for every shell in body
  cell 82 and cell 24). Temporary test variants go at the end of the installed copy, using the global
  `variant(name, fn)`.
- Aim points (body frame fwd, up, right; from `Mods/tech/gunnery-stand/Scripts/gunnery.py enter`):
  crew through `XArmor00` `-1.0,1.6,0.6` from the right; crew through `XArmor01` + `XFuelTank1` `-1.0,1.6,-0.65`
  from the left; fuel tank `XFuelTank0` (crew behind it) `1.1,1.6,0.65` and engine parts `1.1,1.6,-0.65` from the
  front; clean body `1.5,1.6,-0.15` from the front; `XJoint` `-0.1,1.72,1.825` and spar `-0.1,1.72,3.0` from the
  front.
- Start engines on the parked target and fire after 30 s (AI ground-spawn damage window). On the ground, a spar
  or joint break destroys the whole unit (events 9, 30, 5).

## Startup flame

RAlt+E (`3121`) pops `ED_FM_EVENT_EFFECT` `"JetEngineStartup"` at gain 1 and advances the subtype 0 -> 1 -> 2; RAlt+RShift+E (`3122`) pops gain 0 for subtypes 0..2. Subtype -1 (`EXHAUST_1`) is left out because other players do not see it. The EDM connectors `EXHAUST_1` (roof, behind the fin), `EXHAUST_1_1` and `EXHAUST_2_1` (nozzle exits) and `EXHAUST_3_1` (belly) point aft. `debug-mod.lua` `effects_presets` styles the flame with `JET_ENGINE_STARTUP_BLAST`, using the custom preset `Effects/debug-mod_startup_flame.lua` registered through the `APU_STARTUP_BLAST` entry.

`$OPSDCS_ROOT/skills/dcs-plugin/scripts/check_keyboard_conflicts.py Input/DebugMod/keyboard/default.lua` lists keyboard combos that clash with the DCS bindings.

## Arresting hook

- EDM (`build_debug_mod.py`, `tail_hook()`): a square stick stowed under the belly, pivot
  Blender (-0.40, 0, 1.08), 1.8 m aft. Argument 25 swings it 40 degrees down; the tip ends at
  (-1.78, 0, -0.08), behind the main wheels and just below deck level. The `hook_point`
  connector (tip) and the `HOOK` collision line (pivot to tip) are parented to the swinging control;
  the line has its own argument 25 control that raises it 0.5 m while stowed, clear of a belly landing.
- `debug-mod.lua`: damage cell `[98]` (`HOOK`) for the line, `net_animation = { 25 }`.
- EFM: `iCommandPlaneHook` (69, LAlt+G) toggles the hook; it swings over 1 s and is written to
  argument 25 in `ed_fm_set_draw_args_v2`. `ED_FM_EVENT_CARRIER_HOOKED` events are logged as
  `hook event in: 1` (wire caught) and `2` (unhooked).

## Radio bridge (`src/cockpit/radio.cpp`)

Once the cockpit devices exist, the bridge wires UHF1, UHF2 and UHF G (`avUHF_ARC_164`,
devices 4, 21, 24) and VHF AM and VHF FM (`avVHF_ARC_186`, devices 22, 23) to DC bus 2 and
switches each radio with its power parameter `DEBUG_MOD_<UHF1|UHF2|UHF_GUARD|VHF_AM|VHF_FM>_POWER`. It makes the radio in
`DEBUG_MOD_RADIO_SELECT` the transmitting one, runs push-to-talk (1591/1592) on the
intercom (device 3), and switches the intercom's ground-crew wire. A radio whose power
component is not at the expected offset is skipped and logged. `comm.lua` only loads the
stock aircraft menu. Start frequencies and presets: `Cockpit/Scripts/Common/radio_presets.lua`;
with Easy Comms off, recipients require manual tuning. The global-dump device only dumps
globals and logs subscribed events. The bridge does not alter flight forces.

## Landing gear and suspension logs

- `FM/config.lua` defines three contacts (`WHEEL_F`, `WHEEL_L`, `WHEEL_R`) on the EDM's
  collision lines, which swing with gear extension. The EDM animates gear extension (0 nose, 5 left, 3 right; 0
  folded), strut compression (1, 6, 4), nose steering (2) and wheel spin (101–103); see
  `Shapes/Sources/build_debug_mod.py` `GEAR_ARGS`. The EFM writes its gear
  position to 0/3/5; DCS overrides the argument of a collapsed leg until repair.
- Each start writes `Saved Games/DCS/Logs/debug-mod-efm-forces-<time>.csv`: 20 Hz of model
  time, mass, CG and inertia, then one row per contact (`slot` 0 nose, 1 left, 2 right) with
  the `ed_fm_suspension_feedback` force and point (N and m, body axes), integrity,
  `struct_compression` and wheel speed. The user environment variable
  `DEBUG_MOD_FORCE_LOG_INTERVAL` (seconds) overrides the 20 Hz rate; `0` logs every
  simulation step (about 6 ms). Set it with
  `[Environment]::SetEnvironmentVariable("DEBUG_MOD_FORCE_LOG_INTERVAL", "0", "User")`
  before DCS starts: `dcs_control.py` launches DCS through WMI, which reads the user
  environment, not the calling shell's.
- The cockpit device `Cockpit/Scripts/Systems/Suspension_Telemetry.lua` writes
  `Saved Games/DCS/Logs/<type>-suspension-<time>.csv` at 50 Hz for `DebugMod` and
  `DebugMod-SFM`: height, radar altitude, attitude, speeds, accelerations, gear handle,
  weight on wheels, controls, RPM, fuel, nose steering arg, and per wheel the extension,
  strut and spin args and the compression in metres.
- `DebugMod-SFM` (`variants.lua`, flown through `entry.lua`) is the same aircraft on the
  built-in SFM from `debug-mod.lua` `SFM_Data`, the model AI `DebugMod` units fly.

## 3D kneeboard

`Liveries/cockpit_debug-mod/default/description.lua` replaces the physical
EDM page's diffuse texture with DCS's `mfd3` runtime texture (stock kneeboard
target index 3). The stock `avKneeboard`/`ccKneeboard` pair drives the 2D
window and this 3D page. With the pilot body hidden, press inherited **RShift+P**
to enable `Show Pilot Body`; the map then remains visible with the 2D window
closed. Page commands update both views. No custom kneeboard DLL is needed.
The cockpit builder keeps a blank preview under `Shapes/Sources/` so the EDM
has a diffuse channel to replace; that PNG is not mounted in DCS. Rebuild the
EDM and restart DCS after model or livery edits.
