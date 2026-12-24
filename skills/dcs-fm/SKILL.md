---
name: dcs-fm
description: |
  Load for aircraft flight models: SFM_Data (aerodynamic and engine tables, piston engines) and EFM DLLs selected by make_flyable fm[1]/fm[2], the FM table (config_path, mass properties, suspension), ed_fm_* callbacks, frames, forces, draw args, FC3 stick params, brake chutes and FM debug geometry.
---

## Model

- Three independent inputs:
  1. `AircraftData.SFM_Data` (aerodynamics and engine tables): the AI always flies it; a player flies it when `make_flyable`'s `fm` is `nil`.
  2. The `make_flyable` `fm` table: `[1]` provider plugin id and `[2]` binary key select an FM DLL from that plugin's `binaries`; `config_path`, `center_of_mass`, `moment_of_inertia`, `suspension` configure it (call and arguments: `dcs-flyable`). Borrowing a stock provider, e.g. the F-15C's, gives that aircraft's FM, not an EFM of your own.
  3. The EFM DLL (`$DCS_GAME_ROOT/API/include/FM/wHumanCustomPhysicsAPI.h`): every frame DCS pushes state and input, calls `ed_fm_simulate(dt)`, and pulls forces, moments, params and draw arguments.
- A player with a selected FM provider (`fm[1]`/`fm[2]`) gets propulsion, speed-brake position and draw arguments from the provider DLL; the AI of the same type still flies `SFM_Data`.
- Weapon `fm`, `ModelData` and actuator tables are a separate schema with partly identical names (`dcs-weapons`).
- EFM DLL globals persist across mission restarts: reset per-flight state in `ed_fm_cold_start`, `ed_fm_hot_start` and `ed_fm_hot_start_in_air`.

## SFM (`SFM_Data`)

- Fields: `references/stubs/fm.lua` (`AircraftSFMData`, `AircraftSFMAerodynamics`, `AircraftSFMEngine`). Commented example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua` `SFM_Data`.
- `aerodynamics.table_data` rows are `Mach, Cx0, Cya, B2, B4, Omxmax, Aldop, Cymax`, interpolated by Mach; `engine.table_data` rows are `Mach, Pmax, Pfor` (N), or an `extended` table set replaces them. Piston engine types (`"Piston"`, `"Radial"`, `"Inline"`, `typeng = 2`) run the piston model and ignore the thrust tables.
- A player SFM aircraft from a cold ground start has its engines off and the parking brake set: `iCommandEnginesStart` (309) spools the engines to idle in about 50 s, `iCommandPlaneWheelParkingBrake` (855) toggles the brake; a hot start has neither.
- Read `references/sfm.md` to tune `SFM_Data`: lift, drag, pitch and roll response, AoA limit, thrust and fuel paths (legacy vs `extended`), RPM and spool times, altitude scaling, piston supercharger and overheating.

## EFM configuration

- Set `fm.config_path` before passing the table to `make_flyable(...)`.
- DCS supplies that path to the selected EFM through `ed_fm_configure(const char *cfg_path)`. Receiving the filename does not give the EFM access to the plugin loader's Lua state.

```lua
local cfg_path = current_mod_path .. "/FM/config.lua"
dofile(cfg_path)                       -- FM/config.lua defines DEBUG_MOD_FM
DEBUG_MOD_FM.config_path = cfg_path
make_flyable(aircraft_id, cockpit_path, DEBUG_MOD_FM, comm_path)
```

FM table fields (`[1]`, `[2]`, `config_path`, `center_of_mass`, `moment_of_inertia`, `suspension`, shake, oxygen, `debugLine`, `user_options`): `references/stubs/fm.lua`. Suspension fields: `../dcs-suspension/references/stubs/suspension.lua`; contact behavior: `dcs-suspension`. Complete configs: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/FM/config.lua`, `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/FM/config.lua`.

## EFM frames and callbacks

EFM-facing docs use two coordinate contexts:
- Local/body frame (aircraft-relative): `+x` forward, `+y` up, `+z` right.
- Global/world frame (DCS world): `+x` north, `+y` up, `+z` east.

- DCS -> EFM: `ed_fm_set_atmosphere`, `ed_fm_set_surface`, `ed_fm_set_current_state`, `ed_fm_set_current_state_body_axis`, and `ed_fm_set_current_mass_state` supply environment/aircraft state; `ed_fm_set_command` supplies input. Start callbacks distinguish `ed_fm_cold_start`, `ed_fm_hot_start`, and `ed_fm_hot_start_in_air`.
- EFM -> DCS: compute the flight model in `ed_fm_simulate(dt)`; DCS reads forces/moments through `ed_fm_add_local_force`/`ed_fm_add_local_moment` (or global/component variants), mass changes through `ed_fm_change_mass`, and engine/gear values through `ed_fm_get_param`.
- Order in the public FM header: atmosphere/surface updates before simulation; force/moment and mass-change collection after simulation; current state/mass/atmosphere before start callbacks. The header specifies no complete sequence. Contract: `$DCS_GAME_ROOT/API/include/FM/wHumanCustomPhysicsAPI.h`; minimal implementation: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/exports.cpp`.
- `ed_fm_get_param(ED_FM_FC3_STICK_PITCH / ED_FM_FC3_STICK_ROLL / ED_FM_FC3_RUDDER_PEDALS)` reports the control positions to DCS, without an FC3 avionics profile (`old`). They feed the mainpanel controllers `base_gauge_StickPitchPosition` / `StickRollPosition` / `RudderPosition`. In multicrew, DCS sends them from the client with control to the other crew clients (~18/s), which receive them as `ed_fm_set_command` 2001 = −pitch, 2002 = −roll, 2003 = rudder. Return `-pitch` and `-roll` so the other seats receive the original command values; an unhandled index returns 0 and the other seats get centred controls.
- Multicrew: every crew client runs the EFM, but DCS applies forces and moments only on the client with control; handover state and local throttle: `../dcs-flyable/references/multicrew.md` "Runtime".
- For exterior animation implement `ed_fm_set_draw_args_v2(float *args, size_t size)` and check `size` (1024 on aircraft) before writing an argument index. Legacy exterior `ed_fm_set_draw_args(EdDrawArgument *, size_t)` remains supported, but v2 is preferred. For FC3 cockpit arguments use `ed_fm_set_fc3_cockpit_draw_args_v2`; the legacy FC3 cockpit variant is no longer supported.
- `ed_fm_set_fc3_cockpit_draw_args_v2(float *args, size_t size)` writes cockpit arguments every frame after mainpanel gauges and overrides them. `fc3_cockpit_draw_args = false` in `mainpanel_init.lua` stops the call.
- EFM-driven effects (afterburner args 28/29, startup flame events, piston stack fire, `ED_FM_EVENT_FIRE`): `../dcs-aircraft/references/effects.md` "EFM side".

## EFM fuel and mass

- `ed_fm_set_current_mass_state` reports current mass (kg) and CG (m, body axes from the model origin). Without `ed_fm_change_mass` calls, its mass excludes internal fuel: the EFM adds the initial load.
- `ed_fm_change_mass`: positive `delta_mass` adds kg, negative removes kg; `delta_mass_pos_*` is in metres, body axes from the model origin, not the CG. DCS updates mass and CG, and repeats the call until it returns `false`.
- `$DCS_GAME_ROOT/API/ExternalFMTemplate/ED_FM_Template/ED_FM_Template.cpp` returns burned fuel as positive `delta_mass`, which adds mass. Its position `(-1, 1, 0)` is a placeholder.
- Per tank, return `fuel - reported_fuel` at the fixed tank position, then set `reported_fuel = fuel`. This covers initial load, burn and refuelling; return one tank per call. Reset `reported_fuel` in `ed_fm_release`, not in the start callbacks: they can follow the first `ed_fm_change_mass` calls, and a reset there adds the fuel twice. Example: `change_mass` and `release` in `$OPSDCS_ROOT/Mods/aircraft/spacex/EFM/src/aircraft.cpp`.
- `ed_fm_set_internal_fuel(fuel)` sets total internal fuel in kg at object creation and for refuelling; the EFM distributes it between tanks. `ed_fm_get_internal_fuel()` returns the current total.
- `ed_fm_refueling_add_fuel(fuel)` supplies an increment in kg. Without this export, DCS calls `ed_fm_set_internal_fuel(ed_fm_get_internal_fuel() + fuel)`.
- `ed_fm_set_external_fuel(station, fuel, x, y, z)` is called for each fuel tank at spawn: zero-based pylon index, fuel in kg without the tank's empty mass, and pylon position in body axes. `ed_fm_get_external_fuel()` returns the total.

## Brake chutes

- `SFM_Data.aerodynamics.cx_brk` controls speed-brake drag, not brake-chute drag. A custom EFM calculates its own chute forces and drives its own visual arguments.
- The public EFM header exposes legacy FC-style `ED_FM_FC3_BREAKE_CHUTE_STATUS` and `ED_FM_FC3_BREAKE_CHUTE_VALUE` (`BREAKE` is the spelling). Their effect on a custom EFM's released chute shape is unknown.
- Native chute phase is `0` ready, `0..1` opening, `1` fully open, and `-1` spent. Opening is fixed-rate through `0.1`, then pressure-dependent; it can fail after `0.4` above about `17,000 Pa` or Mach `0.9`, and after `0.9` above about `5,560 Pa`. Sway growth steepens after `0.5`; `0.9` is near fully open. A custom EFM does not inherit these rules.

## FM debug geometry

- External-view FM debug geometry requires `ed_fm_enable_debug_info()` in the EFM DLL to return `true`.
- `drawDebugGeometry = true` in `$USERPROFILE/Saved Games/DCS/Config/autoexec.cfg` is required for geometry rendering.
- Cockpit Lua debug helpers (`show_param_handles_list`, clickable debug flags) do not toggle external FM debug geometry.

## Where

- Install: `$DCS_GAME_ROOT/API/ExternalFMTemplate/` (template and docs), `API/include/` (headers). Minimal three-contact EFM source: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/` (builds into the mod's `bin/`).

## Routing

- `make_flyable` call, FC3 profile `old`, multicrew: `dcs-flyable`. Descriptor fields: `dcs-aircraft`. Suspension contacts: `dcs-suspension`. Native build and toolchain: `dcs-cpp`. `binaries` registration: `dcs-plugin`.
