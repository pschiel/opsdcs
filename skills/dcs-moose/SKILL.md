---
name: dcs-moose
description: |
  Load for mission scripts that use MOOSE (Moose_.lua or source): loading builds, class and wrapper model, _DATABASE, events, SCHEDULER/TIMER/FSM, SPAWN, SET_* collections, high-level Functional/OPS modules (CTLD, CSAR, AIRBOSS, RANGE, …), and source lookup.
---

## Model

- MOOSE is an SSE class framework. Classes are global tables inheriting from `BASE` and are not namespaced: `SPAWN:New(...)`, not `Core.Spawn:New(...)`. Class and singleton names (`BASE`, `EVENTS`, `GROUP`, `SPAWN`, `SET_GROUP`, `_DATABASE`, …) are globals: custom code uses other names.
- Loading runs `Modules.lua` (utilities, core, wrappers, functional, OPS, shapes, sound, navigation in dependency order), then `Globals.lua`, which creates in order `_EVENTDISPATCHER` (the single MOOSE world-event handler), `_SCHEDULEDISPATCHER` (owner of all MOOSE schedules), `_DATABASE` (mission templates and wrapper registries) and `_SETTINGS`, then registers trigger zones and airbases.
- Loading starts no polling loop: timers start when instances create schedulers, delayed FSM events, detection loops or OPS status loops.
- Wrappers (`GROUP`, `UNIT`, `CLIENT`, `STATIC`, `AIRBASE`, `WEAPON`, `COORDINATE`) add lifecycle checks and helpers around DCS objects; they are separate values, converted with `GetDCSObject()`.
- MOOSE has no minimal or utility-only build: wrappers, task helpers and OPS classes depend on the global database, event dispatcher, schedulers and preceding classes.

## MOOSE or plain SSE

- Plain SSE is clearer for a few handlers, fixed sets, simple spawns, one-off controller tasks, menus, messages, marks and mission-specific state. MOOSE pays off for complete lifecycle systems: AIRBOSS, CTLD/CSAR, RANGE, Warehouse/logistics, persistent detection, multi-actor AI operations.
- Class families (confirm a class in `Modules.lua`; earlier layouts had top-level `AI`, `Cargo` and `Tasking` folders):
  - **Core:** inheritance/logging, events, database, sets, schedulers/timers, FSMs, spawning, zones, coordinates, menus/messages, conditions, flags, markers, goals, vectors, and A* helpers.
  - **Wrappers:** DCS objects, groups, units, clients, statics, airbases, scenery, weapons, markers, network players, warehouses/storage, and dynamic cargo.
  - **Functional:** scoring, cleanup, movement, detection/designation, RAT, range, FOX missile training, artillery, suppression, warehouse, MANTIS, SHORAD, autolase, formation, and related packaged mission systems.
  - **OPS:** AIRBOSS, recovery tanker/rescue helo, ATIS, CTLD, CSAR, AIRWING, AUFTRAG, AWACS, CHIEF/COMMANDER/LEGION, operation/target/transport/zone layers, player tasking/recce, and easy GCI/CAP/A2G orchestration.
  - **Shapes/navigation/sound:** geometric shapes, navigation points/beacons/radios/towns, radio queues, speech, SRS, and user sound.
- Use one packaged system per role (one CTLD, one CSAR, one logistics implementation).

## Loading

- Load MOOSE once, before every script that uses its globals; mission restart is the reload boundary. A second load creates new `_EVENTDISPATCHER`, `_SCHEDULEDISPATCHER`, `_DATABASE` and `_SETTINGS` and another world event handler.
- Distributable missions: add the generated `Moose_.lua` (comment-stripped; `Moose.lua` keeps the documentation) with a `MISSION START` `DO SCRIPT FILE` trigger, then the dependent scripts. The file is embedded in the `.miz`: re-add it in the ME after replacing it. Static loading works in sanitized SSE; disk persistence, SRS process launch, sockets and profiling need the matching `os`, `io` or `lfs` APIs.
- Development from source: the dynamic loader runs `Modules.lua`, which includes every source file. Set `MOOSE_DEVELOPMENT_FOLDER` to the parent of the `Moose` source folder; the loader appends `/Moose/Modules.lua` itself:

```lua
MOOSE_DEVELOPMENT_FOLDER = lfs.writedir() .. [[Scripts/MOOSE/Moose Development]]
dofile(lfs.writedir() .. [[Scripts/MOOSE_INCLUDE/Moose_Include_Dynamic/Moose.lua]])
```

- The snippet needs `lfs` (desanitized SSE: `dcs-sse`); the loader uses `loadfile`, which the stock sandbox keeps. It reads source edits at each mission restart and turns MOOSE tracing on; static loading leaves tracing off.
- `Moose_Include_Static/Moose.lua` and `Moose_.lua` are both hybrid: when `io` is available and `MOOSE_DEVELOPMENT_FOLDER/Moose/Modules.lua` exists (unset folder: `Scripts`, relative to `$DCS_GAME_ROOT`), they load the source instead of the bundled body. Without `io` they log `MOOSE DYNAMIC INCLUDE NOT POSSIBLE` and run static. The `DYNAMIC INCLUDE START` / `STATIC INCLUDE START` marker in `dcs.log` shows which ran; a mission meant to run the bundled include must not find that `Modules.lua`.
- A successful load writes start and end markers to `dcs.log`; look for `*** MOOSE INCLUDE END ***` before diagnosing dependent scripts.

## `_DATABASE` and wrappers

- `_DATABASE` holds templates copied from `env.mission` (`Templates.Units`, `Templates.Groups`, `Templates.Statics`, client indexes) for spawning and lookup, wrapper registries (`UNITS`, `STATICS`, `GROUPS`, `CLIENTS`, `AIRBASES`) by name, and indexes for players/clients, countries, nav points, zones, warehouses/storage, OPS objects, datalink allocations and dynamic cargo.
- Initialization registers existing groups, units and statics; birth events add runtime objects; death, crash, lost and remove events clean wrappers up, partly after a short delay. MOOSE spawning registers templates and wrappers around `coalition.addGroup`, and event-driven counts and callbacks follow the spawn call later.
- A registry entry is not proof of a living object: use wrapper `IsAlive()` or a DCS lookup when existence matters now. MOOSE `FindByName` methods return wrappers, `Group.getByName`/`Unit.getByName` DCS objects; each has its own method set.
- Keep application state in own tables keyed by stable names/IDs. Keep the ME template a repeated spawn depends on.

## Events

- `_EVENTDISPATCHER` is registered with `world.addEventHandler`; objects deriving from `BASE` subscribe with `object:HandleEvent(EVENTS.EventName[, callback])` and leave with `object:UnHandleEvent(EVENTS.EventName)` or `object:EventRemoveAll()`. Without a callback MOOSE calls `OnEvent<EventName>(self, EventData)`.

```lua
local handler = BASE:New()

function handler:OnEventDead(eventData)
  if eventData.IniUnitName then
    env.info("MOOSE dead: " .. eventData.IniUnitName)
  end
end

handler:HandleEvent(EVENTS.Dead)
```

- Event data is the DCS event enriched with MOOSE wrappers and normalized initiator, target, weapon, place, player, marker, cargo and zone fields where the event has them. MOOSE adds synthetic events; names and fields: `Core/Event.lua`.
- Callbacks run under `xpcall` and log a traceback when the debug library is available.
- Event priority sets subscriber order; `_DATABASE` subscribes early, so wrappers exist before ordinary birth handlers run.

## Scheduling, timers, FSM

`SCHEDULER` (`Core/Scheduler.lua`, `Core/ScheduleDispatcher.lua`) uses the central `_SCHEDULEDISPATCHER` and can own several schedule IDs:

```lua
local heartbeat = SCHEDULER:New(nil, function()
  MESSAGE:New("Heartbeat", 5):ToAll()
end, {}, 10, 60)
```

- With a MOOSE master object the scheduler is weakly retained and follows that object's lifetime; with a `nil` master it stays alive until stopped: keep a reference to stop it.
- A callback error or an explicit `false` return stops repetition; any other return, `nil` included, continues.
- `Start`, `Stop` and `Remove` take a schedule ID; `Stop` keeps the metadata for a restart, `Remove` deletes it. Repeat randomization is centered around the repeat interval.
- `TIMER` wraps `timer.scheduleFunction` directly with less overhead; its callback has no error protection.

FSM (`Core/Fsm.lua`):

- `FSM:New()` starts in state `none`. `AddTransition(from, event, to)` creates synchronous `fsm:Event(...)` and delayed `fsm:__Event(delay, ...)` methods; `from` is a state, a list of states or `*`, and `to == "*"` keeps the current state.
- Callbacks `OnBeforeEvent`, `OnLeaveState`, `OnAfterEvent`, `OnEnterState` receive `(From, Event, To, ...)`. Returning exactly `false` from `OnBefore`/`OnLeave` cancels the transition; a handler error is logged and does not cancel it.
- A negative delay deduplicates that event while it is queued; positive delays queue every call.
- High-level classes and live `SET_*` collections derive from FSM: their `OnAfter...` methods are state-machine callbacks, not DCS world events.

## `SPAWN`

`SPAWN:New("Template Name")` resolves an ME group template; a missing template raises an error.

```lua
local capSpawn = SPAWN:New("CAP Template")
  :InitLimit(24, 8)
  :OnSpawnGroup(function(group)
    group:OptionROEWeaponFree()
  end)

capSpawn:SpawnScheduled(120, 0.4)
```

- Generated names are `Prefix#nnn` for groups and `Prefix#nnn-uu` for units: template group names contain no `#`. `InitKeepUnitNames` keeps ME unit-name prefixes and still adds suffixes.
- `NewFromTemplate` takes an in-memory template; with automatic naming off, the caller supplies globally unique group and unit names.
- `InitLimit(maxAliveUnits, maxGroups)` limits alive units and the lifetime group count; a spawn blocked by the limits returns `nil`. Spawn alive counts follow events.
- `SpawnScheduled` raises intervals below 15 seconds to 15 seconds.
- `OnSpawnGroup` runs after a short delay, so birth handling has created the wrappers.
- `InitCleanUp` is for air groups: it also removes groups that stand still on purpose.

## `SET_*`

`SET_GROUP`, `SET_UNIT`, `SET_CLIENT`, `SET_PLAYER`, `SET_STATIC`, `SET_AIRBASE`, zone, OPS, scenery and dynamic-cargo sets are filtered wrapper collections.

```lua
local redArmor = SET_GROUP:New()
  :FilterCoalitions("red")
  :FilterCategoryGround()
  :FilterStart()

function redArmor:OnAfterAdded(From, Event, To, objectName, group)
  env.info("MOOSE set added: " .. objectName)
end
```

- `FilterOnce()` scans `_DATABASE` once; `FilterStart()` seeds the set and subscribes to birth/destruction events for live membership until `FilterStop()`. Each `FilterStart()` set adds subscriptions: build live sets once, not in a scheduler. `Flush()` only formats the contents for output.
- Live sets emit FSM `Added`/`Removed` events (`OnAfterAdded`/`OnAfterRemoved`), not DCS `Dead` callbacks. A group set removes a group when its last unit is gone.
- `FilterPrefixes` matches Lua patterns with `-` escaped automatically; `FilterSetRegex(true)` switches to plain-text matching. Functional filters combine with AND and are evaluated at the initial scan and at birth.
- Zone filters of live sets are polled every `SET_GROUP:FilterZoneTimer(seconds)` (default 30 s); keep it at 10 s or more.
- `GROUP:IsPartlyInZone()` means some units inside and some outside; arrival checks use `IsAnyInZone()` or `IsPartlyOrCompletelyInZone()`.
- Set iteration is synchronous: large `ForEach` scans in frequent timers or events block the mission frame.

## Logging and profiling

- `BASE:I(...)` and `BASE:E(...)` write normal and error entries through `env.info`; `BASE:F/F2/F3` and `BASE:T/T2/T3` are trace-gated.
- Tracing: `BASE:TraceOn`, `TraceOff`, `TraceLevel`, `TraceAll`, `TraceClass`, `TraceClassMethod`; restrict it by class/method in busy missions (dynamic loading turns it on).
- `PROFILER.Start(...)` uses `debug.sethook`, writes report/CSV files under Saved Games `Logs`, needs file/time APIs and costs significant CPU: only for profiling sessions.

## Where

- Local source checkout: `$USERPROFILE/Saved Games/DCS/Scripts/MOOSE` (tree `Moose Development/Moose`, manifest `Modules.lua`); generated includes: `$USERPROFILE/Saved Games/DCS/Scripts/MOOSE_INCLUDE`. The source is the signature truth for source-loaded development; generated docs, guides and includes can be at other revisions.
- Revisions of the checkout and of the include a mission loads; `MOOSE_INCLUDE` is rebuilt separately and can expose older APIs than the source:

```text
git -C "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE" status --short --branch
git -C "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE" describe --tags --always --long
rg -n -m 1 "MOOSE GITHUB Commit Hash ID" "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE_INCLUDE"
```

- Source lookups:

```text
rg -n "__Moose.Include" "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE/Moose Development/Moose/Modules.lua"
rg -n "^\s*function\s+SPAWN[:.]" "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE/Moose Development/Moose"
rg -n "^\s*UTILS\.[A-Za-z_][A-Za-z0-9_]*\s*=\s*function" "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE/Moose Development/Moose" --glob '*.lua'
rg -n "^([A-Z][A-Z0-9_]*)\s*=\s*\{|@module\s" "$USERPROFILE/Saved Games/DCS/Scripts/MOOSE/Moose Development/Moose"
```

- Generated API docs per module: `https://flightcontrol-master.github.io/MOOSE_DOCS/Documentation/<Module>.html` (e.g. `Core.Spawn`, `Core.Set`, `Core.Event`, `Core.Scheduler`, `Core.Fsm`, `Core.Database`); develop branch: `MOOSE_DOCS_DEVELOP`. GitHub: `https://github.com/FlightControl-Master/MOOSE`; links: the checkout's `README.md`.
- Guides: the checkout's `docs/` (`docs/index.md`: overview, beginner, advanced, developer/build); `docs/archive/` is historical, with an old class-directory layout.
- Examples: `examples/`, each with a purpose header (`rg -n -m1 "^-- " examples`).

## Routing

- SSE APIs, sanitization, events and `setTask` ownership across frameworks: `dcs-sse`.
- MIST and the MIST/MOOSE load order: `dcs-mist`.
- ME templates, triggers, `.miz`: `dcs-mission`.
