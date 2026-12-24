---
name: dcs-lua
description: |
  Load for any DCS Lua code, in any environment: which globals exist where (per-environment stubs for SSE, GUI/hooks, Export, plugin entry.lua, cockpit), net.dostring_in bridges between states, require/package and sanitization, dofile and path roots, input action IDs, and redumping stubs from a live environment.
---

## Model

- Each DCS Lua environment has its own globals, `require`/`package` setup, lifecycle and reload rule. An aircraft's cockpit scripts run in several Lua states (`dcs-cockpit` "Model"). Code that works in one environment can fail in another.
- The environment's stub is the source of truth for its globals, including basic helpers (`pcall`, `error`, `print`, `pairs`, `tostring`): DCS omits or replaces them per environment.
- States call into each other through `net.dostring_in(state, code)` inside one process ([Bridges](#bridges)).
- File paths come from environment roots (`lfs.writedir()`, `current_mod_path`, `LockOn_Options.script_path`).

## Environments

| Environment | Where the code lives | Stub | Log with |
| --- | --- | --- | --- |
| SSE (user mission scripting) | ME `DO SCRIPT`/`DO SCRIPT FILE`, mission-loaded scripts, MIST/MOOSE; sanitized by `$DCS_GAME_ROOT/Scripts/MissionScripting.lua` | `../dcs-sse/references/stubs/sse.lua` | `env.info`, `log` |
| Internal `mission` state | `net.dostring_in("mission", ...)`; mission internals and trigger functions `a_*`/`c_*`, not SSE | `../dcs-mission/references/stubs/mission.lua` | |
| GUI / hooks | `Saved Games/DCS/Scripts/Hooks/*.lua`, loaded by `$DCS_GAME_ROOT/Scripts/UserHooks.lua` | `../dcs-hooks/references/stubs/gui.lua` | `log` |
| Export | `Saved Games/DCS/Scripts/Export.lua` (callback contract: `$DCS_GAME_ROOT/Scripts/Export.lua`); `net.dostring_in("export", ...)` | `../dcs-export/references/stubs/export.lua` | `log` |
| `server` = `scripting` | one state under both names; not SSE | `../dcs-server/references/stubs/server.lua` | |
| `config` | `net.dostring_in("config", ...)` | `../dcs-config/references/stubs/config.lua` | |
| Plugin `entry.lua` | `Mods/<category>/<mod>/entry.lua`: `declare_plugin`, `add_aircraft`, `declare_weapon`, `make_flyable` | `../dcs-plugin/references/stubs/plugin.lua` | `print` (DEBUG/FULL) |
| Cockpit scripts | `device_init.lua`, `mainpanel_init.lua`, devices, indicator pages, `sounds_init.lua`, `comm.lua`, `clickabledata.lua` | `../dcs-device/references/stubs/device.lua`, `../dcs-indicator/references/stubs/indicator.lua` | `log`, `print` (devices) |

- Each hook file, the `net.dostring_in("gui", ...)` state and opsdcs-api's `opsdcs` env have separate globals despite sharing the GUI APIs; each keeps its globals across calls.

## Bridges

- `net.dostring_in` does not cross the network: an MP client cannot reach server-owned states, and a server cannot reach remote clients' cockpit states. SP bridges host and local-player states in one process; a server's hooks reach only the server's own states.
- Callers with `net.dostring_in`: GUI hooks, the `gui` state, and SSE (sanitization leaves `net`). Targets: `gui`, `mission`, `scripting` = `server` (one state, not SSE), `config`, and `export` (only while a mission runs). An unknown or blocked target returns `nil, nil` without an error.
- Saved Games `Config/autoexec.cfg` limits the bridge: `net.allow_unsafe_api = {...}` lists allowed callers (`"userhooks"` = `Scripts/Hooks/*.lua`, `"scripting"` = SSE, `"gui"`), and `net.allow_dostring_in = {...}` lists allowed targets. A missing key allows all.
- SSE has no own target: run SSE code through `net.dostring_in("mission", "a_do_script(...)")` (`a_do_script_file(...)` for files), or opsdcs-api `env="sse"`, which does the same.
- Code in `server`/`scripting` has broad mission-side globals but no `net`.
- Export data through the bridge follows the server's export and integrity-check settings (`dcs-server`).

| From | To | Use |
| --- | --- | --- |
| SSE | `gui` | DCS/UI, camera and control APIs |
| SSE | `export` | SP cockpit devices, arguments, parameters, indications: `../dcs-sse/examples/read-cockpit-state-from-sse-sp.lua` |
| GUI/hooks | `mission` | mission control through `a_*` functions; SSE through `a_do_script(...)` |
| GUI/hooks | `server`/`scripting`, `export` | server-side control surfaces; export data |

## Modules and paths

- `require`, `package.path`, `package.cpath` and `package.loaded` differ per environment.
- A plugin's `binaries` list does not set up Lua package resolution: a Lua C module needs a matching `package.cpath` and an environment with `require` or `package.loadlib`.
- SSE sanitization of `io`, `lfs`, `os`, `require`, `package`, `loadlib`: `sse.lua` stub header. Missing globals in plugin `entry.lua`: `plugin.lua` stub header.
- `dofile` accepts absolute and relative paths; relative paths resolve from the DCS install working directory (`lfs.currentdir()`).
- Path roots: `lfs.writedir()` for the active Saved Games root, `current_mod_path` in plugin registration scripts, `LockOn_Options.script_path` / `common_script_path` in cockpit scripts; each exists only in its environment.

## Stubs

Environment stubs are in the [Environments](#environments) table. Schema and file-type stubs:

- Input profiles `Input/<Unit>/<device>/default.lua`: `../dcs-plugin/references/stubs/input-profile.lua`; action IDs `references/iCommands.lua`
- Livery `description.lua`: `../dcs-livery/references/stubs/description.lua`
- Sounders `Sounds/Sounders/*.lua`: `../dcs-sound/references/stubs/sounder.lua`; sound definitions `.sdef`: `../dcs-sound/references/stubs/sdef.lua`
- Cockpit clickable sounds: `../dcs-sound/references/stubs/sounds-init.lua`
- Monitor setups `Config/MonitorSetup/*.lua`: `../dcs-config/references/stubs/monitor-setup.lua`
- ModelViewer `autoexec.lua`: `../dcs-edm/references/stubs/modelviewer-autoexec.lua`; cockpit EDM sidecar `<shape>.edm.lua`: `../dcs-edm/references/stubs/cockpit-edm-sidecar.lua`
- Cockpit composition: `../dcs-cockpit/references/stubs/device-init.lua`; mainpanel: `../dcs-cockpit/references/stubs/mainpanel-init.lua`; clickables: `../dcs-cockpit/references/stubs/clickabledata.lua`
- Aircraft descriptors: `../dcs-aircraft/references/stubs/aircraft*.lua` (one file per topic, list in the `aircraft.lua` header); effect presets: `../dcs-aircraft/references/stubs/effect_presets.lua`
- Surface-unit descriptors and templates: `../dcs-surface-unit/references/stubs/gt.lua`
- Aircraft FM/SFM configuration: `../dcs-fm/references/stubs/fm.lua`; suspension elements: `../dcs-suspension/references/stubs/suspension.lua`
- Weapon descriptors and FM tables: `../dcs-weapons/references/stubs/weapons.lua`
- SSE world events: `../dcs-sse/references/stubs/events.lua`; AI task tables: `../dcs-sse/references/stubs/ai-tasking.lua`
- Flyable radio command script: `../dcs-flyable/references/stubs/comm.lua`
- Shared packages/modules (`net`, `lfs`, `socket`, `Terrain`, `dxgui`, ...): `references/stubs/packages/*.lua`; package stubs give the API shape, environment stubs decide availability.

- All `../*/references/stubs/**/*.lua` files form one annotation workspace for cross-skill type names.
- `$OPSDCS_ROOT/.luarc.json` adds DCS shared scripts that mods load with `dofile` (`wsTypes.lua`, cockpit `elements_defs.lua`, `devices_defs.lua`, `clickable_common.lua`, `ViewportHandling.lua`, `Radio.lua`) and the local MIST, MOOSE and LuaImGui sources as LuaLS libraries through `${env:DCS_GAME_ROOT}` and `${env:USERPROFILE}` paths.
- EmmyLua debugger (secondary; only environments with `package`/`require`): `references/debugging.md`.

## Install sources

- Helper modules: `$DCS_GAME_ROOT/Scripts/tools.lua`, `Scripts/Common/utils.lua`, `Scripts/TableUtils.lua`, `Scripts/Serializer.lua`, `Scripts/JSON.lua`.
- LuaSocket: use root `LuaSocket/?.lua` and `LuaSocket/?.dll` paths before `require("socket")`; `Scripts/socket.lua` is an identical compatibility copy, and `socket.core` still needs native DLL resolution.

## Input action IDs

- Live table in the GUI environment: `require("Input").getEnvTable().Actions`; prefer it when DCS runs.
- Offline snapshot: `references/iCommands.lua`, one `iCommandX = id` global per action (input-profile globals); it goes stale after DCS updates. Regenerate with `examples/generate-icommands-reference.lua` in the GUI environment.
- View-movement actions (`iCommandViewLeft`, `iCommandViewDown`, ...) move continuously until `iCommandViewStop`; place the camera with a computed pose instead (`../dcs-opsdcs-api/references/extended-operations.md`, Camera).

## Redump workflow

- Enumerator: `examples/enumerate-luadoc.lua`; inject it with the target environment's loader from its owning skill.
- Keep depth at `1` or a targeted `2`; deeper dumps make heavy or blocking calls.
- A plugin-environment dump also contains globals defined by earlier mods: check a name against previously loaded mod scripts before adding it to the plugin stub.
- Update the owning stub with the verified API and discard the raw dump.

## Routing

- Mission Lua: `dcs-sse`; with MIST `dcs-mist`, with MOOSE `dcs-moose`.
- Mission internals, `.miz`, triggers: `dcs-mission`.
- Hook/GUI lifecycle: `dcs-hooks`.
- Export callbacks and telemetry: `dcs-export`.
- Server and runtime modes: `dcs-server`; `config` state and `autoexec.cfg`: `dcs-config`.
- Plugin registration: `dcs-plugin`.
- Cockpit device/indicator/clickable/comm scripts: `dcs-cockpit`, then `dcs-device` or `dcs-indicator`.
- Live injection and probes: `dcs-opsdcs-api`.
