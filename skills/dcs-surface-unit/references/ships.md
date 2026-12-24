# Ships

Unarmed, with damage areas and a helicopter pad: `$DCS_GAME_ROOT/CoreMods/tech/TechWeaponPack/Database/Navy/HandyWind.lua`. Missiles and guns: `LaCombattante2.lua` there; guns: `BDK-775.lua`. Large tanker: `Seawise_Giant.lua`.

- Template: `set_recursive_metatable(GT, GT_t.generic_ship)`. Ships have no chassis template: `life`, `mass`, sizes and speeds are top-level fields (stub `GTShipData`).
- `attribute`: `{wsType_Navy, wsType_Ship, <wsType_ArmedShip, wsType_CivilShip, ...>, WSTYPE_PLACEHOLDER, <attributes>}`. `GT.tags` is the Mission Editor group.
- River boats: `riverCraft = true` (VWV PBR MkII, Sampans, Vietnam Junk).
- Helicopter pad: `numParking`, `Helicopter_Num_`, `Landing_Point` and `Categories = {{name = "HelicopterCarrier"}}` (`HandyWind.lua`, VWV ATC-CCB).
- Weapon stations, launchers and radars: as on ground units (`../SKILL.md`). Without a connector in the model, use `pos` for the station and the muzzle.

## Damage areas

- Ship `GT.DM` entries have `area_name` and usually also `area_life` (maximum life of the area) and `area_arg`, some `area_fire`. `GT.life` is the life of the whole ship, not of an area.
- When the life of an area with `area_life` and `area_arg` changes, DCS sets the argument to `clamp(1 - current_area_life / area_life, 0, 1)`: 0 undamaged, 1 no life left.
- `area_name` is the name of a `COLLISION_SHELL` node in the collision model (the `collision_shell` EDM in the `.lods`, or the visual EDM). A hit on a shell changes only its own area's argument. A hit lowers the ship's life and the area's life independently.
  - A shell that no `GT.DM` entry names still lowers the ship's life, but changes no argument.
  - An area without a shell of that name never takes damage.
- Check in a mission: spawn the ship at sea with `coalition.addGroup(..., Group.Category.SHIP, ...)`, call `trigger.action.explosion(point, 1)` at the area, then read `Unit:getDrawArgumentValue(area_arg)` and `Unit:getLife()`.
- To add visible damage to a model: list its collision shells, the existing `GT.DM` entries and the arguments in use. Give each area its own argument and use that argument on its render region in the EDM; the collision shell does not do this (`dcs-edm`: render regions, damage materials, textures, mounts, ModelViewer).
- Replacing damage textures of an existing material: `dcs-livery`.
