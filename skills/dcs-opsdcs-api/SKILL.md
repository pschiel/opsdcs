---
name: dcs-opsdcs-api
description: |
  Load to observe and control a running DCS through opsdcs-api and dcs_control.py: run Lua in any environment (SSE, mission, gui, export, server, config) with JSON returns, watch units and events, read Export telemetry, start/stop missions, set views, time, camera, take screenshots, drive UI and Mission Editor flows, and dump the internal database (/db-*).
---

## Model

- opsdcs-api is a GUI hook (`assets/opsdcs-api.lua`, installed in `Saved Games/DCS/Scripts/Hooks/`) that serves HTTP/JSON on `127.0.0.1:31491` from `onSimulationFrame`; another instance sets `_G.OpsdcsApiPort` before loading it. `POST /lua` is unauthenticated trusted local code execution: keep the loopback bind.
- All access goes through `../dcs/scripts/dcs_control.py`: `lua` runs code, `mission` loads missions, `api` sends any endpoint request. `mission` and `start|restart` send one request and wait for its `[opsdcs-api] ...` line in `dcs.log`; `lua` and `api` print the response body. Nothing is sent while DCS loads, because a request during a load can crash DCS. Between `onMissionLoadBegin` and `onMissionLoadEnd` every request except `GET /health` and `GET /mission` gets `503`.
- A running DCS is open to inspection and control:
  - Mission world: SSE Lua reads units, groups, statics, airbases, coalitions and weapons, spawns and tasks AI, and collects world events ([Watching a mission](#watching-a-mission)).
  - Telemetry: `export` Lua (`LoGetSelfData`, `LoGetWorldObjects`, cockpit arguments and parameters, camera), also `GET /export-world-objects`, `/export-self-data`, `/camera-position`.
  - Control: missions (start, restart, stop, end, pause), views, time acceleration, camera pose and FOV, screenshots, input commands (`export` `LoSetCommand`), statics, GUI and Mission Editor flows.
  - Internal database: `GET /db-*` dumps the GUI database globals (units, weapons, launchers, pylons, plugins, terrains, ...); `GET /coords` converts coordinates.

## Process and missions

- Process commands (`start|restart|stop|kill`, profiles, second client, Wine, MP test sessions): `../dcs/references/dcs-control.md`.

```text
python "../dcs/scripts/dcs_control.py" mission start "$OPSDCS_ROOT/Missions/Empty/Caucasus - Empty.miz" --lua inject.lua --unpause --view ground
python "../dcs/scripts/dcs_control.py" mission restart --lua inject.lua --unpause
python "../dcs/scripts/dcs_control.py" mission stop
```

- `mission start|restart` options: `--lua FILE` (SSE), `--unpause`, `--view NAME`, applied in that order after the start, and `--timeout SECONDS` (default 300).
- `mission start PATH` = `mission stop`, then `POST /mission/start` (`DCS.startMission`), then wait for `[opsdcs-api] onSimulationStart`. That line also comes for a mission that starts paused on its briefing; SSE injection works from then on.
- `mission restart` = `POST /mission/restart` (`DCS.restartMission()`, also while paused), then wait for `onSimulationStart`. `Export.LoSetCommand(iCommandMissionRestart)` stays queued while the mission is paused and fires after a later resume.
- `mission stop` = `POST /mission/stop`, then wait for `[opsdcs-api] mission stopped at <time>` or `mission stop failed at <time>: <reason>`. `dcs.log` drops a message identical to the previous line (`N duplicate message(s) skipped`), so waited-for lines carry the time.
- The stop takes one player-facing exit per step until the main menu:

| Screen | Exit |
| --- | --- |
| SP mission, briefing, pause menu | `GameMenu.Quit_onChange()` |
| ME preflight briefing | `panel_autobriefing.cancelBtnOnChange()` |
| Debriefing | `panel_debriefing.onExit()` (to the main menu, the editor, or Mission selection, which it cancels) |
| Mission Editor | `me_menubar.onExit()` |
| Hosted MP | `DCS.stopMission()`, then the server list Exit button |

  Unsaved editor changes and a connected MP client fail the stop with the fix in the reason.
- `mission` fails on: a missing file; an API refusal; `MISSION LOAD FAILURE` or `onMissionLoadFail` (after hiding the blocking popup); `mission stop failed`; a `.crash` log line; a closed log; a DCS exit; a timeout. Modal dialogs other than the load failure popup end in the timeout.

## Running Lua

```text
python "../dcs/scripts/dcs_control.py" lua --file script.lua
python "../dcs/scripts/dcs_control.py" lua --env export --code "return LoGetModelTime()"
python "../dcs/scripts/dcs_control.py" lua --env gui --code "return DCS.getMissionFilename()"
```

- `--env` defaults to `sse`; `--file` avoids shell quoting of code with quotes. `POST /lua` with `{"env":"...","code":"..."}` is the same call.

| `env` | Runs in |
| --- | --- |
| `sse` | SSE through `a_do_script(...)` via `net.dostring_in("mission", ...)`; the API handles the bridge's shifted and dropped returns. `409` before the mission's simulation has started. |
| `mission`, `gui`, `export`, `server`, `config`, `scripting` | `net.dostring_in(env, code)` |
| `opsdcs`, or no `env` | the state that runs `opsdcs-api.lua` (its globals, GUI APIs), through `loadstring` + `pcall`; `gui` is a separate state |

- The code is compile-checked in the hook first, so a syntax error returns `400` and never reaches a state that would open a blocking script-error dialog. Runtime errors are caught inside the target (SSE included) and return `500 {"error":"..."}`.
- The result is the first return value as JSON (`nil` becomes `null`); return one table for several values. Routed envs serialize it inside the target and rebuild it in the hook, so tables survive the scalar-only bridge. Cyclic tables, functions, userdata and non-string/number keys fail with `500`.
- A returned table with a numeric field `n` comes back as an array of length `n` and loses its other keys (`net.lua2json`): `{n = 2, a = 1}` gives `[null,null]`. Use another key name.
- Globals defined by injected code stay in their state: SSE and `export` globals until the mission ends, `opsdcs` and `gui` globals until DCS exits.
- On a connected MP client every `net.dostring_in` target fails, `sse` included (`409`); only `env: "opsdcs"` runs there (GUI modules via `require`, `net`, `DCS`, `Export.*`).
- Routed envs need the hook as an allowed caller (`"userhooks"` in `net.allow_unsafe_api`, `dcs-lua`); `/mission/start|stop` also need the `gui` target. A blocked route returns `{"error":"nil"}`; the `opsdcs` env keeps working.

## Watching a mission

- Mission state: SSE queries (`coalition.getGroups`, `Unit.getByName`, `world.searchObjects`, ...) returned as tables of plain values.
- Events: inject a handler that appends to an SSE global, then read and clear it with later calls:

```lua
-- lua --file watch-events.lua
WatchEvents = {}
world.addEventHandler({ onEvent = function(self, e)
  WatchEvents[#WatchEvents + 1] = { id = e.id, t = e.time,
    initiator = e.initiator and e.initiator.getName and e.initiator:getName() or nil }
end })
```

```text
python "../dcs/scripts/dcs_control.py" lua --code "local r = WatchEvents; WatchEvents = {}; return r"
```

- Event IDs and payloads: `../dcs-sse/references/stubs/events.lua`. Handlers that log instead of buffering: `../dcs-sse/examples/all-events-handler*.lua`.

## HTTP calls

```text
python "../dcs/scripts/dcs_control.py" api GET /ui/state
python "../dcs/scripts/dcs_control.py" api POST /mission/pause
python "../dcs/scripts/dcs_control.py" api POST /time/faster --json steps=9
python "../dcs/scripts/dcs_control.py" api POST /static-objects --body-file objects.json
```

- `api` prints the response body and exits with an error on an HTTP failure or timeout; `--max-time SECONDS` bounds the request (default 60).
- `--json key=value` is repeatable and builds a flat JSON body; values are read as JSON, otherwise as strings. Nested JSON: `--body-file`. Lua goes through `lua`, not `api POST /lua`.
- Status codes: `400` invalid request or compile error, `409` wrong state, `503` mission loading, `500` runtime, bridge or serialization error with `{"error":"..."}`.

## Endpoints

Runtime and control:

| Call | Body / result |
| --- | --- |
| `GET /health` | Process/API status, loading, pause, server/MP/track flags; not a mission readiness gate. |
| `GET /mission` | `200 {path,paused}` while a mission runs; `503` while loading; `404` without a mission. `path` is the path given to `/mission/start`, else `DCS.getMissionFilename()`, which can be a temp copy such as `tempMission.miz`. |
| `GET /ui/state` | Visible GUI signals and `screen`: `main-menu`, `editor`, `mission`, `briefing`, `preflight-briefing`, `debriefing`, `pause-menu`, `multiplayer-coalition`, `multiplayer-role`, `multiplayer-server-list`, `message`, `loading`, or `unknown`. `debriefingReturnScreen` alone is not visibility. `unknown`: an unrecognized screen; take a screenshot before starting a mission. A timed-out request can still run on a later GUI frame: read `dcs.log` before the next command. |
| `POST /mission/start` | `{"path":"absolute/path.miz"}`; clears GUI `START_PARAMS.returnScreen`, then `DCS.startMission(path)`, which does nothing during a running mission: `409` then. Logs `mission start: <path>`. |
| `POST /mission/stop` | Empty; `{"stopped":true}` on the main menu without a mission; otherwise the stop steps ([Process and missions](#process-and-missions)). |
| `POST /mission/end` | Empty; SP End Mission button (`GameMenu.Quit_onChange()`), leads to Debriefing. |
| `POST /mission/restart` | Empty; `DCS.restartMission()`, also while paused. `409` without a mission. Logs `mission restart`. |
| `POST /mission/pause`, `/mission/unpause` | Empty; set pause explicitly. |
| `POST /ui/editor/exit` | Optional `{"choice":"save"|"discard"|"cancel"}`; unsaved changes need an explicit choice (`409` otherwise), `save` needs an existing mission path. Leaves a modified editor without a blocking save prompt. |
| `POST /view/{cockpit,hud-only,aircraft,ground,weapon,navy,static,map,free}` | Empty; select view. `hud-only` toggles cockpit visibility: call it again to restore the cockpit view. Optional `{"dismissBriefing":false}`; default true. |
| `POST /time/{faster,slower,normal}` | Empty; one input step. `faster` also takes `{"steps":1..19}`; from normal time 9 steps give ~10×, 19 give ~20× (more: `references/extended-operations.md`). |
| `POST /lua` | `{"env":"sse","code":"return true"}` ([Running Lua](#running-lua)). |
| `POST /screenshot` | `{"basename":"capture"}`; returns the queued JPEG path: wait for the file. An existing name gets a `_2`, `_3`, … suffix while the response reports the plain name: use unique basenames. |
| `GET /current-mission` | Raw `DCS.getCurrentMission()` data; not readiness. |

Camera, objects, coordinates:

| Call | Body / result |
| --- | --- |
| `GET /camera-position` | Export camera pose `{x,y,z,p}` plus `fov`. |
| `POST /camera-position` | `{"position":[lon,lat,alt], "agl":true, "heading":deg, "pitch":deg, "roll":deg, "fov":deg, "commands":[iCommand,...]}`, all optional; `agl`, `heading`, `pitch` and `roll` apply only with `position`, `commands` run after the pose, `fov` also works alone. Sets the pose once (no animation). View class: `/view`. |
| `GET /export-world-objects` | Raw `Export.LoGetWorldObjects()`. |
| `GET /export-self-data` | Raw `Export.LoGetSelfData()` of the local controlled object. |
| `GET /player-unit` | Local mission unit ID string from `DCS.getPlayerUnit()`; empty without a seat. |
| `GET /coords?x=&z=` / `?lat=&lon=` / `?mgrs=` | Local, LL, MGRS and terrain height; `mgrs` URL-encoded. |
| `GET /static-objects[/<unitId>]` | API-created statics, or one by mission unit ID. |
| `POST /static-objects` | Array of `{name, type, country, position:[lon,lat], heading:deg, category, shapeName, ...}` (`country`: country ID number); spawns them through SSE `coalition.addStaticObject` and keeps them in the API cache. |
| `DELETE /static-objects/all`, `DELETE /static-objects` | Destroy every cached static, or the names in a JSON array body. |

- Set the camera pose directly (`POST /camera-position`, Export `LoSetCameraPosition`: `references/extended-operations.md`, Camera), not with the view-movement commands (`iCommandView*`, arrow and numpad keys). Helpers that compute a look-at pose: `$OPSDCS_ROOT/Mods/tech/statics-test/Scripts/strike_test_camera.lua` (camera at an offset, aimed at a point), `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Scripts/kitt-cam-free-look.lua` (camera in place, turns to a unit every frame).

Database dumps (GUI state globals; for one field, a targeted `lua --env opsdcs` call returns less, e.g. `return type(launcher)`):

| Call | Global |
| --- | --- |
| `/db-countries`, `/db-countries-by-name` | `db.Countries` (numerically indexed), `db.CountriesByName` |
| `/db-units` | `db.Units`, unit collections by category |
| `/db-weapons` | `db.Weapons`, weapon categories and the CLSID loadout index |
| `/db-callnames` | `db.Callnames`, callsigns by category |
| `/db-sensors`, `/db-pods` | `db.Sensors.Sensor`, `db.Pods.Pod` |
| `/db-launcher` | `launcher`, the CLSID payload/loadout catalog; not surface `GT.WS[*].LN` data |
| `/db-bombs`, `/db-rockets`, `/db-torpedoes` | `bombs`, `rockets`, `torpedoes` weapon records |
| `/db-guns` | `guns_by_wstype`, gun records by wsType |
| `/db-warheads`, `/db-fuzes` | `warheads`; fuze names, `predefined_fuze` results, descriptions, scheme parameters, per-weapon GUI settings |
| `/db-pylons` | `Pylons`, aircraft pylon/adapter templates |
| `/db-plugins` | `plugins`, loaded plugin descriptors and registration data |
| `/db-gtt` | `GT_t`, shared surface-unit, station and launcher templates |
| `/db-years`, `/db-years-launchers` | `dbYears` (service life/countries by type name), `dbYearsLaunchers` (loadout years by CLSID) |
| `/db-farp-objects` | `FARP_data.FARP_objects` |
| `/db-objects` | `Objects`, object descriptors by type name |
| `/db-theatres` | `theatresByName` |
| `/db-terrains` | map data by theatre name (map boxes, UTC offset, beacons, radio, towns) |

GUI global shapes: `../dcs-hooks/references/stubs/gui.lua`; descriptor semantics: the owning aircraft, weapons, surface-unit, plugin or config skill.

## GUI flows

- Drive GUI flows through the handler of the button a player clicks (`<widget>:onChange()`, dialog `onChange_btn*` / `*_onChange`), not the internal function it ends in: handlers add steps such as closing dialogs, preloading or state saves. MP spawn: `MultiplayerSelectRole.onEsc()` calls `net.spawn_player()` directly, and a crew seat switches to the F11 camera a few seconds later; `MultiplayerSelectRoleDialog.onChange_btnBriefing()`, then `BriefingDialog.Fly_onChange()` (the Briefing and Fly buttons) keeps the cockpit view.
- Main menu, MP server list and role screens, briefing, Debriefing and Mission Editor control from the `gui` state: `examples/gui-live-control.lua`.
- Radio menu: select items by name from `env: "server"` (`RadioCommandDialogsPanel`, `../dcs-flyable/references/stubs/comm.lua`), starting from the main page: `examples/radio-menu-select.lua`. Rearm & Refuel window: fill its widgets and press OK from `env: "gui"` (`MissionResourcesDialog`): `examples/rearm-refuel-window.lua`.

## Where

- Read `references/extended-operations.md` to install or change the hook, use the VS Code injector, set an exact camera pose, drive a Combined Arms vehicle, or accelerate time beyond 20×.

## Routing

- Injected Lua: the target environment's skill (`dcs-sse`, `dcs-mission`, `dcs-hooks`, `dcs-export`, `dcs-server`, `dcs-config`); bridges and allowed callers: `dcs-lua`.
- Mission Editor authoring and lifecycle: `dcs-mission`. MP host/client/dedicated modes: `dcs-server`.
