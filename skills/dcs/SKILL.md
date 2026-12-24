---
name: dcs
description: |
  Router for every DCS World task or question; load it first, even when the user names another dcs-* skill. Maps the task to the dcs-* skill chain to load and names this repo's tools: DCS process and mission control, live Lua injection into every environment, page-cited manual search, per-environment Lua stubs, tested Lua examples, test mods and missions, Blender/EDM automation, plus the rg searches that find them.
---

## Workflow

Run these steps for every DCS task:

1. Classify the task in [Task routing](#task-routing) and load every skill in its row. Any Lua also needs `dcs-lua` and the target environment's stub ([Lua environments](#lua-environments)). Load a skill again when its body is no longer in the conversation, such as after compaction.
2. Before writing anything, search for the task's key terms ([Search](#search)). The examples, stubs, test mods and missions are tested references for API calls, field values, table shapes, environment limits and traps. Check the solution against them. Follow the user's own code, style and project layout; use the repo's structure only when the user has none.
3. Write against the target environment's stub; a global or API that works in one DCS Lua environment can be missing in another.
4. Run and verify it yourself through `dcs_control.py` and `dcs.log` ([Toolbox](#toolbox)).
5. When local sources do not answer it: manuals (`pdf_index.py`), then install Lua under `$DCS_GAME_ROOT`, then a quick runtime test, then forum research (web search on `forum.dcs.world`, modding forum `https://forum.dcs.world/forum/69-dcs-modding`).

## Task routing

| Task | Load | Start from |
| --- | --- | --- |
| Mission script: spawning, AI tasks, events, menus, persistence | `dcs-sse`, `dcs-mission`, `dcs-lua` (+ `dcs-mist`/`dcs-moose` when used) | `../dcs-sse/examples/` (`task-*.lua` are the AI-task fixtures) |
| Running DCS, now: run Lua in any environment and read results, watch units and events, Export telemetry, start/stop missions, views, time, camera, screenshots, UI and Mission Editor flows, internal database dumps | `dcs-opsdcs-api`, `dcs-lua`, the target environment's skill | `dcs_control.py lua` / `mission start` / `api` |
| Mission Editor, `.miz` structure, triggers, zones | `dcs-mission` (+ `dcs-opsdcs-api` for live ME automation) | `$OPSDCS_ROOT/Missions/` |
| Hook / GUI automation, slot or chat policy | `dcs-hooks`, `dcs-lua` | `../dcs-hooks/examples/` |
| Export telemetry, draw arguments, cockpit params from outside | `dcs-export`, `dcs-lua` | `../dcs-export/examples/` |
| Dedicated server, MP host/client differences | `dcs-server` (+ `dcs-hooks`) | `references/dcs-control.md` |
| Aircraft mod | `dcs-plugin`, `dcs-aircraft`; flyable: + `dcs-flyable`, then `dcs-fm`, `dcs-suspension`, `dcs-cockpit`, `dcs-device`, `dcs-indicator`, `dcs-sound` as needed | `$OPSDCS_ROOT/Mods/aircraft/` |
| Ground unit, ship, static, cargo | `dcs-plugin`, `dcs-surface-unit` | `$OPSDCS_ROOT/Mods/tech/` |
| Weapons, loadouts, pylons | `dcs-plugin`, `dcs-weapons`; player launch: + `dcs-device` | `Mods/tech/bm-13`, `Mods/tech/missile-stand`, `Mods/aircraft/debug-mod/Weapons`, `Mods/aircraft/flying-carpet` |
| Shared avionics overlay (`add_plugin_systems`) | `dcs-plugin`, `dcs-plugin-system`, `dcs-cockpit` | `Mods/tech/kneeboard-overlay` |
| Native C++: EFM, Lua C module, cockpit parameters, arguments of AI aircraft, native cockpit | `dcs-cpp` + the owning FM/cockpit skill | `../dcs-cpp/examples/`, `Mods/aircraft/*/EFM/` |
| Model, Blender, EDM export, ModelViewer | `dcs-edm` | `../dcs-edm/scripts/blender/edm_snippets/` |
| Livery | `dcs-livery` | |
| Sound | `dcs-sound` | |
| Game config, input, monitors, updater, module IDs, versions | `dcs-config` | |
| How a module or system works ("how is X done in the F-14") | none extra | `pdf_index.py` ([Toolbox](#toolbox)) |
| Edit skills or save a verified result | `dcs-learn` | |

## Search

Search the repository first; one `rg` over it finds the owning skill, examples, stubs, mods and missions together. `$OPSDCS_ROOT` is the repository root (PowerShell: `$env:OPSDCS_ROOT`); without it, search the installed `dcs*` skill folders (`~/.claude/skills`, `~/.agents/skills`).

```text
rg --files $OPSDCS_ROOT | rg -i "<term>"                     # file names: examples, mods, missions, scripts
rg -il "<term>" $OPSDCS_ROOT                                 # every file mentioning a term or API
rg -n -m1 "^-- " $OPSDCS_ROOT/skills/*/examples -g "*.lua"   # one-line purpose of every Lua example
rg -n "<api or field>" $OPSDCS_ROOT/skills/*/references/stubs  # signature and fields
rg -l "Task types:.*<TaskId>" $OPSDCS_ROOT/skills/dcs-sse/examples
rg -n "iCommand\w*<Name>" $OPSDCS_ROOT/skills/dcs-lua/references/iCommands.lua
```

- Examples start with a one-line purpose comment and are named verb-first (`spawn-`, `task-`, `track-`, `draw-`, `radio-menu-`, `terrain-`).
- Install Lua is the next source: `rg` over `$DCS_GAME_ROOT/Scripts`, `MissionEditor`, `dxgui`, `Mods`, `CoreMods`. Database, weapon, and plugin Lua partly loads from encrypted `*.edce` containers (e.g. `Scripts/Database.edce`), so absence from a plaintext grep does not prove a table or global is absent; query it live (`GET /db-*`, `lua`) instead.

## Lua environments

Each environment has its own globals, lifecycle and reload rule; its stub is the source of truth for available APIs. Stubs hold API and schema definitions; skills hold how they work together. Full map, bridges (`net.dostring_in`), `require`/package availability and path roots: `dcs-lua`.

| Environment | Where the code lives | Stub | Skill |
| --- | --- | --- | --- |
| SSE (mission scripting, sanitized) | `.miz` `DO SCRIPT`, MIST/MOOSE | `../dcs-sse/references/stubs/sse.lua` (+ `events.lua`, `ai-tasking.lua`) | `dcs-sse` |
| Internal `mission` state (`a_*`/`c_*`) | `net.dostring_in("mission", ...)` | `../dcs-mission/references/stubs/mission.lua` | `dcs-mission` |
| GUI / hooks | `Saved Games/DCS/Scripts/Hooks/*.lua` | `../dcs-hooks/references/stubs/gui.lua` | `dcs-hooks` |
| Export | `Saved Games/DCS/Scripts/Export.lua` | `../dcs-export/references/stubs/export.lua` | `dcs-export` |
| Server / scripting, config | `net.dostring_in("server"\|"scripting"\|"config", ...)` | `../dcs-server/references/stubs/server.lua`, `../dcs-config/references/stubs/config.lua` | `dcs-server`, `dcs-config` |
| Plugin registration | `Mods/<category>/<mod>/entry.lua` | `../dcs-plugin/references/stubs/plugin.lua` | `dcs-plugin` |
| Cockpit devices / indicators | `Cockpit/Scripts/...` | `../dcs-device/references/stubs/device.lua`, `../dcs-indicator/references/stubs/indicator.lua` | `dcs-device`, `dcs-indicator` |

Descriptor schemas (aircraft, GT, FM, suspension, weapons, cockpit, sound, livery, input) are listed in `dcs-lua` under Stub references; packages (`net`, `lfs`, `socket`, `Terrain`, `dxgui`, ...) in `../dcs-lua/references/stubs/packages/`.

## Toolbox

All DCS process, mission and HTTP access goes through `dcs_control.py`: it quotes the same way in every shell, waits on `dcs.log`, and sends nothing while DCS loads.

| Tool | Use |
| --- | --- |
| `python "scripts/dcs_control.py" {start\|restart\|stop\|kill}` | DCS process; `--instance server` for the dedicated server. Profiles, second client, Wine, WMI environment, MP test sessions (`scripts/mp_test_session.py`): `references/dcs-control.md` |
| `dcs_control.py mission start PATH --lua FILE --unpause --view NAME`, `mission restart\|stop` | Load a mission and inject SSE Lua once it runs (`dcs-opsdcs-api`) |
| `dcs_control.py lua --env {sse\|mission\|gui\|export\|server\|config\|scripting\|opsdcs} --file F` | Run Lua in any environment, prints the first return (`dcs-opsdcs-api`) |
| `dcs_control.py api GET\|POST\|DELETE /path` | Any opsdcs-api endpoint: UI state, views, time, screenshots, camera, statics, coordinates, `GET /db-*` live database dumps (units, weapons, launchers, pylons, plugins, terrains, ...) (`dcs-opsdcs-api`) |
| `$OPSDCS_ROOT/Missions/Empty/<Terrain> - Empty.miz` | Empty base mission per terrain for spawns and injected scripts, e.g. `Missions/Empty/Caucasus - Empty.miz`; test and demo missions of a mod or script project are in its own `Missions/` folder |
| `python "scripts/pdf_index.py" {index\|search\|summarize\|page\|list}` | Page-cited search of installed manuals ([Manuals](#manuals)) |
| `uv run --no-project --with youtube-transcript-api python "scripts/youtube_transcript.py" VIDEO [--output FILE]` | Transcript of one DCS video; rate-limited, usage in the script |
| `$OPSDCS_ROOT/skills/*/{examples,scripts,references}/` | Tested Lua examples per environment, helper scripts, stubs and reference tables of each skill; found by [Search](#search) |
| `$OPSDCS_ROOT/Mods/aircraft/`, `Mods/tech/` | Working test mods, one per feature area; `debug-mod` is the EFM/SFM probe aircraft for runtime and cockpit probes |
| `$OPSDCS_ROOT/Scripts/` | Full script projects combining hook, Export and SSE code |

Install, set up, update, refresh, or verify these skills: `references/setup-dcs-skills.md`.

### Manuals

- Search manuals through `pdf_index.py`; do not extract PDF text on the fly with `pdftotext` or similar tools. Scope, database location and query syntax: the script's docstring (`--help`).
- When `list --path <module>` shows no document for the module, ask the user for the manual's location, then add it with `index --pdf "<path>"` or `index --root "<folder>"`.

```text
python "scripts/pdf_index.py" index
python "scripts/pdf_index.py" search "startup OR cold" --path F-16C
python "scripts/pdf_index.py" summarize "NEAR(engine start, 5)" --path F-16C
python "scripts/pdf_index.py" page --path "F-16C Early Access Guide EN" --page 712 --to 714
python "scripts/pdf_index.py" list --path F-16C
```

## Locations

- `references/...`, `scripts/...`, `examples/...`, `assets/...`, and `../<skill>/...` are relative to the base directory of the skill containing them, not the working directory. Resolve them to absolute paths before reading or running them. Sibling skills do not need to be loaded first.
- Skills install side by side in `~/.agents/skills/<skill>` (OpenCode) or `~/.claude/skills/<skill>` (Claude Code). Use these folders when a truncated skill output omits its base directory, which OpenCode prints at the end.
- Environment variables (`$NAME`; in PowerShell `$env:NAME`): `DCS_GAME_ROOT` (install), `DCS_SERVER_ROOT` (dedicated server install, optional), `OPSDCS_ROOT` (this repository: mods, missions, projects outside `skills/`, skill sources, and paths used from another working directory or inside DCS), `USERPROFILE` (Saved Games).
- To change a skill, edit its source under `$OPSDCS_ROOT/skills/`, then refresh; installed copies are replaced by the refresh.

Saved Games `$USERPROFILE/Saved Games/DCS/` is the workspace for almost all tasks:

| Content | Place |
| --- | --- |
| Mission scripts | inside the `.miz`; missions and campaigns under `Missions/` |
| Hooks (e.g. `opsdcs-api`) | `Scripts/Hooks/*.lua` |
| Export (e.g. Tacview, Winwing) | `Scripts/Export.lua` |
| Plugin mods (`entry.lua` is the loader signal) | `Mods/aircraft/` (aircraft, flyables), `Mods/tech/` (default for other plugins), `Mods/resource/`, `Mods/Services/<service_name>/` |
| Liveries, kneeboards | `Liveries/<module>/`, `Kneeboard/<module>/` (canonical module names) |
| User config | `Config/` (`autoexec.cfg`, `options.lua`, `Input/`, `View/`) |
| Main log | `Logs/dcs.log`: first stop for hook, Export, mission script, API and mod errors |

- `DCS.exe -w <name>` uses `Saved Games/<name>/` as the root (dedicated server: `DCS.dcs_serverrelease` in this setup). Other Saved Games entries: `dcs-config`.
- Installed third-party mods under `Saved Games/DCS/Mods/` are pattern references (`A-4E-C`, `f-22a`, `AI_Lancaster`; CH Military Asset Packs and `[VWV]` packs under `Mods/tech/`); the domain skills name the files to read. Saved Games and mod folders are large: limit `rg` there to Lua files (`-g "*.lua"`).

Install `$DCS_GAME_ROOT` is reference material; normal workflows do not modify it (integrity checks, updates). The one exception is a trusted, explicit desanitization in `Scripts/MissionScripting.lua`; check that file's current state before relying on `io`/`lfs`/`os`/`require` in mission scripts.

| Install path | Contents |
| --- | --- |
| `Scripts/` | Core runtime Lua: `autoexec.lua`, `MissionScripting.lua` (SSE sandbox), `ScriptingSystem.lua`, `UserHooks.lua` (Saved Games hook loader), `Export.lua` (callback contract), `Hooks/*.lua` |
| `MissionEditor/` | Mission Editor Lua, incl. trigger authoring (`modules/me_trigrules.lua`, `me_predicates.lua`, `me_mission.lua`) |
| `dxgui/bind/`, `dxgui/loader/` | GUI widgets, dialog loader |
| `Mods/`, `CoreMods/` | Official modules (same structure as user mods); module manuals in `Mods/*/*/Doc/` |
| `API/` | EFM template `ExternalFMTemplate/`, C/C++ headers `include/`; `Sim_ControlAPI.md` is legacy; its bridge-permission comments are wrong (see `dcs-lua`); prefer the skills and stubs |
| `Config/`, `Bazar/`, `LuaSocket/`, `Doc/`, `bin/` + `bin-mt/`, `WebGUI/` | Default config, core assets (shapes, textures), socket library, core manuals (incl. Mission Editor), executables, server web UI |

- `DemoMods/` is sample content, not a source for runtime API behavior. Current DCS has a single release channel (no Open Beta).
- Use forward slashes in all paths.

## Reload and restart

| Changed | Reload by |
| --- | --- |
| Mission scripts (`DO SCRIPT`, `DO SCRIPT FILE`, embedded Lua) | Mission restart (`dcs_control.py mission restart`, in game `Shift+R`) |
| Cockpit, device, indicator scripts | Mission restart (`POST /mission/restart`) |
| Hooks | Full DCS restart; code in a running hook state: the hook's own reload logic (`dcs-hooks`) |
| `Export.lua` and the scripts it `dofile`s | Next mission start (`dcs-export`) |
| Plugin `entry.lua` and the descriptor Lua it loads, EDMs, textures, liveries, native DLLs | Full DCS restart |

Keep DCS running for mission, SSE and Mission Editor iteration; restart only for the startup-loaded items above.
