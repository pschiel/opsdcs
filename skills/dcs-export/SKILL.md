---
name: dcs-export
description: |
  Load for Saved Games/DCS/Scripts/Export.lua and the export Lua state: LuaExport* callbacks, chaining several export tools, Lo* telemetry (own aircraft, world objects, cockpit arguments and parameters, camera), LoSetCommand input, export permissions, and sending data out over UDP or files.
---

## Model

- DCS creates the export state at every mission start and destroys it at mission end. At the start it runs `Saved Games/<profile>/Scripts/Export.lua`, which `dofile`s the tool scripts: edits apply at the next mission start, and globals do not carry over between missions. Without a running mission the state does not exist (`lua --env export` returns `Invalid state name`).
- `$DCS_GAME_ROOT/Scripts/Export.lua` is the DO-NOT-EDIT reference of the callback contract and `Lo*` functions; the stub `references/stubs/export.lua` is more current.
- DCS calls these global callbacks:

| Callback | Called |
| --- | --- |
| `LuaExportStart()` | once before the mission starts |
| `LuaExportBeforeNextFrame()`, `LuaExportAfterNextFrame()` | before and after every simulation frame |
| `LuaExportActivityNextEvent(t)` | at model time `t`; returns the next model time; returning `t` ends the activity |
| `LuaExportOnHumanStart()`, `LuaExportOnHumanStop()` | no arguments; birth and death of the player's unit |
| `LuaExportStop()` | once after the mission stops |

- Data and control are global functions: `Lo*` getters, `LoSetCommand`, `LoSetCameraPosition`, `GetDevice(0)` for cockpit arguments, `GetDevice(id):performClickableAction(command, value, false)` to operate a clickable (arguments: `dcs-device`), `list_cockpit_params()`, `list_indication(n)`. GUI/hooks have the 78 shared ones as `Export.*` with the same results (`ExportApi` in the stub).
- The server's `allow_ownship_export`, `allow_object_export` and `allow_sensor_export` (`dcs-server`) gate ownship, world-object and sensor data; `LoIsOwnshipExportAllowed()`, `LoIsObjectExportAllowed()` and `LoIsSensorExportAllowed()` report them. `LoGetSelfData()` returns the own aircraft regardless of the object-export setting.

## Entry script

- Keep `Saved Games/DCS/Scripts/Export.lua` a list of `dofile` lines, one per tool, next to the existing vendor lines (Tacview, Winwing, ...): `dofile(lfs.writedir() .. "Scripts/<tool>/<tool>.lua")`.

## Chaining callbacks

- All tools share the global callbacks. A tool saves the previous function and calls it from its replacement; a plain assignment drops every earlier tool's callback:

```lua
local previousStart = LuaExportStart
function LuaExportStart()
  if previousStart then previousStart() end
  -- own start
end
```

- An unhandled callback error is logged as a `Lua::Config` call error and ends that invocation, so tools chained after the failing one skip that call; DCS calls the callback again on its next cycle.
- `LuaExportActivityNextEvent` has one return value for all tools: for different intervals, one dispatcher keeps each tool's due time, runs the due tools and returns the earliest next time. Plain chaining runs every tool on one schedule.
- References: `examples/gear-suspension-csv/gear-suspension-csv.lua` (wraps Start, AfterNextFrame and Stop in a loop), `examples/example-export-udp-to-python/` (Start, Stop, ActivityNextEvent).

## Per-frame work

- Open files and sockets in `LuaExportStart` and close them in `LuaExportStop`, not per frame.
- `LoGetWorldObjects()` returns every exported object: call it on an interval through `LuaExportActivityNextEvent`, not every frame.

## Sending data out

- LuaSocket UDP: `examples/example-export-udp-to-python/` sends one text line per tick through a nonblocking UDP socket to `python-udp-listener.py`. LuaSocket paths: `dcs-lua` (Install sources).

## Live probing

- `dcs_control.py lua --env export` runs code in the running mission's export state (`dcs-opsdcs-api`). `examples/draw-arg-diff.lua` lists the draw arguments a stimulus changes.

## Where

- Stub: `references/stubs/export.lua` (callbacks, `ExportApi`, export-only functions, return types).

## Routing

- `Export.*` in hooks: `dcs-hooks`. Live Lua, camera and input over HTTP: `dcs-opsdcs-api`. Server export permissions: `dcs-server`. Cockpit argument and parameter meaning: `dcs-cockpit`, `dcs-device`.
