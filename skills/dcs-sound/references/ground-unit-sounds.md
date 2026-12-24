# Vehicle, Weapon Station And Infantry Sounds

DCS finds these sounders by the unit's type name (`GT.Name`). There is no `sounderName` field: put a script with that name in the right folder. All folders are under the mod's `Sounds/Sounders/GroundUnits/`. A unit can have two scripts: one for the unit itself and one for all its weapon stations.

The folder follows the unit's text attributes (`dcs-surface-unit`), not its Mission Editor category:

| Attributes | Unit script | Weapon script | Units with these folders |
| --- | --- | --- | --- |
| `"New infantry"` | `Infantry/` | `WeaponSystem/IFV/` | `InfantryDog`, `CH_USInfantry_M4` |
| `"New infantry"` and `"MANPADS"` | `Infantry/` | `WeaponSystem/SAM/` | `Soldier stinger`, `CH_USInfantry_FIM92` |
| `"Infantry"` without `"New infantry"` | `Unarmed/` | `WeaponSystem/IFV/` | `Soldier M4` |
| `"Tanks"`, also with `"IFV"` | `Tanks/` | `WeaponSystem/Tanks/` | `T-55`, `T-72B3`, `M1128 Stryker MGS` |
| `"APC"`, `"IFV"` | `IFV/` | `WeaponSystem/IFV/`, none if unarmed | `TPZ`, `BTR-82A`, `M1045 HMMWV TOW`; unarmed: `Hummer` |
| `"MLRS"` | `Artillery/` | `WeaponSystem/MLRS/` | `BM-13`, `Grad-URAL`, `Smerch`, `tt70-B8M1` |
| `"Artillery"`, also with `"SS_missile"` | `Artillery/` | `WeaponSystem/Howitzers/` | `M-109`, `2B11 mortar`, `T155_Firtina`, `Scud_B`, `hy_launcher` |
| `"Air Defence"` without `"MANPADS"` | `AirDefence/` | `WeaponSystem/SAM/`, also for guns and radars | `Tor 9A331`, `Vulcan`, `KS-19`, `Hawk sr`, `55G6 EWR` |
| `"Fortifications"` | `Unarmed/` | `WeaponSystem/Structures/` | `Bunker`, `house1arm` |
| Unarmed truck (`"Trucks"`) | `Unarmed/` | none | `ZIL-135` |
| Ship | none | `WeaponSystem/Navy/` | `PERRY` |

DCS adds some attributes itself (`"MLRS"` units also get `"Artillery"`). For other combinations, put a script that logs its own folder ([log text](../SKILL.md#sounders)) into every candidate folder and keep the one that loads. After renaming a unit, rename its scripts too: otherwise they no longer load, without an error. Values and events: `stubs/sounder.lua`.

## Vehicle engine and movement

There are two ways. **A unit script replaces `GT.snd.engine` and `GT.snd.move`** (ZIL-135 copy), even if it plays nothing. A weapon script is separate. For `starter` and `turn`, this is untested.

**`GT.snd`** (no script): `engine`, `move`, `starter` and `turn` are `.sdef` keys. Wheeled vehicles inherit them from `GT_t.generic_wheel_vehicle.snd`. `GndTech/TruckEngine` is `Sounds/sdef/GndTech/TruckEngine.sdef`, which names its wave under `Sounds/Effects/`. Curves and fields: `dcs-surface-unit`. Other examples: search for `GT\.snd\.` in `$DCS_GAME_ROOT/CoreMods/tech` and, if installed, the CH Military Asset Packs.

- `engine` plays while the vehicle drives and idles.
- `move` plays while it drives and fades out when it stops.
- `turn` plays while it turns. The pitch of engine and movement varies.

**Unit script:** it gets `EngineRPM`, `ThrottleState`, `GearNum`, `Velocity`, `SurfType` and other values, and can use the stock engine scripts. Example: `$DCS_GAME_ROOT/CoreMods/aircraft/ChinaAssetPack/Sounds/Sounders/GroundUnits/IFV/ZBD04A.lua` (stock `GroundUnits/Engines/IFV/BMP_engine.lua` and `GroundUnits/Engines/Environment.lua`).

## Weapon stations

The weapon script plays shots, reloading and turret movement of all stations. The stock `weapons.lua` receives the events and plays what you assign:

```lua
-- Sounds/Sounders/GroundUnits/WeaponSystem/MLRS/<GT.Name>.lua
dofile("Tools.lua")
dofile("GroundUnits/WeaponSystem/Tools/weapons.lua")
dofile("GroundUnits/WeaponSystem/Tools/AutoGunSounds.lua")
dofile("GroundUnits/WeaponSystem/Tools/CannonSounds.lua")
dofile("GroundUnits/WeaponSystem/Tools/MissileSounds.lua") -- stock sound sets such as GRAD_9M22U

my_weapons = weapons:new()
my_weapons:addTurret(1, "MyMod/Crank")                           -- GT.WS[1]
my_weapons:addLauncher(1, 1, GRAD_9M22U)                         -- GT.WS[1].LN[1], stock set
my_weapons:addLauncher(1, 2, {single_shot = "MyMod/Shot"})       -- GT.WS[1].LN[2], own set
```

- The sound set is a table of `.sdef` keys: `single_shot` for single shots, `cycle_shot` and `end_burst` for automatic guns, others for reloading, lock tones and distant sounds (stub).
- The traverse sound belongs to the weapon script, not to `GT.snd`. On a `genericMLRS` station, `addTurret` plays it when the azimuth moves, not when only the elevation moves (`BM-13`; no elevation sound was found).
- A sound that depends on movement stops when the movement ends, even if the wave is not finished.
- Examples: `$OPSDCS_ROOT/Mods/tech/bm-13/Sounds/Sounders/GroundUnits/WeaponSystem/MLRS/BM-13.lua` (own crank sound, stock launch); more sound sets in `$DCS_GAME_ROOT/CoreMods/aircraft/ChinaAssetPack/Sounds/Sounders` (search for `single_shot`, `cycle_shot`, `end_burst`).

## Infantry

- Steps: in the unit script, create a `ContextWorld` host and a source, update the host with `updateHost(host, params)` in `onUpdate(params)`, and play a one-shot in `onEvent_legsStep(surfType, stop, isRun)`. `isRun == 1` is a running step.
- Weapon: a weapon script with `addLauncher(wsIndex, launcherIndex, {single_shot = "<.sdef key>"})`, using the station and launcher of the unit's `GT.WS`.
- Example for both: `$OPSDCS_ROOT/Mods/tech/infantry-dog/Sounds/Sounders/GroundUnits/` (own `.sdef` and `.ogg` files).
- In `$USERPROFILE/Saved Games/DCS/Mods/tech/CH Military Asset Pack USA 1.5.0/Sounds/Sounders/GroundUnits/`: `Infantry/CH_USInfantry_M4.lua` and `US_infantry.lua` (steps, world host), `WeaponSystem/IFV/CH_USInfantry_M4.lua` (`single_shot`).
