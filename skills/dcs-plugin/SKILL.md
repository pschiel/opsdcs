---
name: dcs-plugin
description: |
  Load for DCS plugin mods and their entry.lua: declare_plugin/plugin_done, plugin id and type-name naming, declare_plugin properties (binaries, InputProfiles, Options), VFS mounts, wsType and WSTYPE_PLACEHOLDER, input profiles, Special Options, resource-only sound mods, and debugging the plugin environment.
---

## Model

- A plugin is a folder under `Saved Games/DCS/Mods/<category>/` whose `entry.lua` DCS runs once at startup in the plugin environment (`references/stubs/plugin.lua`). Categories: `aircraft` (aircraft and flyables), `tech` (default for other plugins; gets Mission Editor support), `resource` (stock category for implicitly discovered sound mods), `Services/<name>` (an integration's own convention: follow its installer). Official modules under install `Mods/` are references.
- `entry.lua` is `declare_plugin(id, props)`, then registration calls, then `plugin_done()`. Every call in between adds to that declaration; `plugin_done()` submits it and clears the current declaration, so it comes last.
- In between, in order: VFS mounts (`mount_vfs_*`), content (`add_aircraft`, `add_surface_unit`, `declare_weapon`, `declare_loadout`, `declare_sensor`), the player layer (`make_flyable`), overlays (`add_plugin_systems`).
- `entry.lua` and the descriptor Lua it loads are startup state (reload: `dcs`). `make_flyable` hands the cockpit to a separate cockpit environment rooted at `device_init.lua` (`dcs-flyable`); the split in practice: install `Mods/aircraft/F-16C/entry.lua` and `Cockpit/Scripts/device_init.lua`, `$OPSDCS_ROOT/Mods/aircraft/debug-mod/entry.lua`.
- Plaintext install `Scripts/` does not define the registration helpers (`declare_plugin`, `make_flyable`, `add_aircraft`, `declare_weapon`, `add_surface_unit`, `add_plugin_systems`, ...): the references are official `Mods/`, `CoreMods/` and Saved Games mods, and packed database sources such as `Scripts/Database.edce`.

## Ids and naming

Official modules and the repo mods follow this scheme:

- Plugin id (`declare_plugin` first argument): `"<Title> by <developer>"`, e.g. `"F-14B by Heatblur Simulations"`, `"Debug Mod by ops"`. `make_flyable` FM `[1]` names it, and missions list it in `requiredModules` as `["<plugin id>"] = "<plugin id>"`; renaming a plugin breaks both.
- Type name (`add_aircraft` `Name`, `GT.Name`): the designation in mixed case, parts joined by `-` or `_`, e.g. `F-16C_50`, `SpitfireLFMkIX`, `FlyingCarpet`; variants and sub-types append `-<suffix>` (`P-47D-30bl1`, `DebugMod-XRay`, `DebugMod-SFM`). Mission units store it as `type`.
- Keys that follow the type name: `InputProfiles` key and `input_profile_entry` (user bindings in `Saved Games/DCS/Config/Input/<key>/`), `Liveries/<type name or livery_entry>/`.

## `declare_plugin` properties

- `binaries = {...}` declares the module's native DLL keys for DCS-managed loading, normally from the plugin's `bin/`. `make_flyable` FM `[1]` names the provider plugin id and `[2]` a binary/selector key (`dcs-fm`). A Lua C module loaded through `require`, `package.cpath` or `package.loadlib` is separate from `binaries` (`dcs-lua`, `dcs-cpp`).
- `InputProfiles`: keys are aircraft type names (overlays: `dcs-plugin-system`); profile selection, shared folders and `name.lua` identity: stub `InputProfiles`.
- `Options` registers Special Options: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/entry.lua` registers `{ name, nameId, dir = "Options" }`; `Options/optionsDb.lua` defines the checkbox, `options.dlg` displays it, and cockpit Lua reads it with `get_plugin_option_value("DebugMod", "debugParams", "local")` (`Cockpit/Scripts/Systems/Lua_Dump.lua`).

## VFS mounts

- Mount paths are normally built from `current_mod_path`:
  - `mount_vfs_model_path(...)`: EDM/model search path
  - `mount_vfs_texture_path(...)`: texture directory, or a texture `.zip` directly
  - `mount_vfs_liveries_path(...)`: bundled livery root
  - `mount_vfs_animations_path(...)`: animation resources
- Official modules pass directories to model, livery and animation mounts and often a `.zip` to texture mounts. Each category is its own search path; directory layout and names: the asset-owning skill (`dcs-edm`, `dcs-livery`). ModelViewer has its own mounts (`dcs-edm`).

## Content ids (`wsType`)

- `wsType` is the four-level classification `{Level1, Level2, Level3, Level4}`: domain (`wsType_Air`, `wsType_Ground`, `wsType_Navy`, `wsType_Weapon`), subcategory (`wsType_Airplane`, `wsType_SAM`, `wsType_Missile`, `wsType_Ship`), role/family (`wsType_Fighter`, `wsType_Radar`, `wsType_AA_Missile`), concrete type. Constants: `$DCS_GAME_ROOT/Scripts/Database/wsTypes.lua`.
- Fields: unit `attribute`, weapon `wsTypeOfWeapon`, `WorldID`, `shape_table_data.index`. `WSTYPE_PLACEHOLDER` as Level4 and as `WorldID` / `shape_table_data.index` lets DCS assign the ID at registration; a fixed value only where a concrete existing ID is required.

## Input profiles

- `Input/<profile>/keyboard/default.lua` and `joystick/default.lua` inherit bindings with `external_profile(...)`: `common_*_binding.lua` supplies common commands (default), `base_*_binding.lua` adds FC3 commands (only if the EFM or a device reads them). `common_joystick_binding.lua` has no flight-control axes: declare them in the module profile. Globals (`external_profile`, `join`, `defaultDeviceAssignmentFor`, ...): `references/stubs/input-profile.lua`.
- Input profile files run in their own environment, where the `iCommand…` constants are defined. A helper file loaded with `dofile` runs in the global environment and sees them as `nil`. Every command then gets the same ID, and DCS logs `key command[…] has different name from command[…]` and merges them. Load shared command lists with `local f = assert(loadfile(path)); setfenv(f, getfenv(1)); f()`. DCS also merges two entries that send the same command; give them one entry with several `combos`. Example: `$OPSDCS_ROOT/Mods/aircraft/skycrane/Input/S-64E/`.
- Keyboard combos shared with other commands, and free RCtrl/RAlt/RShift combos: `scripts/check_keyboard_conflicts.py`.

## Resource-only plugins

- `declare_plugin(...)` and `plugin_done()` alone make a plugin whose `Sounds/` overrides stock sounds. References: install `Doc/Sounds/SoundModExample/` (`dcs-sound`), `examples/resource-mod-example/` (`Mods/resource`, replaces stock sounds through `.sdef` and `Effects`), `examples/no-swing-messages/` (tech mod silencing two External Cargo speech messages).

## Debugging the plugin environment

- All `entry.lua` files share the loader globals; earlier mods add or overwrite names. Check a dumped global's source before treating it as a DCS API. Dump: `dump("plugin", _G)` in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/entry.lua` (`Cockpit/Scripts/Common/debug_dump.lua`).
- `print(...)` writes DEBUG-level Scripting lines (visible with DEBUG/FULL logging); without DEBUG logging a deliberate `dofile(<message>)` failure puts one message into the error log.
- Aircraft gun mounts keep their methods in metatables, and `entry.lua` has no `getmetatable`: a deep copy of a descriptor (e.g. for test variants) drops them, `db_scan` fails with `get_mass` (a nil value), and DCS exits at startup. Copy the top level shallowly and deep-copy only the subtables the variant changes.

## Where

- Plugin environment stub `references/stubs/plugin.lua` also defines the `LOOK_*`, `MODULATION_*`, `CAT_*` and task-ID constants.
- Schema stubs: `../dcs-aircraft/references/stubs/aircraft*.lua`, `../dcs-surface-unit/references/stubs/gt.lua`, `../dcs-fm/references/stubs/fm.lua`, `../dcs-suspension/references/stubs/suspension.lua`, `../dcs-weapons/references/stubs/weapons.lua`; cockpit: `../dcs-device/references/stubs/device.lua`, `../dcs-indicator/references/stubs/indicator.lua`.

## Routing

- Aircraft descriptor: `dcs-aircraft`; player layer: `dcs-flyable`; FM: `dcs-fm`. Ground units, ships, statics, cargo: `dcs-surface-unit`. Weapons, loadouts and the packed database includes: `dcs-weapons`. Overlays: `dcs-plugin-system`. Sound mods: `dcs-sound`. Models and ModelViewer: `dcs-edm`. Liveries: `dcs-livery`. Lua in `entry.lua`: `dcs-lua`. Native DLLs: `dcs-cpp`.
