---
name: dcs-weapons
description: |
  Load to add or change weapons and payloads in a DCS mod: declare_weapon (missiles, bombs, cluster bombs, rockets, torpedoes, shells), declare_loadout (CLSIDs, racks, pods, gunpods, fuel tanks), aircraft pylons and gun mounts, warheads, fuzes and fuze settings, weapon flight models, seekers and AI launch ranges. Has the weapon/loadout stub, a donor table per weapon family, a flight-model reference (classic fm, extended fins, actuator, all 58 ModelData slots) and structural FM samples.
---

# Skill: dcs-weapons

## Model

```text
declare_weapon   name, wsTypeOfWeapon, scheme
  |- aircraft:  declare_loadout -> Pylons: pylon(..., {{CLSID = ...}})
  |             single store: attribute = the weapon's wsTypeOfWeapon
  |             rack or pod:  wsTypeOfWeapon = the weapon's, attribute = the container's type
  |- surface:   GT.WS[].LN[].PL[].type_ammunition = wsTypeOfWeapon (missile, rocket) or shell_name = {name} (shell)
  '- gun:       Guns: gun_mount(...) supply.shells = {name}
```

- `entry.lua` loads the weapon, then the loadout, then the unit that uses them, then calls `plugin_done()` (`dcs-plugin`). Changes need a DCS restart.
- `scheme` selects the flight and guidance model, `class_name` the simulation class. Missiles with only `ModelData` (AIM-9, 9M33) set neither. Both decide which blocks (`fm`, engine, seeker, autopilot, fuze) the weapon needs. Start from a donor with the same `scheme` and the same user (aircraft or surface unit), and keep its blocks complete.
- `model` is the EDM. `shape_table_data` registers the shape: `name` (shape key), `file` (EDM), `index`.
- `wsTypeOfWeapon` = `{Level1, Level2, Level3, Level4}`: keep the donor's Level2 and Level3; Level4 = `WSTYPE_PLACEHOLDER` unless a concrete ID is needed.
- A loadout does not always have its own weapon: pods, tanks and racks have none.
- Registration, Mission Editor display, launch, guidance and damage can each fail separately; test each one. Spawned shooter and target geometry, shot tracking and repeats: `examples/weapon-test.lua` (SSE).
- Fields: `references/stubs/weapons.lua`. Functions: `../dcs-plugin/references/stubs/plugin.lua`. Pylons and gun mounts: `../dcs-aircraft/references/stubs/aircraft-weapons.lua`.

Complete examples in `$OPSDCS_ROOT/Mods/`:

| Example | Files |
| --- | --- |
| IR air-to-air missile, loadout and pylons (`ModelData` only) | `aircraft/debug-mod/Weapons/debug_aam.lua`; pylons: `variants.lua` (`Weapons`); load order: `entry.lua` |
| Command-guided SAM (`ModelData` only) with its launcher unit | `tech/missile-stand/Database/stand_sam.lua`, `missile_stand.lua` |
| Unguided rocket with its launcher unit | `tech/bm-13/Database/m13_rocket.lua`, `bm_13.lua` |
| Shell with its launcher unit | `tech/infantry-dog/Database/infantry_dog_bite.lua`, `infantry_dog.lua` |

Aircraft missile wiring (not a complete missile; mass, warhead and all missing blocks come from the donor):

```lua
local WPN = {
  category = CAT_MISSILES,
  name = "MY_MISSILE",
  scheme = "Harpoon",
  class_name = "wAmmunitionAntiShip",
  model = "my_missile",
  mass = 600, -- placeholder, kg
  wsTypeOfWeapon = {wsType_Weapon, wsType_Missile, wsType_AS_Missile, WSTYPE_PLACEHOLDER},
  warhead = predefined_warhead("AGM_84D"),
  -- plus the donor's shape_table_data, launch data, fm, engine and guidance blocks
}
declare_weapon(WPN)

declare_loadout({
  category = CAT_MISSILES,
  CLSID = "{MY_MISSILE}",
  attribute = WPN.wsTypeOfWeapon, -- links the loadout to the weapon
  Count = 1,
  Cx_pil = 0.0015,
  Weight = WPN.mass,
  Elements = {{ShapeName = "my_missile"}},
})

-- aircraft descriptor; the connector is in the aircraft EDM
Pylons = {
  pylon(1, 0, 0, 0, 0,
    {use_full_connector_position = true, connector = "Pylon1"},
    {{CLSID = "{MY_MISSILE}"}}), -- links the station to the loadout
}
```

## Donors

`AWP` = `$DCS_GAME_ROOT/CoreMods/aircraft/AircraftWeaponPack`, `TWP` = `$DCS_GAME_ROOT/CoreMods/tech/TechWeaponPack/Database/Weapons`.

| Family | `scheme` examples | `class_name` | File |
| --- | --- | --- | --- |
| AAM, active radar | `aa_missile_amraam2` | `wAmmunitionSelfHoming` | `AWP/aim120_family.lua` |
| AAM, semi-active radar | `aa_missile_semi_active`, `AIM-7MH`, `R-27R` | `wAmmunitionSelfHoming` | `AWP/aim7_family.lua`, `r27_family.lua` |
| AAM, IR | `R-27T` | `wAmmunitionSelfHoming` | `AWP/r27_family.lua` |
| AAM, IR, `ModelData` only (AIM-9) | none | none | `AWP/aim9_family.lua` |
| MANPADS | `self_homing_spin_missile2` | `wAmmunitionSelfHoming` | `TWP/manpads_missiles.lua` |
| SAM | `command_guided_missile_rapier`, `passive_plus_IR_homing_missile` | `wAmmunitionVikhr`, `wAmmunitionSelfHoming` | `TWP/misc_sams.lua` |
| SAM, command guided, `ModelData` only (9M33) | none | none | `TWP/osa_tor_family.lua` |
| ATGM, command guided | `shturm_new`, `command_guided_spin_missile` | `wAmmunitionVikhr` | `AWP/AS_missiles.lua` |
| ASM, laser | `AGM-114K`, `APKWS`, `AGM-65E`, `KH-29L` | `wAmmunitionLaserHoming` | `AWP/AS_missiles.lua`, `agm65_family.lua`, `kh25_29_family.lua` |
| ASM, TV/IR | `AGM-65`, `KH-29T` | `wAmmunitionSelfHoming` | `AWP/agm65_family.lua`, `kh25_29_family.lua` |
| Anti-radiation | `agm_45`, `agm_78`, `arm_v3` | `wAmmunitionSelfHoming` | `AWP/anti-radiation missiles.lua` |
| Anti-ship | `Harpoon`, `AGM-84E` | `wAmmunitionAntiShip` | `AWP/cruise_missiles.lua` |
| Cruise | `sat_cruise_missile`, `KH-101` | `wAmmunitionCruise`; `sat_cruise_missile` also `wAmmunitionAntiShip` (`AGM_84H`) or `wAmmunitionSelfHoming`, per donor | `AWP/cruise_missiles.lua` |
| Guided artillery missile | `sat_missile_artillery`, `sat_cluster_missile_artillery` | `wAmmunitionSelfHoming` | `TWP/ammunition_missiles.lua` |
| Bomb, free fall / parachute | `bomb_common_v2` / `bomb_parachute_v2` | none or donor's / `wAmmunitionBallute` or none, per donor | `AWP/common_bombs.lua` |
| Bomb, GPS / laser | `bomb_jdam` / `bomb-paveway-III`, `bomb_jdam_laser` | `wAmmunitionChangeableTrajectory` / `wAmmunitionLaserHoming` | `AWP/JDAM.lua`, `paveway.lua` |
| Glide bomb | `JSOW_AB`, `JSOW_C` / `GBU-39` | `wAmmunitionCruise` / `wAmmunitionChangeableTrajectory` | `AWP/glide_bombs.lua` |
| Cluster bomb | `bomb-cassette`, `bomb_cassette_v3` | `wAmmunition` | `AWP/cluster_bombs.lua` |
| Rocket | `nurs-standard`, `nurs_standard_v2` | `wAmmunitionNURS`; v2: none | `AWP/rockets.lua`; v2: `$DCS_GAME_ROOT/CoreMods/WWII Units/Weapons/Weapons.lua` |
| Torpedo | `guided_stab_torpedo`, `unguided_torpedo` | `wAmmunition` | `rg -l CAT_TORPEDOES "$DCS_GAME_ROOT/CoreMods" -g "*.lua"` |

Find others:

```text
rg -n --glob '*.lua' 'declare_(weapon|loadout)\s*\(|scheme\s*=|cluster_desc\(' "$DCS_GAME_ROOT/CoreMods"
```

- Official module weapons are in `$DCS_GAME_ROOT/CoreMods/`; `$DCS_GAME_ROOT/Mods/` may have no plaintext declarations.
- Many stock comments are Russian (UTF-8 or Windows-1251): decode them before reading.
- Community source when stock files have no match: CH packs, `Saved Games/DCS/Mods/tech*/CH Military Asset Pack*/**/Database/Weapons/*.lua` (surface guns, SAM, artillery, MLRS, guided missiles). Packs in `tech_disabled` are only a source, DCS does not load them.
- `anti_ship_missile_tb` (CH packs): also used for missile-type artillery (ATACMS, GMLRS, Excalibur, DF-21D), with `class_name = "wAmmunitionSelfHoming"`, `fm` and `engine_control.burst_signal = 9999`. It is not a tube-artillery shell.
- Registered result: opsdcs-api `GET /db-weapons`, `/db-launcher`, `/db-warheads`, `/db-fuzes`. `/db-launcher` and `ByCLSID` in `/db-weapons` contain the final loadouts; `_file` and `_origin` name their source. They do not show duplicate CLSIDs.

## Missiles and guided weapons

- Player launch from Lua with `avSimpleWeaponSystem` `launch_station` (`dcs-device`):

| Weapon | Target |
| --- | --- |
| Radar AAM | the target that `avSimpleRadar` tracks, see below |
| IR AAM (AIM-9, R-27T) | its own seeker finds a target in its view. The R-27T also does this with `WS_IR_MISSILE_LOCK` = 0 |
| Laser (GBU-12, AGM-65E) | does not follow a laser spot (code 1688), also with `mode` 0-3 (GBU-12). Released with `emergency_jettison`, the GBU-12 follows the spot |
| AGM-65D, GBU-38, AGM-45, AGM-88, AGM-84D | none: it does not guide to the target. AGM-45 and AGM-88 do not find an active radar |

- Player launch with `avSimpleRadar` and `avSimpleWeaponSystem`: a radar missile gets its target only from a radar track (`RADAR_MODE` 3), not from a detected target (no TWS launch). After unlocking 1-2 s after launch, AIM-120 still guides (launch ranges 11-30 km; while the radar tracks a second target: 14-17 km); AIM-7 and R-27R do not.
- Launch data (`D_max`, `Range_max`, `Mach_max`, `Fi_*`, ...) is separate from the flight model: most stock missile declarations have it. Fields: stub `WeaponMissileLaunchData`.
- Countermeasures: many schemes have a second `ccm_k0` in the seeker block (R-27R, AIM-120: `sensor`; MANPADS: `simple_IR_seeker`), and the values can differ (R-27R). Set both; which one the simulation uses is unknown.
- Range tables (`LaunchDistData`, `MinLaunchDistData`, ...): stub `WeaponData`; example `AWP/JDAM.lua`.
- Flight models are different families, and their fields do not mix: classic `fm`, extended-fin `fm`, positional `ModelData`. Some missiles have both `fm` and `ModelData`. For the AIM-120B, the drag in `fm` (`Cx0`) changes the flight and the thrust in `ModelData` does not. Fields, units and the `ModelData` slots: `references/missile-flight-model.md`; read it before changing one. Structural samples: `examples/weapon-fm-config.lua`.
- Cruise and anti-ship families use `seeker`, `final_autopilot`, `boost` and `march`, plus in `AWP/cruise_missiles.lua`: `Harpoon` `autopilot`; `AGM-84E` `control_block` and `autopilot`; `sat_cruise_missile` (SLAM-ER) `control_block` and `cruise_autopilot`. AAM families have their own seeker, gimbal, autopilot, actuator, motor and fuze blocks.
- Deploying wings: scheme-specific combinations of `addDeplSw`, `no_wings_A_mlt`, `wingsDeplProcTime` and `wingsDeplDelay`.
- The `category` of the weapon and of its loadout are separate, and neither replaces `wsTypeOfWeapon`. Most AAMs use `CAT_AIR_TO_AIR`. `Ataka_9M220` (`AWP/AS_missiles.lua`) is declared as `CAT_MISSILES` with an AS-missile type, but its loadout `{2x9M220_Ataka_V}` uses `CAT_AIR_TO_AIR` and is listed under AAM. The label does not change guidance or type.

## Bombs and clusters

- Bombs have a bomb `scheme`, aiming data (`targeting_data.char_time`), a warhead and fuze blocks, and, depending on the family, guidance. Guided and glide bombs can use the flight model and deploying wings of guided weapons.
- Cluster bombs are built in different ways. Keep the donor's complete structure, including release and effect fields:

| Pattern | Example |
| --- | --- |
| Separate component (`CAT_CLUSTER_DESC`, `cluster_scheme`); dispenser `scheme = "bomb-cassette"` with `launcher = {blocks = {"cluster"}, cluster = <component descriptor>}` | `AWP/cluster_bombs.lua` |
| `launcher.cluster = cluster_desc("Bomb_Other", wsType_Bomb_Cluster, <data>)` | `AWP/glide_bombs.lua` |
| The same, with `combine_cluster(<base>, <overrides>, "cluster")` as data | `$DCS_GAME_ROOT/CoreMods/aircraft/M-2000C/Weapons/M2KC_BLG66.lua`; stock CBU-99 |

## Unguided rockets

- Example: `$OPSDCS_ROOT/Mods/tech/bm-13/Database/m13_rocket.lua` (`CAT_ROCKETS`, `nurs-standard`, `wAmmunitionNURS`, `{wsType_Weapon, wsType_NURS, wsType_Rocket, WSTYPE_PLACEHOLDER}`); launcher: `Database/bm_13.lua` (`LN.PL.type_ammunition`). Its comments say which values are tuning inputs. Aircraft rockets also need a pod loadout and a pylon.
- Keep the donor's `fm` (geometry, inertia, drag, wind) and `engine` (fuel, impulse, burn time, nozzle, smoke) together. Other rocket schemes have other fields.
- Surface-launched cluster rockets (community only): CH China `Database/Weapons/PHL11_Rockets.lua`, `scheme = "nurs-ground-cluster"` with `launcher.cluster = cluster_desc(...)` and `fuze.fire_height`.

## Shells, guns and gunpods

- `declare_weapon({category = CAT_SHELLS, ...})` defines only the ammunition. Fields: stub `WeaponShellData`. The shell's `k1` is unrelated to `K1` in the extended-fin FM. Working minimal shell with launcher: `$OPSDCS_ROOT/Mods/tech/infantry-dog/Database/infantry_dog_bite.lua` and `infantry_dog.lua`. Tube artillery ballistics (not a complete shell):

```lua
declare_weapon({
  category = CAT_SHELLS,
  name = "MY_155_HE",
  v0 = 928.0, Dv0 = 0.0015, Da0 = 0.0005, Da1 = 0.0004,
  cx = {1.0, 0.29, 0.82, 0.172, 1.32},
  k1 = 2.5e-09, life_time = 200,
})
-- GT.WS launcher: LN.PL[p].shell_name = {"MY_155_HE"}
```

- Aircraft guns: `Guns = {gun_mount("<template>", ammo_override, mount_override, trigger_override)}`. `ammo_override` is required (`{}` = template ammunition). `supply` sets shells, mixes and count, `gun.rates` the fire rate; `barrels_count` has no effect. Muzzle, ejector, ammo box and effects set geometry and visuals. Wrapper functions can build the mount first.
- `declare_gun_mount(name, mount)` builds a complete mount from your own `gun` and `supply` without a template. It fills in missing trigger, effects, names and cartridge values.
- Gunpods are loadouts: `gun_mounts` fires, `Elements` only shows the pod. `gun_mounts` is a list of `gun_mount(...)` results or `get_predefined_aircraft_gunpod("<name>")` (names: keys of `weapons_table.aircraft_gunpods`; an unknown name raises an error). Examples: `AWP/gunpods.lua`.
- Examples: `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/flying-carpet.lua` (`Guns`: ammo count, muzzle connector); shell mixes, ejectors, rates and effects: `$DCS_GAME_ROOT/CoreMods/aircraft/F4U-1D/F4U-1D_Weapons.lua`, `$DCS_GAME_ROOT/CoreMods/aircraft/F-100D/Entry/F-100D.lua`.

## Loadouts and pylons

- `CLSID` is the key used in `Pylons` and missions. It is not the weapon's `name` or a `shell_name`. It must belong to a registered or built-in loadout.
- `Elements` are the visible shapes: `IsAdapter` marks the rack, and `payload_CLSID` with `connector_name` places a store on it. Some donors set `Position`, `attach_point_position` or `DrawArgs`. Copy a comparable single store, rack, gunpod or control pod.

| Loadout | Example |
| --- | --- |
| Triple rack: `wsTypeOfWeapon` = bomb, `attribute = {wsType_Weapon, wsType_Bomb, wsType_Container, WSTYPE_PLACEHOLDER}`, `Count`, `settings` | `ter_9a_bombs` in `AWP/common_bombs.lua` |
| Rocket pod: `wsTypeOfWeapon` = rocket, `attribute = {wsType_Weapon, wsType_NURS, wsType_Container, ...}` | LAU-68 in `AWP/rockets.lua`, built by `BatchDeclareLoadout` in `AWP/common_definitions.lua` |
| Racks and pods with nested stores (generator) | `AWP/common_definitions.lua` |
| ECM and control pods | `AWP/pods.lua` |
| Targeting pods with sensors | `AWP/targeting_pods.lua` |
| Fuel tank (`Weight_Empty`, `Capacity`) | `$OPSDCS_ROOT/Mods/aircraft/spacex/Stores/Starship25.lua` |

- A pod's function does not come from its shape or from `control_container_data` (turreted gunpods have it too).
- Drag: declared missiles often give `Cx_pil` as an index (about 1-15), loadouts give a coefficient, often index / 4096 (`AWP/anti-radiation missiles.lua`, AGM-45/78). A few stock loadouts use index-sized values (Kh-28); take the scale from a comparable loadout. For AIM-120B copies under an AI aircraft (one per station, each with its own loadout), the missile's own `Cx_pil` changes the speed: 20 is slower than the stock 2.5. 0 is also slower than the stock value, so it does not mean no drag. The loadout's `Cx_pil` (0 to 8) has no effect there. `Cx_pil` of a rack covers the whole rack with stores in many donors, `Cx_item` is one store.
- `pylon(index, weapon_start, x, y, z, connector_data, pylon_data, order)`: `connector_data` must be a table and is copied onto the station. `weapon_start`: `0` rail, `1` catapult, above `1` hatch. `Order` defaults to `index`; its effect is unknown. Per-station store options (`arg_value`, `required`, `forbidden`, `Cx_gain`, ...): `aircraft-weapons.lua` stub.
- Check on the aircraft model that the connector exists and the store sits correctly on it.
- Ground units and ships use no CLSIDs. They use `GT.WS`/`LN`/`PL`/`BR`: launchers are added with `add_launcher(...)` from a `GT_t.LN_t` template, or the station inherits a `GT_t.WS_t` template with `set_recursive_metatable(...)` (`dcs-surface-unit`).

## Warheads

- `predefined_warhead(name)` returns the shared entry of `warheads`, not a copy: before changing a value, make a deep copy (the `*_factors` arrays are shared too), or every weapon that uses it changes. Many missiles also have `warhead_air` (air detonation): set it to the copy too if that should change. An unknown name returns a warhead with almost no explosive (0.04 g), without an error. Names and values: `GET /db-warheads`. Fields: stub `WeaponWarhead`.
- The helpers (`simple_warhead`, ...) scale `power`: `expl_mass` is 0.4, 1, 1.7 or 3.5 times `power`, depending on the helper (plugin stub).
- Registered warheads: `bombs[i].warhead` for legacy bombs; `weapons_table.weapons.<family>.<name>.server.warhead` for declared weapons, e.g. `weapons_table.weapons.missiles.AGM_84H` (SLAM-ER, `AWP/cruise_missiles.lua`).
- Concrete targets are statics with the models `skladc` (`.Ammunition depot`), `ComCenter` (`.Command Center`) and `ukrytie` (`Shelter`). With a 0 ms fuze, a warhead does the same fixed damage to them as to any other static. With a function delay:

| Warhead | Result |
| --- | --- |
| Penetrator | depth-dependent bonus: GBU-31(V)3/B with FMU-152 at 25 ms destroys the depot and the command center; the `Shelter` peaks at 5 ms, and at 60 ms the bomb passes through its roof |
| GP (GBU-31(V)1/B, GBU-38), 5 ms or more | no damage to concrete targets; detonates against other targets |

- Strike test: `$OPSDCS_ROOT/Mods/tech/statics-test/Scripts/strike_test.lua` (SSE) runs parallel AI attack lanes against static or vehicle targets with fuze settings per pylon, and reports damage, kills and side damage per round.

## Fuzes

- The fuze decides arming and detonation, the warhead the damage. The blocks depend on the family: stock bombs have top-level `SAD`, `TDD` and/or `ED`; other presets are flat tables; missiles and rockets can have a scheme-specific `fuze`. Copy only the blocks a matching donor uses.
- `predefined_fuze(name)` returns the shared entry of `SchemeFuzeParameters`: do not change it. An unknown name returns `{}`, which is not a working fuze. Presets, their blocks and the GUI settings per weapon: `GET /db-fuzes`.
- `specialize_fuze_parameters(base, overrides)` returns a new table. Other base fields stay, but an overridden nested table is replaced, not merged: list all its members. Example: `specialize_fuze_parameters(predefined_fuze("Mk8x").TDD, {tdd_position = {1.86, 0, 0}})`; stock use: `AWP/JDAM.lua`, `common_bombs.lua`, `MOAB.lua`, `cluster_bombs.lua`.
- The fuze menu in the Mission Editor payload panel comes from `settings` of the selectable loadout; a rack's loadout needs its own. Use `Get_Fuze_GUISettings_Preset("<preset>")`, or `Get_Combined_GUISettings_Preset("<preset>")` for combined menus, e.g. `"MDRN_B_A_GPLD"` (Mk-82) and `"Paveway_II"` (`AWP/common_bombs.lua`, `paveway.lua`).
- JDAM tail-fuze delay in a mission's pylon `settings`:

| Key | Value |
| --- | --- |
| `NFP_PRESID` | `"MDRN_B_A_PGM_HTP"` for `{GBU-31V3B}`; `"MDRN_B_A_PGM_TWINWELL"` for `{GBU-31}` and `{GBU-38}`, plus `NFP_fuze_type_nose = "EMPTY_NOSE"` |
| `NFP_PRESVER` | `2` |
| `NFP_fuze_type_tail` | `"FMU152AB_LD"` |
| `["01_prfx_arm_delay_ctrl_FMU152AB_LD"]` | `4` |
| `["01_prfx_function_delay_ctrl_FMU152AB_LD"]` | delay in s |

- The GBU-31(V)3/B default FMU-143 (no `settings`) does the same damage as a 0 ms fuze.

## Sound

- `sounderName` is the key of a sounder profile (`AWP/common_bombs.lua`: `"Weapons/BetAB_500ShP"`), not an `.sdef` or wave file. `cluster_desc` sets `"Weapons/ClusterBomblets"` when the data has none. A `BR_250` copy (`bomb-common`) uses it; AIM-120 copies and the BM-13 rocket (`nurs-standard`) do not. Others are untested. Callbacks: `dcs-sound` "Weapon sounders".

## Where

- Type constants: `$DCS_GAME_ROOT/Scripts/Database/wsTypes.lua` and `generated_wstypes.lua`.
- Weapon helpers: `Scripts/Database/Weapons/weapon_utils.lua`. Warheads: `Scripts/Database/Weapons/warheads.lua`.
- `generated_wstypes.lua`, `weapon_utils.lua` and `warheads.lua` are inside `Scripts/Database.edce`: `dofile` loads them, but they cannot be read as files.

## Routing

- Plugin and registration: `dcs-plugin`. Aircraft descriptor: `dcs-aircraft`. Launchers, ground units, ships: `dcs-surface-unit`. Cockpit weapon systems: `dcs-device`. Weapon EDM and connectors: `dcs-edm`. Sounders: `dcs-sound`. Payloads in missions: `dcs-mission`. Live database: `dcs-opsdcs-api`.
