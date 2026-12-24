---
name: dcs-cockpit
description: |
  Load to build or fix an aircraft cockpit in Cockpit/Scripts: device_init.lua (MainPanel, creators, indicators), mainpanel_init.lua (cockpit EDM, placement, gauges, mirrors, pilot body), clickabledata.lua (buttons, switches, knobs, crew access), cockpit arguments, script load order and Lua states. Has a stub for each of these files.
---

## Model

- `make_flyable` sets the cockpit script root (`dcs-flyable`). Its `device_init.lua` defines:
  - **Mainpanel** (`MainPanel`, device `0`, normally `ccMainPanel`): cockpit EDM, gauges, access to cockpit arguments, some commands addressed to it.
  - **Devices** (`creators[id]`): built-in or plugin-registered class, optional Lua script; commands, updates and state depend on the class (`dcs-device`).
  - **Indicators** (`indicators[index]`): init and page scripts render symbology; optional parent device (`dcs-indicator`).
- Click: EDM clickable point → `elements["PNT_name"]` → `device` (`creators[id]`) → `action` → `SetCommand`.
- Parameter: device → gauge or indicator page.
- Cockpit argument writers: gauge (controller, parameter or exterior argument), `GetDevice(0):set_argument_value(arg, v)`, clickable `arg`. All writers: `dcs-edm` "Who writes an argument in DCS".
- Load order: `device_init.lua`, `mainpanel_init.lua`, creator scripts (not in ID order), indicator init scripts (in `indicators` order), `sounds_init.lua`, `clickabledata.lua`. Native classes and overlays can change it: look up other devices in `post_initialize()`; `GetDevice(id)` can still return `nil`.
- Lua states: `device_init.lua`, `sounds_init.lua` and `clickabledata.lua` share one `_G`; `mainpanel_init.lua` and each `avLuaDevice` script have their own. Share state through parameters or device APIs, constants through `dofile`. `GetSelf()` = current device, `GetDevice(0)` = mainpanel.

## `device_init.lua`

- Stub: `references/stubs/device-init.lua`. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/device_init.lua`.
- `MainPanel` also loads `sounds_init.lua` and `clickabledata.lua` from the script root.
- Optional module-authored includes, loaded before use: `devices.lua` (`devices.X` IDs), `command_defs.lua` (command IDs), `clickable_defs.lua` (helpers).
- Device command IDs: 3000-3999 (`iCommandCockpitDeviceCommandsStart`/`End`); 4000 = `iCommandRepKeyBegin`.
- `linked_devices` (`creators` and `MainPanel`; stock `MainPanel` uses it only with module classes) fills link slots declared by the class (`{{"VHF_Radio", devices.VHF_RADIO}}` on `avIntercomWWII`), usable from `post_initialize`; no effect on creation or initialization order. No slots, field ignored: `avIntercom`, `avBaseRadio`, `avUHF_ARC_164`, `avVHF_ARC_186`, `avILS`, `avSimple*`, `avLuaDevice`.
- Kneeboard: `dofile` `KNEEBOARD/declare_kneeboard_device.lua` after `indicators = {...}`; adds the creator and appends the indicator. `mfd3` page mapping: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Liveries/cockpit_debug-mod/default/description.lua`.
- Input binding to the mainpanel: `cockpit_device_id = 0`, e.g. the common flashlight binding `3256` (no mod handler needed). Default view commands such as F10 work without it. Command-number ranges alone do not determine the destination.

## `mainpanel_init.lua`

Stub: `references/stubs/mainpanel-init.lua`. `CreateGauge`, `Gauge` and controllers: `../dcs-device/references/stubs/device.lua`. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/mainpanel_init.lua`.

### Cockpit model and placement

- `shape_name`: mounted cockpit EDM with non-degenerate exported bounds (else `Model has invalid bounding box`); also names the `<shape_name>.edm.lua` sidecar and the livery folder `Liveries/<shape_name>/` (`dcs-livery`). `Cockpit_<Name>` makes ModelViewer treat it as a cockpit (`dcs-edm`).
- Livery option: `dofile(LockOn_Options.common_script_path .. "tools.lua")`, then `livery = find_custom_livery("<plugin options name>", "default")` (plugin option `CPLocalList`). Example: `$DCS_GAME_ROOT/Mods/aircraft/F-16C/Cockpit/Scripts/mainpanel_init.lua`.
- Origin and head pivots (DCS axes: x forward, y up, z right; `CockpitLocalPoint` and `CockpitAnchorPoint`: `../dcs-aircraft/references/stubs/aircraft-crew.lua`):

| Set | Cockpit EDM origin | Head pivots |
| --- | --- | --- |
| neither | `ViewSettings.Cockpit[1].CockpitLocalPoint` | seat n: `Cockpit[n].CockpitLocalPoint` |
| `cockpit_local_point` | `cockpit_local_point` | seat 1: `cockpit_local_point`; other seats keep their offset to seat 1 |
| `ViewSettings.Cockpit.CockpitAnchorPoint` (`$OPSDCS_ROOT/Mods/aircraft/debug-mod/Views.lua`) | anchor | as "neither" |
| both | anchor | as "neither" |

- With an anchor, `cockpit_local_point` does not move the model or the eyes. It moves the rendered mirror views and the cabin light. If it is not set, seat 1's `CockpitLocalPoint` does this. Setup for mirrors and light: `../dcs-edm/references/cockpit-lighting-and-mirrors.md`, "Mirrors", step 4.

- `seat_points` (camera only): pivot = cockpit EDM origin + `point` for each listed seat, seat 1 included. `Cockpit[n].CockpitLocalPoint` of seats 2 and up is not used as the pivot. `absolute_position = true` inside the `point` array: model coordinates; without an anchor, `cockpit_local_point` shifts them by `cockpit_local_point - Cockpit[1].CockpitLocalPoint`. Stock: `mainpanel_init.lua` of the UH-1H, Mi-8MTV2 and AJS37.
- Eye limits: `Cockpit[n].CockpitLocalPoint` + `limits_6DOF` (or the `seat_points` entry's `limits`), also when `cockpit_local_point` or `seat_points` moves the pivot. Head-tracker translation is first scaled by `Config/View/View.lua` `TrackIR_gain_x/y/z` (0.6 / 0.3 / 0.25 m at full axis).
- Author cockpit geometry relative to the EDM origin. For exterior-model coordinates, parent it under an empty offset by minus the origin. Example: empty `CPT_AircraftOrigin`, the root of the `devices.cockpit` objects in `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Shapes/Sources/flying_carpet_parts.json`, built by `build_flying_carpet.py`.

### Gauges and arguments

- A gauge maps a controller, parameter or exterior argument to a cockpit EDM argument (`arg_number`, `input`, `output`), not necessarily a visible dial. `controllers` requires `local controllers = LoRegisterPanelControls()`.
- Parameter: `CreateGauge("parameter")`, `parameter_name`. Extrapolates between writes: irregular writes (e.g. network values) overshoot, and after a single change, the argument can go past the new value and stay there. For a value that must stay exact, write the argument from a device with `GetDevice(0):set_argument_value` (`$OPSDCS_ROOT/Mods/aircraft/knight-rider/Cockpit/Scripts/Systems/Mirrors.lua`). Gauge example: `LeftBrakePedal` in `$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Cockpit/Scripts/mainpanel_init.lua`.
- Cockpit and exterior arguments are separate channels. To drive both:
  - Device: `set_aircraft_draw_argument_value(arg, v)` and `GetDevice(0):set_argument_value(arg, v)`. Each call takes about 0.03 µs, so writing a few hundred arguments every update costs nothing noticeable. Example: `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Cockpit/Scripts/Systems/Carpet_Animation.lua`.
  - Exterior to cockpit: `CreateGauge("external_arg")`, `external_arg` = exterior, `arg_number` = cockpit argument. Stock pilot body (head, breathing, stick, visor) and canopy (stock exterior argument 38): `$DCS_GAME_ROOT/Mods/aircraft/F-16C/Cockpit/Scripts/mainpanel_init.lua`.
- Stick and pedals: `controllers.base_gauge_StickPitchPosition`, `base_gauge_StickRollPosition`, `base_gauge_RudderPosition`; the EFM answers `ED_FM_FC3_*` (`dcs-fm`). Multicrew: other seats show the controlling seat's controls without own sync; values hold between network updates. Example: Debug Mod `RudderPedals`.

### Stock mirror and pilot commands

- The commands only change a mainpanel value. A gauge on the matching controller copies it to a mod-chosen cockpit argument that the EDM animates.
- Mirrors: `iCommandToggleMirrors` (1625) flips a value that ramps 0..1 at `mirrors_data.animation_speed` per second (1 = out). Gauge: `controllers.mirrors_draw`, `input`/`output = {0, 1}`. Works with `flaps` and `flaps_data`; moves meshes only, does not switch the rendered reflection. Example: `mirrors_draw` in `$DCS_GAME_ROOT/Mods/aircraft/F-5E/Cockpit/Scripts/mainpanel_init.lua`.
- Pilot body: `iCommandCockpitShowPilotOnOff` (835) cycles the draw level (initial `draw_pilot`; Options `show_pilot_body` overrides it). Gauge: `controllers.pilot_draw`; 0.1 own seat shown (body without head), 0 full body seen from another seat, 1 hidden. Module equivalents: `Pilot_Model`, `ShowCrewBody` with params `{crew index}`. Examples: `mainpanel_init.lua` in `$DCS_GAME_ROOT/Mods/aircraft/{F-16C,Uh-1H,CH-47F}/Cockpit/Scripts/`.
- Bindings: `base_keyboard_binding.lua` and `base_joystick_binding.lua` have both commands, `common_*` neither. Own bindings need no `cockpit_device_id`: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Input/DebugMod/keyboard/default.lua`.
- Own ramp, state and binding: handle a mod command in a device and write the argument (`GetDevice(0):set_argument_value`, `set_aircraft_draw_argument_value`).

### Rendered mirrors

Build order, from the model to the test in DCS: `../dcs-edm/references/cockpit-lighting-and-mirrors.md`, "Mirrors".

- One `mirrors_data.flaps_data` record per view. A visible view's `elem_name` must resolve to an EDM element; one EDM connector can be both `elem_name` and `connector`, which is the position and direction of the mirror. `target = N` renders to texture `mirrorsN`; the cockpit livery maps it to an exact EDM material name. Connector, mesh and material names are mod-authored. `target` 0 to 2: a higher target overwrites other mirror settings (tilted views, crash at mission start).
- `availability_arg` gates one view; without it, the view is always on. Records can share it, and it can also animate the mirror: Debug Mod argument 340 gates and tilts the centre mirror; 341 gates and yaws both side mirrors.
- Animated mirror: `MirrorsRenderScheme >= 2` in the sidecar and at least two `flaps_data` entries, with targets `0` and `1`; with only one real mirror, target `1` can be a dummy (unresolved `elem_name`, `availability_arg = 999`).
- Examples: three views in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/mainpanel_init.lua` (it has an anchor, but does not set `cockpit_local_point`). Two adjustable side mirrors in `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Cockpit/Scripts/`: views in `mainpanel_init.lua`, up/down and left/right arguments in `Systems/Mirrors.lua`. Position setup of both: step 4 of the build order.
- Livery `mirrorsN` mapping changes need a DCS restart; a mission restart can keep the old mapping.

## Clickables

- Stub: `references/stubs/clickabledata.lua`. Push buttons, 2-position and spring-loaded 3-position switches, knobs, detent knobs and debug globals: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/clickabledata.lua` with the control helpers in `clickable_defs.lua` (most controls go through the multicrew device `devices.SYNC`). Receiving commands: `Systems/Front_Panel.lua` in the same folder.
- Limited and movable axes, multiposition switches, combined button and axis (`default_button_axis`): `$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/Cockpit/Scripts/clickable_defs.lua`; its unused animated-lever helper is unverified.
- The `elements` key must match the EDM clickable-point name; check this first when a control does not respond. Authoring: `scaffold_clickable` (`dcs-edm`).
- Only `device` receives the click; other devices listening to the command do not intercept it. To extend a control whose device code cannot change, route it to your own device and forward the action through a command path the original device supports.
- `device = 0` is the mainpanel, not an `avLuaDevice`. `GetDevice(0)` argument access: `get_argument_value`, `set_argument_value`, `update_arguments`.
- Reach: about 2.5 m from the current eye point in every seat, including moves by `cockpit_local_point` or `seat_points`; no Lua setting changes it.
- `crew_member_access` limits mouse and VR use only, not input profiles or cockpit state sync (multicrew: `dcs-flyable`).
- `arg` holds the clickable's state; a direct `SetCommand` call does not update it. `SetCommand`, subscriptions, dispatch and programmatic clicks: `dcs-device`.
- `SetCommand` runs but the mesh does not move: check `arg`, `arg_value`, `arg_lim`, `updatable`, `animated`, `animation_speed` and the EDM animation on `arg`.
- Mouse: LEV = wheel or drag; `{BTN, LEV}` = left click, wheel; `{TUMB, TUMB}` = left click, right click.
- `animated` changes:

| | Animated | Not animated |
| --- | --- | --- |
| BTN/TUMB command (BTN: press and release) | when the movement ends | at once |
| TUMB, `arg_value = {2, -2}`, limits -1..1 | exceeds the limits: argument and value ±2 | ±1 |
| TUMB, `cycle = false`, repeated click at the end position | no command | same value again |
| BTN/TUMB without `sound` | silent | stock click, repeated with `is_repeatable` (LEV wheel: silent); `sound = {{-2, -2}}`: silent |

- VR fields: stub; stock examples: `rg -n "class_vr|turn_box|attach_(left|right)|\bside\s*=" "$DCS_GAME_ROOT/Mods/aircraft" -g "clickable*.lua"`.
- Sounds: `sounds[sound_id] = {"sdef_key"}` in `sounds_init.lua` (`Sounds/sdef/`), optional symbolic IDs in `sound_defs.lua`, used by `element.sound`. Stub: `../dcs-sound/references/stubs/sounds-init.lua`. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/sounds_init.lua`. Assets and device-host audio (separate playback path): `dcs-sound`.

## Debugging

- Live parameter values: `show_param_handles_list(true)`; `false` turns it off.

## Where

- `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/`: `clickable_common.lua` (`class_type`, debug defaults), `devices_defs.lua`, `elements_defs.lua`, `tools.lua`, `mission_prepare.lua`.
- Stock composition: `$DCS_GAME_ROOT/Mods/aircraft/F-16C/Cockpit/Scripts/device_init.lua`. Commented clickable fields: `$DCS_GAME_ROOT/Mods/aircraft/F-100D/Cockpit/Scripts/clickable_defs.lua`.

## Routing

- Registration: `dcs-plugin`, `dcs-aircraft`, `dcs-flyable` (with multicrew). Devices, commands and parameters: `dcs-device`. Displays and render targets: `dcs-indicator`. Cockpit EDM, arguments and mirror models: `dcs-edm`. Cockpit livery: `dcs-livery`. Audio: `dcs-sound`. Overlays on another aircraft, including `attachment_point_connector` and `attachment_position`: `dcs-plugin-system`. `iCommand*` IDs: `dcs-lua`.
