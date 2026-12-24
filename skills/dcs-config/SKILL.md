---
name: dcs-config
description: |
  Load for DCS game and tool configuration: Saved Games Config/autoexec.cfg keys, options.lua, MonitorSetup and exported displays, View and snap views, input profiles, dbg_chart cockpit plots, the config Lua state, the Saved Games tree, install Config/ defaults, and the updater (update, repair, install modules, version and module IDs).
---

## Model

- Configuration is Lua that DCS runs at startup in the `config` state (`references/stubs/config.lua`). Install `Config/main.cfg` creates the Saved Games `Config/` folder and runs, in order:
  1. user options through `ConfigHelper`: Saved Games `Config/options.lua` over `MissionEditor/data/scripts/options.lua`
  2. `input`, `net`, `sound` setup and `Config/sound.lua`
  3. `Config/graphics.lua`, which becomes the metatable fallback of `options.graphics`
  4. `Config/terrain.lua`, which picks `Config/terrain/<visibRange>.lua` from `options.graphics.visibRange`
  5. `Config/main_autoexec.cfg`
  6. Saved Games `Config/<AUTOEXEC_NAME or autoexec.cfg>`
- User changes live in the Saved Games root (`-w <name>` selects `Saved Games/<name>/`, `dcs`): `Config/autoexec.cfg`, `Config/MonitorSetup/`, `Config/View/`, `Config/dbg_chart.lua`, `InputUserProfiles/`. Install `Config/` holds the defaults. Hand edits apply at the next DCS start; DCS itself writes files such as `SnapViews.lua` and `InputUserProfiles/` while running.
- The running `config` state answers `net.dostring_in("config", ...)` with `options`, `input`, `sound`, `ConfigHelper` and the autoexec globals.
- Install files are managed by `bin/DCS_updater.exe`; `autoupdate.cfg` holds the installed version and module IDs. Read `references/updater.md` to update, repair, add a module, compare versions, or list module IDs.
- Identifiers differ per system: updater module IDs (`autoupdate.cfg`, terrains `<MAP>_terrain`), install folder names, plugin IDs, runtime type names (first argument of `make_flyable`, `dcs-flyable`; with several `make_flyable` entries each first argument is a valid type variant) and livery and kneeboard folder names (`../dcs/references/module-names.md`). Livery targeting starts from the type name, then the module's livery folder naming.

## `autoexec.cfg`

Saved Games `Config/autoexec.cfg`, UTF-8 without BOM (`Config/graphics_readme.txt`); example: `examples/Config/autoexec.cfg`.

| Line | Effect |
| --- | --- |
| `log.set_output("dcs", "", log.ALL, log.FULL)` | every log level into `dcs.log` |
| `crash_report_mode = "silent"` | no crash dialog, so unattended restarts are not blocked; DCS uploads the crash report automatically. Any other value shows the crash dialog, where sending is optional |
| `net.allow_unsafe_api`, `net.allow_dostring_in` | `net.dostring_in` callers and targets (`dcs-lua`) |
| `input_localization_hints_on = true` | input localization hints (read by `Scripts/Input/Data.lua`) |
| `drawDebugGeometry = true` | EFM debug geometry, together with `ed_fm_enable_debug_info()` returning true (`dcs-fm`) |
| `options.graphics.<key> = ...` | graphics overrides over install `graphics.lua` |
| `show_debug_output_console = true` | debug output console; only in DCS debug builds, no effect in the release build |

## Monitors and exported displays

- `Config/MonitorSetup/*.lua` defines `name`, `Description`, `Viewports` (e.g. `Center`, `Left`, `Right` with `x`, `y`, `width`, `height`, `viewDx`, `viewDy`, `aspect`), exported displays such as `LEFT_MFCD`, and `UIMainView` / `GU_MAIN_VIEWPORT`; the global `screen`: `references/stubs/monitor-setup.lua`.
- Samples: install `Config/MonitorSetup/`, `examples/Config/MonitorSetup/` (`MFD Example.lua` exports ten displays to a second screen).

## Views

- View overrides go to Saved Games `Config/View/` (install `Config/View/readme.txt`); install `Config/View/Server.lua` holds default view helpers and legacy per-aircraft view data.
- Snap views per aircraft and player slot: Saved Games `Config/View/SnapViews.lua` over install `Config/View/SnapViewsDefault.lua`; layout: `examples/Config/View/SnapViews.lua`.

## Input

- `$DCS_GAME_ROOT/Scripts/Input/*.lua`: input event names, profile loading, default assignments. User bindings: Saved Games `InputUserProfiles/`. Action IDs: `dcs-lua` (Input action IDs).

## Cockpit parameter plot

- Saved Games `Config/dbg_chart.lua` with `is_enabled = true` and `mapped_params = {"PARAM", ...}` (up to 16) shows the stock `ccChart` scope plotting those cockpit parameters over time; optional `abscissa_limits`, `ordinata_limits`, `abscissa_grid_step`, `ordinata_grid_step`. Example: `examples/dbg_chart.lua`.
- Parameter names missing in the current aircraft plot nothing; with none present the chart does not appear.

## Saved Games tree

Besides `Scripts/`, `Mods/`, `Missions/`, `Config/`, `Liveries/`, `Kneeboard/` and `Logs/` (`dcs`, Locations):

| Entry | Content |
| --- | --- |
| `Data/` | user data tree used like install `Data/` (e.g. cargo mods) |
| `MissionEditor/`, `StaticTemplate/` | Mission Editor user state, static templates |
| `Tracks/`, `Movies/`, `ScreenShots/` | replays and captured output |
| `InputUserProfiles/`, `DTC/` | input profiles, data-cartridge files |
| `logbook.db`, `launcher.sqlite3`, `ImagesShop/` | SP logbook and campaign state, launcher state, shop artwork cache |
| `fxo/`, `metashaders2/` | shader caches |
| Module-named folders (e.g. `MiG-21Bis/`) | module-owned user data |

Folders next to `Saved Games/DCS/`: further roots for `-w` profiles (e.g. the dedicated server's `DCS.dcs_serverrelease/`) and module-specific data folders (e.g. `DCS_F14/`, `DCS_AJS37/`).

## Install `Config/` defaults

| File | Content |
| --- | --- |
| `main_autoexec.cfg` | preload and plugin-loading defaults: `main_dll_preload`, `bkg_load_plugins`, `bkg_load_signed_plugins`, `bkg_load_unsigned_plugins` |
| `graphics.lua` | default `options.graphics`: `VFSTexturePaths`, `ModelPaths`, `AnimationsPaths`, `LiveriesPath`, `Camera` presets |
| `sound.lua` | sound tables: cockpit-world gain and lowpass, ambient and spatial tuning |
| `Input/`, `View/`, `Effects/`, `World/` | input, camera/view, effects and world defaults |
| `ModelViewer_main.cfg`, `ModelViewer.lua` | ModelViewer's own profile: graphics defaults, then its Saved Games `Config/autoexec.cfg` and optional `Config/ModelViewer.cfg` |
| `ModelViewer/autoexec.lua`, `edm_tool/autoexec.lua` | model, texture, livery and animation mounts for ModelViewer and the EDM tool (`dcs-edm`) |

Option helpers in `$DCS_GAME_ROOT/Scripts/`: `ConfigHelper.lua` (Saved Games vs install path), `optionsEditor.lua` (option read/write), `UserFiles.lua` (mission, track, campaign, movie and preset paths).

## Routing

- Dedicated server settings and integrity check: `dcs-server`. Mission desanitization: `dcs-sse`. ModelViewer and EDM: `dcs-edm`. FM debug geometry: `dcs-fm`. Debugger setup: `../dcs-lua/references/debugging.md`.
