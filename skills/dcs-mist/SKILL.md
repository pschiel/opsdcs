---
name: dcs-mist
description: |
  Load for mission scripts that use MIST (mist.lua): loading and lifecycle, mist.DBs, scheduling and events, spawning and routing, unit selectors, zones and geometry, flag functions, F10 markers, and mist.hex grids.
---

## Model

- MIST is one SSE Lua file (`mist.lua`, global `mist`). Loading it runs `mist.init()`: it scans `env.mission` into `mist.DBs`, registers birth and dead/crash handlers, starts the permanent 0.01-second `mist.main()` timer and verifies the databases after 1 s; the file also registers the F10-marker handler, sets `MiST_Loaded` and logs its version.
- `mist.DBs` holds copied Lua data: `ME*` tables are frozen editor snapshots, the other tables are MIST's view, updated from events and coroutines with latency. Live existence and position come from DCS object APIs.
- The local development `mist.lua` is the signature source; the wiki, the bundled PDF/doc and release files lag behind it. Check the version at the top of `mist.lua` when behavior is version-specific.

## Loading

- Development: `dofile(lfs.writedir() .. "Scripts/MissionScriptingTools/mist.lua")` before dependent code. `lfs` exists only in desanitized SSE (`dcs-sse`); distributable missions embed a known `mist.lua` version (`DO SCRIPT FILE`).
- Load MIST once, early in mission startup, before dependent scripts. Running the whole file again duplicates world handlers and scheduled work.
- There is no utility-only mode. `mistSettings.liveDBLevel` (file-local table at the top of `mist.lua`, default `3`) sets only live tracking: `0` off, `1` `aliveUnits`, `2` also `deadObjects`, `3` also `removedAliveUnits`. Changing it, removing `mist.init()` or extracting helpers means maintaining a fork of `mist.lua`.

## Choosing functions

- **Scheduling and events:** `mist.scheduleFunction`, `mist.removeFunction`, `mist.addEventHandler`, `mist.removeEventHandler` (behavior: [Scheduling and events](#scheduling-and-events)).
- **Dynamic groups and statics:** `mist.dynAdd`, `mist.dynAddStatic`, `mist.respawn*`, `mist.clone*`, `mist.teleport*`, and `mist.spawnRandomizedGroup` create or relocate mission objects while feeding MIST's databases.
- **Group/mission data:** `mist.getGroupData`, `mist.getCurrentGroupData`, `mist.getGroupTable`, `mist.getGroupPoints`, `mist.getGroupRoute`, `mist.getPayload`, `mist.getGroupPayload`, `mist.getLeadPos`, and `mist.getUnitSkill` expose editor or current group data.
- **Unit-set selection:** `mist.makeUnitTable` expands MIST selectors; `mist.getUnitsByAttribute` and `mist.getGroupsByAttribute` filter by attributes.
- **Zones, shapes, and searches:** `mist.getUnitsInZones`, `mist.getUnitsInMovingZones`, `mist.getUnitsInPolygon`, `mist.pointInZone`, `mist.pointInPolygon`, `mist.shape.*`, and `mist.searchArea` wrap common spatial queries.
- **Dead scenery/objects:** `mist.getDeadMapObjectsFromPoint`, `mist.getDeadMapObjsInZones`, and `mist.getDeadMapObjsInPolygonZone` query MIST's death tracking.
- **Path geometry:** `mist.getPathLength`, `mist.getPathInSegments`, `mist.getPointAtDistanceOnPath`, `mist.projectPoint`, and `mist.lineSimplify` measure, sample, project, or simplify paths.
- **Random points and terrain:** `mist.getRandPointInCircle`, `mist.getRandomPointInZone`, `mist.getRandomPointInPoly`, `mist.isTerrainValid`, and `mist.terrainHeightDiff` support placement checks.
- **Routing and movement:** `mist.goRoute`, `mist.ground.buildWP`, `mist.fixedWing.buildWP`, `mist.heli.buildWP`, `mist.ground.patrol*`, `mist.groupToPoint`, and `mist.groupToRandom*` build and assign routes.
- **Trigger flags:** `mist.flagFunc.*` continuously evaluates units in zones/polygons, LOS, dead map objects, or group alive percentages and updates a DCS user flag. Most support `stopflag`, `interval`, and `toggle`.
- **F10 marks and drawings:** `mist.marker.add`, `remove`, `get`, `setDefault`, `drawZone`, and `drawShape` manage map marks/markup and mirror them in `mist.DBs.markList`.
- **Coordinates and reporting:** `mist.tostring*`, `mist.get*MGRS/LL/BR*`, `mist.msg*`, and heading/orientation helpers convert or report positions and flight data.
- **Vectors and conversions:** `mist.vec.*` handles vector arithmetic; `mist.utils.*` handles Vec2/Vec3/WP conversion, units, distance, direction, copying, rounding, colors, and serialization.
- **Time:** `mist.time.*`, `mist.getMilString`, `mist.getClockString`, and `mist.getDateString` convert mission time/date values.
- **Debugging:** `mist.debug.*` changes logging settings and dumps globals, DBs, groups, types, or weapons. File-writing helpers require the relevant sanitized libraries to be restored.
- **Hex grids:** `mist.hex.*` maps DCS world points to pointy-top hex cells, traverses the grid, creates stable keys, draws F10 polygons and runs `aStar` path searches ([Hex grids](#hex-grids)).
- Signatures in the local source:

```text
rg -n "^\s*(function\s+mist(\.[A-Za-z0-9_]+)+\s*\(|mist(\.[A-Za-z0-9_]+)+\s*=\s*function\s*\()" "$USERPROFILE/Saved Games/DCS/Scripts/MissionScriptingTools/mist.lua"
rg -n "function\s+mist\.hex\.|mist\.DBs\.|mist\.addEventHandler|world\.addEventHandler" "$USERPROFILE/Saved Games/DCS/Scripts/MissionScriptingTools/mist.lua"
```

- Source defects in MIST 4.6.135: the `exact` branch of `mist.getPathInSegments` is unimplemented, `mist.getPointAtDistanceOnPath` contains an undefined reference, and `mist.getValidRandomPoint` is empty.

## Scheduling and events

- `mist.scheduleFunction` runs once or repeatedly with an optional stop time and wraps callbacks in `pcall`; `mist.removeFunction` cancels by the returned ID.
- `mist.addEventHandler(fn)` wraps `fn` in an `onEvent` table, registers it with `world.addEventHandler` and returns a numeric ID for `mist.removeEventHandler(id)`. The callback receives only the DCS event table and runs without `pcall`.
- MIST batches and delays birth processing because DCS objects are not fully accessible inside the event callback, so database updates lag behind events. `mist.main()` services scheduled functions and advances DB-update coroutines at lower rates.

## Databases

- Mission/editor data: `missionData`, `navPoints`, `zonesByName`/`zonesByNum`, `drawingByName`/`drawingIndexed`, `spawnsByBase` (mission metadata, trigger zones, ME drawings, nav points, initial spawn locations).
- Indexed object views: `units`, `unitsByName`, `unitsById`, `unitsByCat`, `unitsByNum`, `groupsByName`, `groupsById`. Birth events and MIST dynamic spawning update them asynchronously: a just-spawned object appears later.
- Editor snapshots: the `MEunits*` and `MEgroups*` tables, deep copies from initialization.
- Player slots: `humansByName`/`humansById` index the configured player/client slots. `activeHumans` stays empty in 4.6.135 (its handler is commented out); live players come from `coalition.getPlayers()`.
- Live lifecycle: `aliveUnits` (runtime unit objects, current positions), `deadObjects` (dead/crashed units, statics and scenery where data can be recovered), `removedAliveUnits` (units dropped from `aliveUnits`, for death correlation).
- Runtime and map state: `dynGroupsAdded` (DB entries added at runtime), `markList` (MIST and player F10 marks), `const` (lookup data).
- Use `ME*` tables for original templates and routes, the others for MIST's current view, and `Unit.getByName`/`Group.getByName` where existence or position must be current. `mist.getLastDBUpdateTime()` coordinates cached selectors with dynamic spawns. Keep application data in own tables keyed by stable names/IDs; deep-copy DB entries before changing them.

## Hex grids

- `mist.hex.*` maps DCS world points to pointy-top hex cells (cube coordinates), traverses and path-searches the grid, creates stable cell keys and draws F10 polygons; tile state (owners, scores) lives in the mission's own tables keyed by `mist.hex.hash(cell)`.
- API: `rg -n "function\s+mist\.hex\." mist.lua`. Coordinate mapping, radius, direction indexing and F10 drawing rules: header of `examples/draw-airbase-ownership-hexes.lua`; all hex examples: `examples/draw-*hex*.lua`.

## With MOOSE or other frameworks

- MIST and MOOSE have no required load order; load each once before the scripts that use it.
- Event handlers and `Controller:setTask` ownership across frameworks: `dcs-sse` (Events, AI tasking).

## Where

- Local checkout (development branch): `$USERPROFILE/Saved Games/DCS/Scripts/MissionScriptingTools/mist.lua`; upstream `https://github.com/mrSkortch/MissionScriptingTools/tree/development`.
- Per-function documentation (lags the source): `https://wiki.hoggitworld.com/view/Mission_Scripting_Tools_Documentation`.
- Examples: `examples/`, each with a purpose header (`rg -n -m1 "^-- " examples`).

## Routing

- SSE APIs, sanitization, events, AI tasking: `dcs-sse`.
- MOOSE: `dcs-moose`.
