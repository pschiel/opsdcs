---
name: dcs-surface-unit
description: |
  Load to add or change ground vehicles, infantry, guns, SAM launchers and radars, ships, static objects, heliports or sling-load cargo in a DCS mod (add_surface_unit): GT descriptors and GT_t templates, weapon stations and launchers, SAM sites (radar, command post and launcher dependencies), Combined Arms control, animation arguments, damage areas and armour, Mission Editor categories. Has the GT stub, a start-from table per unit kind, the launcher types, and references for infantry, ships and cargo.
---

# Skill: dcs-surface-unit

## Model

- `add_surface_unit(descriptor)` in a plugin's `entry.lua` registers one unit type: a ground unit (vehicle, gun, radar, infantry), a ship or a static object. Missions place it by its `Name`.
- The descriptor is a Lua table, one of two kinds:
  - **Ground units and ships** use a table called `GT`. It takes its defaults from a shared template in `GT_t` (`GT_t.generic_wheel_vehicle`, `GT_t.generic_ship`, ...), so the file sets only what is different. Ground units also use a chassis template (`GT_t.CH_t`) for movement and size.
  - **Structures, heliports and cargo** use a plain table without a template. It names the model (`ShapeName`) and also registers it (`shape_table_data`).
- A `GT` unit has these parts:

| Part | Defines |
| --- | --- |
| `GT.Name`, `attribute`, `category`, `tags` | what the unit is, and where the Mission Editor lists it |
| `GT.visual` | intact and destroyed model |
| `GT.chassis` | movement, size, life and armour of a ground unit; ships have these fields directly in `GT` |
| `GT.sensor` | how far and from where the unit detects targets |
| `GT.WS` | weapons and radars |
| `GT.animation_arguments`, `GT.snd`, `GT.DM` | moving model parts, sounds, damage areas |

- **Weapons:** every part that aims by itself, such as a turret, is a station in `GT.WS`. A station has one or more launchers (`LN`): guns or missile launchers. A launcher has its ammunition (`PL`) and its barrels or rails (`BR`). Example, a tank:

| Table | In the tank |
| --- | --- |
| `GT.WS[1]` | turret: position, aiming limits, speed |
| `GT.WS[1].LN[1]` | main gun in the turret: type, range, reaction time |
| `GT.WS[1].LN[1].PL[1]` | ammunition of the main gun: shell, number of rounds, reload time |
| `GT.WS[1].LN[1].BR[1]` | barrel of the main gun: muzzle, recoil |
| `GT.WS[1].LN[2]` | machine gun in the same turret |
| `GT.WS[2]` | machine gun with its own mount on the roof; `base = 1` attaches it to station 1, the turret |

- **Radars:** a tracking radar is a station too, its `LN` has `type = 102` and no ammunition. A search radar uses fields directly in `GT.WS`; some units also have search stations (`type = 101`). A SAM launcher names the radar station it needs in `depends_on_unit`, on its own unit or on another unit of the group. DCS assigns the targets and checks this link; no Lua code passes targets from the radar to the launcher.
- **The model (EDM)** has the geometry that the descriptor refers to by name or number: connectors (turret pivot, muzzle), draw arguments (aiming, wheels, alert state) and collision shells (hits, damage areas). How to build them: `dcs-edm`.
- The AI operates the unit. A Combined Arms sight on a station also lets a player control it.
- Load order in `entry.lua`: model mounts, own weapons (`declare_weapon`, `dcs-weapons`), units, `plugin_done()` (`dcs-plugin`). Changes need a DCS restart. Surface units use no aircraft CLSIDs.
- Fields: `references/stubs/gt.lua`. Functions: `../dcs-plugin/references/stubs/plugin.lua`. Loaded values: opsdcs-api `GET /db-gtt` (templates) and `GET /db-units` (registered units).

## Start from

Copy the closest example and change it. `TechWeaponPack` = `$DCS_GAME_ROOT/CoreMods/tech/TechWeaponPack`.

| Unit | Templates | Example |
| --- | --- | --- |
| Truck, unarmed vehicle | `generic_wheel_vehicle`, `CH_t.<similar vehicle>` | `TechWeaponPack/Database/vehicles/Unarmed/ZIL-135.lua` |
| Rocket artillery (MLRS) | `generic_wheel_vehicle`, `CH_t.<similar vehicle>` | `$OPSDCS_ROOT/Mods/tech/bm-13/Database/bm_13.lua` |
| Tracked vehicle, IFV, tank | `generic_track_vehicle`, `generic_wheel_IFV`, `generic_track_IFV`, `generic_tank` | `TechWeaponPack/Database/vehicles/` (`IFV`, `Tanks`) |
| Static gun, Combined Arms control | `generic_stationary`, `CH_t.STATIC` | `$OPSDCS_ROOT/Mods/tech/gunnery-stand/Database/gunnery_stand.lua` |
| SAM with its radars on one unit, static | `generic_stationary`, `CH_t.STATIC` | `$OPSDCS_ROOT/Mods/tech/missile-stand/Database/missile_stand.lua` |
| The same on a vehicle (Tor M2) | `generic_track_IFV`, own `CH_t` entry | `$DCS_GAME_ROOT/CoreMods/tech/Currenthill Assets Pack/Database/Vehicles/CHAP_TorM2.lua` |
| SAM site of several units | `generic_stationary`, `CH_t.STATIC` | NASAMS in `TechWeaponPack/Database/vehicles/SAM/`: `Radar/NASAMS_SR.lua`, `NASAMS_CP.lua`, `NASAMS_LN_B.lua` |
| AAA fire director with radar | `generic_stationary`, `CH_t.STATIC` | `TechWeaponPack/Database/vehicles/AirDefence/SON-9.lua` |
| Infantry | `generic_human`, `CH_t.HUMAN`, `CH_t.HUMAN_ANIMATION` | `$OPSDCS_ROOT/Mods/tech/infantry-dog/Database/infantry_dog.lua`; read `references/infantry.md` |
| Ship | `generic_ship` | `TechWeaponPack/Database/Navy/HandyWind.lua` (unarmed), `LaCombattante2.lua` (armed); read `references/ships.md` |
| Structure (land, water), heliport | none | `$OPSDCS_ROOT/Mods/tech/statics-test/platforms.lua`; stock: `TechWeaponPack/Database/db_ground_objects.lua` |
| Hard target: bunker statics, shelter as unarmed ground unit | none; `generic_stationary`, `CH_t.STATIC` | `$OPSDCS_ROOT/Mods/tech/statics-test/bunkers.lua` |
| Sling-load cargo | none | `$OPSDCS_ROOT/Mods/tech/sling-cargo/Database/Cargo/cargo_test.lua`; read `references/cargo.md` |

Stock and CH `GT` files only fill `GT`. Their wrapper (`TechWeaponPack/Database/db_units_cars.lua`, `db_units_ships.lua`) loads the file, sets `GT.shape_table_data` (intact and destroyed model) and calls `add_surface_unit(GT)`. Do both in your mod when you copy such a file.

Use the `generic_*` template of a comparable unit; they are not interchangeable. More examples: [Community packs](#community-packs).

## Templates

Start of every `GT` unit (ships without the chassis line):

```lua
GT = {}
GT_t.ws = 0                                              -- reset the station counter for every unit
set_recursive_metatable(GT, GT_t.generic_wheel_vehicle)
set_recursive_metatable(GT.chassis, GT_t.CH_t.CCKW_353)
-- overrides, then add_surface_unit(GT)
```

- `set_recursive_metatable(t, template)` gives `t` its own empty subtable for every subtable of the template, and reads missing values from the template. Changing `GT.visual.shape` or `ln.PL[1].shell_name` does not change the template.
- Assigning a new table drops what it inherited: `GT.visual = {}` loses the template's `visual` values, `ln.BR = {...}` replaces all barrels. `ln.BR[1] = {...}` replaces only the first one; inherited others stay.
- Assigning `nil` does not remove an inherited value: reading the field returns the template's value again.
- The table must exist before it inherits: `GT.sensor = {}`, `GT.WS = {}` (once per unit) and `GT.WS[ws] = {}` come before their `set_recursive_metatable(...)`.
- `pairs()` and `#` do not see inherited values, also in the GUI's `db.Units` (`animation.walk` looks empty there). Read a field by name, read the template, or follow `getmetatable(t).__index`.
- `GT_t.inc_ws()` returns the next station index. `add_launcher(ws, template)` adds a launcher that inherits from the template to `ws.LN` and returns it for changes.

## Identity and Mission Editor

| Mission Editor family | Descriptor |
| --- | --- |
| Ground units (`Cars.Car`) | `GT` with a ground `attribute`; `category` `"Air Defence"`, `"Armor"`, `"Artillery"`, `"Fortification"`, `"Infantry"`, `"MissilesSS"`, `"Unarmed"`; trains `"Locomotive"`, `"Carriage"` |
| Ships (`Ships.Ship`) | `GT` with a navy `attribute`; group in `tags` |
| Structures (`Fortifications.Fortification`), Heliports, Cargos | plain table; `category` `"Fortification"`, `"Heliport"`, `"Cargo"` |

- `attribute` = four `wsType` levels, then text attributes (`dcs-plugin`). Level4 is normally `WSTYPE_PLACEHOLDER`.

| Unit | First levels |
| --- | --- |
| Vehicle, artillery, infantry | `wsType_Ground, wsType_Tank, ...` |
| Air defence | `wsType_Ground, wsType_SAM, ...` |
| Ship | `wsType_Navy, wsType_Ship, ...` |
| Structure | `wsType_Static, wsType_Standing` |

- The text attributes (`"SAM SR"`, `"AA_missile"`, `"Trucks"`) classify the unit: copy them from a comparable unit. Named levels of the stock SAM units, for cockpit threat tables: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/wsTypes_SAM.lua`.
- `tags = {"<category>", "<subcategory>"}`, e.g. `{"Air Defence", "SAM SHORAD"}`, `{"Artillery", "MRL"}`, `{"Armor", "IFV"}`. Without `tags`, `category` is used. Both only sort the list: they add no weapons or sensors.
- A ground unit of category Fortification is not a Structure, which is a static. Under Static Objects, the ground vehicle category places an existing vehicle type without its normal route.
- Without `GT.Countries`, every country in `db.Countries` gets the unit; `GT.Countries = {"USA", ...}` limits it.
- `GT.DetectionRange`, `GT.ThreatRangeMin` and `GT.ThreatRange` are Mission Editor rings. They set neither the sensor nor the launcher range.
- `shape_table_data` of a plain table: `file`, `username`, `life`, `desrt`, `classname`, `positioning` (used: `BYNORMAL`, `ONLYHEIGTH`, `BY_XZ`, `ADD_HEIGTH`, `NO`, `YES`). On water also set `SeaObject` and `isPutToWater`. `GT` files from stock or CH: [Start from](#start-from).

## Model and chassis

- `GT.visual.shape` and `shape_dstr` are the names of the intact and destroyed EDM or `.lods` in a mounted folder. Stock models work by name without a mount.
- Vehicles: take `GT_t.CH_t.<similar vehicle>`, then set your own mass, `length`, `width`, `max_road_velocity`, `engine_power` and wheel radius `r_max`. Ground contact: the `X/Y/Z_gear_1` and `_2` positions, or `wheelPosts`. Example: `bm_13.lua`.
- Infantry and ships: `references/infantry.md`, `references/ships.md`.

## Model arguments

- `GT.animation_arguments` names the draw arguments that DCS moves: alert state, wheels, tracks, body sway, radar antenna, lights. Template values: stub; -1 = off.
- `animation_arguments.alarm_state` (visible parts of the unit) and `GT.WS[ws].animation_alarm_state` (time until the station is ready) need different arguments. Check the default and red alert states on the running unit.
- Deployment in several steps (legs, then radar mast): `alarm_state_sequence` (`NASAMS_SR.lua`).
- A static is drawn with all arguments at 0, and livery `custom_args` do not change that. For moving parts, register the model as an unarmed ground unit (`bunkers.lua`: shelter door).

## Detection

- `GT.sensor`: what the unit itself detects (ranges, altitudes, viewpoint `height` or `pos`). Eyesight: `set_recursive_metatable(GT.sensor, GT_t.SN_visual)`. Without `sensor`, DCS uses `airFindDist`.
- `GT.WS.maxTargetDetectionRange`: how far the weapon stations look for targets.
- `GT.Sensors = {RADAR = "<name>", OPTIC = {...}}` names registered sensors (`declare_sensor`, `GET /db-sensors`).
- Search radar: `GT.WS.radar_type`, `searchRadarFrequencies`, `searchRadarMaxElevation`. `radar_type` is the kind of radar in radar warnings (`wsRadar*`). It is not `LN.type`, although both use numbers such as 102.

## Weapon stations

| Table | Fields |
| --- | --- |
| `GT.WS[n]` station | pivot, aiming limits, slew rates, servo (PID) settings, aiming arguments, sight, sensor |
| `LN[m]` launcher | role (`type`), ranges, target altitudes, reaction time, required radar |
| `PL[p]` ammunition | declared weapon or shell, number of rounds, magazines, reload and shot times |
| `BR[b]` barrel, rail | muzzle or missile connector, recoil |

Adding a machine gun (not a complete unit: take the missing fields from a comparable one):

```lua
GT.WS = {}                 -- once per unit, before its first station
local ws = GT_t.inc_ws()   -- next free station index
GT.WS[ws] = {
  center = "CENTER_TOWER", -- connector in the model: the pivot
  angles = {{math.rad(180), math.rad(-180), math.rad(-10), math.rad(45)}}, -- left, right, down, up
  drawArgument1 = 0,       -- model argument for azimuth
  drawArgument2 = 1,       -- model argument for elevation
}
local ln = add_launcher(GT.WS[ws], GT_t.LN_t.machinegun_12_7_M2) -- stock gun with its ammunition
ln.BR[1].connector_name = "POINT_GUN" -- connector in the model: the muzzle
```

- Tank guns, machine guns, artillery, ATGMs, SAMs, AAA, naval guns and CIWS all use this structure.
- Copy a similar `GT_t.LN_t` launcher, or a complete station (`GT.WS[ws] = {}`, then `set_recursive_metatable(GT.WS[ws], GT_t.WS_t.<station>)`), before you change its geometry, ammunition, sensor or ranges. Which fields are needed depends on the launcher family.
- Ammunition is declared first (`dcs-weapons`). Missile or rocket: `PL.type_ammunition = <weapon>.wsTypeOfWeapon`, or a name: `"weapons.missiles.<name>"`, `"weapons.nurs.<name>"`. Shell: `PL.shell_name = {"<name>"}`.
- Stock templates also work on your own model with your own `BR` connectors: `LN_t.stinger` (IR SAM), `LN_t.TOW` (ATGM), `WS_t.CHAP_ATACMS_M48` (artillery missile, task `FireAtPoint`).
- Positions: connectors (`center`, `pointer`, `BR.connector_name`), or `pos = {forward, up, right}` in metres if the model has none.
- MLRS (`bm_13.lua`): one `BR` entry with its own connector per tube, the connectors as children of the moving rack in the EDM. `PL[1].ammo_capacity` = number of tubes, `PL[1].shot_delay` = time between rockets.

### Launcher types

`LN.type` is the role of a launcher or radar:

| `type` | Role |
| --- | --- |
| 1 | anti-ship missile |
| 2 | direct-fire heavy gun (tanks) |
| 3 | AA autocannon, CIWS |
| 4 | SAM |
| 6 | howitzer, mortar, naval gun against surface targets |
| 8 | guided surface-to-surface: cruise and ballistic missiles, guided rockets and shells |
| 9 | machine gun, mainly against infantry and unarmoured targets |
| 10 | AA machine gun |
| 11 | heavy AA gun, also fires at surface targets |
| 12 | IFV autocannon |
| 32 | torpedo |
| 33 | ATGM |
| 34 | unguided rocket artillery |
| 35 | RPG |
| 100 | command post, optical tracker (Buk and S-300 command posts, Rapier optical tracker) |
| 101 | search radar station |
| 102 | tracking radar; also the NASAMS command post |
| 103 | radar for guns and surface targets (SON-9, gun radars of ships, Silkworm) |
| 110 | searchlight |

- Some units use 100 or 103 as a placeholder station without a weapon.
- The same gun can have one launcher per role, e.g. a naval gun with type 6 for surface and type 11 for air targets.

## SAM sites

A SAM needs a launcher. `depends_on_unit` and `requiredUnits` say which radars and command post must also be there. They can all be on one unit (`missile_stand.lua`) or on several units of one group (NASAMS).

| Part | In the descriptor |
| --- | --- |
| Launcher | station with `type = 4` |
| Tracking radar | station with `type = 102`; `max_number_of_missiles_channels` limits what one station handles at once |
| Search radar | search fields in `GT.WS` ([Detection](#detection)). If another unit names it in `depends_on_unit`, it also needs a station with `type = 101` (NASAMS has 10) |
| Command post | station with `type = 100`; NASAMS: 102, it is also the tracking station |

`LN.depends_on_unit` names the stations that a launcher, radar or command post needs, as `{"<unit type>", <station index>}`:

```lua
ln.depends_on_unit = {{{"self", 1}}}                       -- station 1 of this unit
ln.depends_on_unit = {{{"MY_TR", 1}}}                      -- station 1 of a MY_TR in the same group
ln.depends_on_unit = {{{"MY_TR", 1}}, {{"MY_TR2", 1}}}     -- outer list: one of them is enough
ln.depends_on_unit = {{{"MY_TR", 1}, {"MY_TR2", 1}}}       -- inner list: all of them
ln.depends_on_unit = {{{"MY_TR", 1}}, {{"none"}}}          -- also fires without MY_TR (AAA, MLRS fire control)
```

- The unit type is the other unit's `GT.Name`; `"self"` is the same unit. Both units must be in the same group: with the radar in another group, the launcher does not fire.
- The station index is the `n` of the other unit's `GT.WS[n]`. **If the unit has no such station, DCS crashes in the mission.** Example: `{"MY_TR", 2}` when `MY_TR` only has `GT.WS[1]` (`Weapons.dll`, `wWeaponSystem::check_suitable_trk`).
- AAA with a fire director (`SON-9.lua`): the director unit has a radar station (`type = 103`) and one director station per gun type. A director station inherits the gun's `GT_t.LN_t` launcher, has `aiming_director = true` and depends on the radar station. The gun names its own director station: KS-19 `{"SON_9", 2}`, S-60 `{"SON_9", 3}`. Some stock units leave the index out (`{"Patriot str"}`). Ship radars on the same unit: MK95 trackers of `USS_CVN_75`.
- Without `depends_on_unit`, a launcher with the command-guided missile of `missile-stand` also fires without a radar unit. Other missiles can need a radar.
- Every link of a chain must be there. With launcher, tracking radar, command post and search radar each naming the next one, the launcher does not fire when the command post or the search radar is missing. Without a command post in the chain, launcher, tracking radar and search radar are enough.
- Stock chains, each unit names the next one: S-300 launcher, tracking radar, command post, search radar; NASAMS launcher, command post, search radar.
- `GT.WS.requiredUnits = {{"MY_CP", 500, GT_t.REQUIRED_UNIT.NEED_PRESENT}}`: a launcher with this fires only with a `MY_CP` in the same group within 500 m. Stock radars and launchers use `NEED_AI_ON` for their command post or generator.
- `GT.WS.isDetector = true`: many stock search radars have it (NASAMS, 19J6, P-14, S-300). With it, the Rapier optical tracker finds targets with its own sensors although it depends on another unit.

## Combined Arms

- A station with `cockpit = {"genericAAA", {0, 0, 0}, open = true}` makes the unit player-controllable. The sight scripts are in `$DCS_GAME_ROOT/Mods/tech/CombinedArms/Cockpit/`: `genericAAA`, `genericTank`, `genericHowitzer`, `genericMLRS`, `genericMissile`, `IronSight/IronSight` and sights of real vehicles.
- The gunner's camera is at the `GT.WS[ws].pointer` connector, rounds leave from `LN.BR[].connector_name`. With both on the barrel axis, the sight line is the line of fire.
- A `type = 11` launcher without a fire director (`depends_on_unit`) crashes DCS on manual fire. On a player-controllable station use `type = 2`.
- Example: `gunnery-stand` (`Database/gunnery_stand.lua`, model `Shapes/Sources/build_gunnery_stand.py`, tools in `Scripts/`). Taking control in a mission: `../dcs-opsdcs-api/references/extended-operations.md`.

## Damage

- Ground units: `chassis.life`, `chassis.armour_thickness` (m), `armour_scheme` (factors by angle, from the template) and `GT.DM` areas with `area_name` and `armour = {width = <m>}`.
- Ships: `GT.life` is the life of the whole ship. `GT.DM` areas have their own life and move a damage argument: `references/ships.md`. Structures: `Life`.
- `GT.visual.shape_dstr` is the destroyed model, not a damage stage.
- Ground units take damage through their armour, statics do not. For a ground unit with `chassis.life = 8000`, a GBU-31(V)3/B does about 7.5 times the damage it does to a static when `armour_thickness` is not set, and the same damage with `armour_thickness = 0.5`. A fuze delay gives no concrete bonus on a ground unit. Warheads and concrete targets: `dcs-weapons`.

## Sound

- `GT.snd` has the sound (`.sdef`) keys (`engine`, `move`, `starter`, `turn`, `radarRotation`) and the curves `engine_pitch`, `engine_vol_a`, `engine_vol_v`, `move_pitch` and `move_vol` as lists of point pairs. The input units of the curves are unknown: read the template's curves before you change them.
- `generic_wheel_vehicle` sets `GndTech/TruckEngine`, `GndTech/TruckMove`, `GndTech/TruckStarter` and `GndTech/TruckTurn`. Setting only `engine` and `move` keeps the inherited `starter` and `turn`. A unit sounder script (not the weapon script) replaces `engine` and `move`. `.sdef` files, playback, unit and weapon sounders: `dcs-sound`.

## Community packs

CH and VWV packs are optional references. Install: `../dcs/references/setup-dcs-skills.md`. They are in `$USERPROFILE/Saved Games/DCS/Mods/tech/` or `Mods/tech_disabled/` (only a source: DCS does not load it). Find the packs, then search their `Database/` folder, or the pack root if the layout changed:

```text
rg --files "$USERPROFILE/Saved Games/DCS/Mods/tech" -g entry.lua | rg -i 'CH Military Asset Pack|VWV'   # also for tech_disabled
rg -ni -g '*.lua' 'TYPE_OR_FEATURE' "<pack>/Database"
```

| Reference | Pack | Search for |
| --- | --- | --- |
| Search and tracking radar, launcher, missile | CH China | `HQ.?22\|JSG100\|H200\|declare_sensor\|depends_on_unit` |
| Armed river boat, gun stations, damage | VWV PBR MkII | `PBR_MKII\|riverCraft\|generic_ship\|GT\.DM` |
| Boat with gun and torpedo stations | VWV P4 Torpedo Boat | `\bP4\b\|ship_Torpedo\|add_surface_unit` |
| Armed river craft, helicopter deck | VWV ATC-CCB | `ATC\|CCB\|riverCraft\|Helicopter_Num_` |
| Simple civilian boats | VWV Sampans, Vietnam Junk | `sampan\|junk\|generic_ship` |
| Structures, armed guard tower | VWV buildings | `guard.?tower\|generic_stationary\|vwv_ak47\|Fortification` |
| Armed stationary defense, registration wrapper | VWV Vietnam Assets Pack | `mg.?nest\|generic_stationary\|Fortification\|add_surface_unit` |
| Ship sensor, tracker and SAM | VWV Oklahoma City | `Talos\|depends_on_unit\|declare_sensor` |

(`\|` is `|` in the search pattern.) If a name has changed, search for role fields (`riverCraft`, `declare_sensor`, `depends_on_unit`, `GT.WS`, `GT.category`). From a hit, narrow down with its `GT.Name` or weapon name, and follow `entry.lua` and the pack's wrapper to the registration and load order.

## Routing

- Plugin, mounts, `wsType`: `dcs-plugin`. Weapons, missiles, shells, warheads, fuzes: `dcs-weapons`. Models, connectors, arguments, collision shells: `dcs-edm`. Liveries: `dcs-livery`. Sounds: `dcs-sound`. Spawning, tasks and groups in missions: `dcs-sse`, `dcs-mission`. Live database and Combined Arms control: `dcs-opsdcs-api`.
