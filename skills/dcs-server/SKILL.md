---
name: dcs-server
description: |
  Load for DCS dedicated servers and multiplayer runtime modes: DCS_server.exe start/stop/update, the dedicated Saved Games profile, serverSettings.lua keys, ports, WebGUI, integrity checks (require_pure_*), telling SP host, MP host, MP client and dedicated apart, and local MP test sessions.
---

## Model

- DCS runs in four modes:

| Mode | Process | `GET /health` `isServer`, `isMultiplayer` | Local player | `net.dostring_in` |
| --- | --- | --- | --- | --- |
| SP host | `DCS.exe`, single player | `true`, `false` | yes | every target (`export` only during a mission) |
| MP host | `DCS.exe` hosting | `true`, `true` | yes, `DCS.getPlayerUnit*` resolves | every target (`export` only during a mission) |
| MP client | `DCS.exe` connected | `false`, `true` | yes | `nil, nil` for every target while connected; opsdcs-api `env: "opsdcs"` runs |
| Dedicated | `DCS_server.exe` | `true`, `true` | none, `DCS.getPlayerUnit*` returns nil | every target (`export` only during a mission) |

- Server-side mission logic runs the same on an MP host and a dedicated server; the dedicated server has no client-local data and no UI. SP is host and client in one process: client-local cockpit, clickable and avionics logic and SP player-spawn flows do not carry over to MP server logic.
- The dedicated server is `$DCS_SERVER_ROOT/bin/DCS_server.exe` with its own Saved Games root, `$USERPROFILE/Saved Games/DCS.dcs_serverrelease/` (default of `DCS_server.exe`; `-w <name>` selects another): `Config/serverSettings.lua`, `Scripts/Hooks/`, `Scripts/Export.lua`, `Logs/dcs.log`. On another machine the active root is the Saved Games folder whose `Logs/dcs.log` was written last.
- Server policy runs in hooks (`onPlayerTry*` callbacks, `dcs-hooks`); the server enforces the integrity check on join.
- `net.dostring_in` targets and the `server` = `scripting` state: `dcs-lua` and `references/stubs/server.lua`.

## Start, stop, update

- `python "../dcs/scripts/dcs_control.py" start|restart|stop|kill --instance server` targets `$DCS_SERVER_ROOT/bin/DCS_server.exe`, API port `31492` and the `DCS.dcs_serverrelease` log; run one lifecycle command at a time. `start` returns at the `[opsdcs-api] ready` line in the new dedicated log; it loads no mission (missions: `dcs_control.py mission start`, `dcs-opsdcs-api`).
- Update the stopped dedicated install with `$DCS_SERVER_ROOT/bin/DCS_updater.exe update`; `$DCS_SERVER_ROOT/autoupdate_log.txt` shows the result and `autoupdate.cfg` the new version. Updater commands: `dcs-config`.
- Local MP test sessions (dedicated server plus client profiles, seating through the real GUI): `../dcs/references/dcs-control.md`.

## Ports (this setup)

| Port | Use | Set in |
| --- | --- | --- |
| `12652` | game server | `serverSettings.lua` `port` |
| `8088` | WebGUI control interface | logged as `Registering HTTP control interface` |
| `31492` | dedicated opsdcs-api | `_G.OpsdcsApiPort` in the dedicated `Scripts/Hooks/opsdcs-api-dev-loader.lua`; the client uses `31491` |

## `serverSettings.lua`

`cfg = { ... }` in the dedicated `Config/`:

| Group | Keys |
| --- | --- |
| Server | `name`, `description`, `password`, `port`, `bind_address`, `isPublic`, `maxPlayers`, `mode` |
| Mission rotation | `missionList`, `listStartIndex`, `listLoop`, `listShuffle` |
| Integrity check | `require_pure_scripts`, `require_pure_textures`, `require_pure_models`, `require_pure_clients` |
| `advanced` | `allow_object_export`, `allow_sensor_export`, `allow_ownship_export`, `pause_on_load`, `pause_without_clients`, `resume_mode`, `maxPing`, `sav_autosave`, voice chat, event toggles, coalition-join cooldown |

- `sav_autosave = true` writes the debriefing back into a running `.sav` mission when the simulation stops (`onSimulationStopped` in `MissionEditor/GameGUI.lua` and `dedicatedServerGUI.lua`).
- The `allow_*_export` keys gate Export data (`dcs-export`).

## Integrity check

- With `require_pure_scripts = true` a client with a changed aircraft `entry.lua` is rejected (`not pure scripts`); changed cockpit scripts under `Mods/aircraft/<module>/Cockpit/` (F-15C, NS430, SA342) pass.
- Tainted files and categories in GUI/hooks: `DCS.getTaintedFiles()`, `DCS.getTaintedCategories()`, e.g. `dcs_control.py lua --env gui --code "return DCS.getTaintedFiles()"`.

## Where

- Install hooks (`$DCS_SERVER_ROOT/Scripts/Hooks/` for the dedicated server): `webGUI.lua` (WebGUI admin actions, server settings), `multislot.lua` (slot control).

## Routing

- Hook callbacks and slot/chat policy: `dcs-hooks`. Export chains: `dcs-export`. Mission scripts: `dcs-sse`. Install config and updater: `dcs-config`. Bridges between states: `dcs-lua`. Live requests: `dcs-opsdcs-api`.
