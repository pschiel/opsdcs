---
name: dcs-sse
description: |
  Load for DCS mission scripting (SSE: DO SCRIPT, Lua inside missions): object and singleton APIs, events, timers, spawning, AI tasking, zones, flags, F10 menus, persistence, sanitization, plus tested example scripts and AI task fixtures (examples/task-*.lua).
---

## Model

- SSE is the user mission-scripting Lua state, created per mission and destroyed at mission end. Code enters through ME `DO SCRIPT` / `DO SCRIPT FILE`, the AI `Script` command, or `a_do_script(...)` from the internal `mission` state.
- It is sanitized by `$DCS_GAME_ROOT/Scripts/MissionScripting.lua`; the removed globals are in the `references/stubs/sse.lua` header.
- API: globals `env`, `trigger`, `world`, `coalition`, `timer`, `land`, `atmosphere`, `missionCommands`, `coord`, `net` and the object classes (`Unit`, `Group`, `StaticObject`, `Airbase`, `Weapon`, `Controller`).
- `env.mission` is the authored `.miz` data; live state comes from the object APIs.
- Loops and recurring work run through `timer.scheduleFunction`; reactions to world events through `world.addEventHandler`.
- The internal `mission` state (`a_*`/`c_*`, `dcs-mission`) is a separate state, not SSE.
- Baseline is MP-safe code. Code that needs a player's cockpit, GUI or Export state works only in SP, where SSE runs in the player's process; on an MP server it reaches only the server. `world.getPlayer()` returns the player in SP.
- Log with `env.info`/`env.warning`/`env.error` or `log.write` to `Saved Games/DCS/Logs/dcs.log`; `trigger.action.outText(...)` for in-game messages.

## Sanitization

- The stock block in `Scripts/MissionScripting.lua` removes `os`, `io`, `lfs`, `require`, `loadlib`, and `package`; desanitize by commenting out the lines trusted mission code needs, then restart DCS.
- DCS update or repair restores the file.
- Desanitization gives mission Lua file, process and module access: only for trusted missions and servers; restore it before running untrusted missions or joining untrusted servers.

## Delivering code

- `DO SCRIPT` runs inline code from a trigger; `DO SCRIPT FILE` embeds the file into the `.miz` on upload, so a changed source file needs a re-upload.
- For host-side iteration, a `MISSION START` `DO SCRIPT` can `dofile(...)` an external file. `dofile` works without desanitization; relative paths resolve from the DCS install working directory, absolute paths work too. The file must exist on the machine running the mission and is not portable mission content.
- AI waypoints and Triggered Actions run Lua through the commands `Script` (`params.command` = Lua code) and `ScriptFile` (`params.file`), wrapped in `WrappedAction` (ME: Perform Command → Script / Script File; `references/stubs/ai-tasking.lua`).
- Hooks can inject SSE code into every mission without editing the `.miz` (`dcs-hooks`); this overlays all missions, so gate it by mission.
- From the internal `mission` state, `a_do_script(...)` / `a_do_script_file(...)` run SSE code. `a_do_script` drops the final return value and shifts the rest by one slot: end the wrapped code with a trailing `nil` to extract returns. An uncaught error logs `Mission script error` and opens a blocking dialog instead of returning through `a_do_script`; remote tooling catches errors inside the SSE chunk.

## Timers

- ME trigger evaluation is coarse; `timer.scheduleFunction(fn, arg, modelTime)` handles sub-second timing (speech playback, short polling). It calls `fn(arg, modelTime)` once at that model time; a returned number reschedules it for that time, `nil` stops it.
- An error in `fn` ends the loop: DCS does not reschedule it. Schedule the next tick before risky work or catch errors in the body.

## Events

- `references/stubs/events.lua` catalogs `world.event` IDs and SP payload shapes.
- At `S_EVENT_UNIT_LOST` and `S_EVENT_DEAD` time, a destroyed scenery initiator reports `Object.isExist(...) == false`, while `getPoint()` and `getPosition()` still return its destruction position; process scenery deaths without requiring `isExist()`.
- Client aircraft on a dedicated server: a hit or a hard landing can drop `getLife()` to 1 without any event; then `isExist()` and `isAlive()` return false, `isDead()`/`isBroken()` true and `Unit.getByName` nil, while the player keeps flying, taxiing and starting engines and `getPoint()`, `getVelocity()`, `inAir()` and `coalition.getPlayers()` still work. A ground crew repair restores the unit. Real losses fire their events (destroyed: `S_EVENT_PILOT_DEAD`, `S_EVENT_UNIT_LOST`, `S_EVENT_CRASH`; ejection: `S_EVENT_UNIT_LOST`, `S_EVENT_EJECTION`), so end per-player state on events, not on `isExist()`.
- AI cargo load/unload and sling hookup fire no world event (SP): check `Unit:getCargosOnBoard()` for internal cargo, and compare external `StaticObject:getPoint()` with the helicopter position and terrain height.
- Register handlers with `world.addEventHandler`: handlers from MIST, MOOSE and own code add up and run in unspecified order, so side effects on the same event must be idempotent.
- Keep the handler table to remove it (`world.removeEventHandler(handler)`) or to reload idempotently.
- Event discovery: `examples/all-events-handler.lua`, verbose payloads `examples/all-events-handler-verbose-dump.lua`.

## Classifying objects

| Step | API | Distinguishes |
| --- | --- | --- |
| 1 | `object:getCategory()` (`Object.Category`) | unit, weapon, static, base, scenery, cargo |
| 2 | `unit:getCategoryEx()` / `unit:getDesc().category` (`Unit.Category`) | airplane, helicopter, ground unit, ship, structure |
| 3 | `object:hasAttribute(name)` | roles and capabilities (`Planes`, `Artillery`, `Transport helicopters`) |
| 4 | `object:getTypeName()` / `getDesc().typeName` | exact database type (`F-16C_50`) |

- `object:getAttributes()` returns the descriptor's attributes as boolean keys, from the same classification as plugin `attribute` declarations, without the four numeric `wsType` entries. Use raw `wsType` values only where an API or data exchange requires them; `wsType` definitions: `dcs-plugin`.

## Trigger zones

- `trigger.misc.getZone(name)` returns only runtime `{ point, radius }`; quads become enclosing circles. See `TriggerZone` and authored `zone` in `references/stubs/sse.lua` for shape fields.
- Authored `{ x, y }` maps to runtime `{ x, z }`. `point.y` is not terrain height; query `land.getHeight({ x = point.x, y = point.z })`.
- Exact corners and metadata are in `env.mission.triggers.zones`. DCS spells corners `verticies`, preserves their order, and defaults quads to clockwise. Normalize winding only for consumers that require it.
- Linked authored coordinates are unit-local. `getZone()` updates center translation/rotation but keeps radius; transform local corners by the live unit pose for an exact moving quad.
- Examples: `draw-shapes-for-quad-trigger-zones.lua` handles static quads and clockwise `quadToAll`; `flag-set-on-weapon-enter-zone.lua` uses winding-independent containment. Neither supports linked quad corners.

## Spawning

- A group from `coalition.addGroup` can resolve before its units exist: retry an empty unit list a bounded number of times.
- Runtime-spawned groups get ids counting up from 1000000 and their units from 1000001; each spawned unit fires `S_EVENT_BIRTH`.
- Wait 1 model-time second after `coalition.addGroup` before `Controller:setTask`.
- Aircraft-relative placement: direction from `unit:getPosition()`, clearance from `unit:getDesc().box`.
- In SP, a mission-style aircraft unit with `skill = "Player"` seats the player immediately; MP servers do not support this: `examples/spawn-player-in-anything-sp.lua`. The seated player gets the group's F10 menus when the mission has a player slot; in a mission without one, F10 items added after the seating (any scope) do not reach the radio menu.
- Dynamic-spawn aircraft follow the owning airbase's warehouse stock, which does not change with base ownership: synchronize it at mission start and from an ME `ON BASE CAPTURED` trigger (`examples/sync-dynamic-spawn-aircraft-stock.lua`).

## AI tasking

- `references/stubs/ai-tasking.lua` is the task and command catalog: IDs, table shapes, typed fields, defaults, units. `dcs-mission` owns ME roles, action families, Waypoint and Triggered Actions.
- `weaponType` masks: `weaponTable` in the ME source; `me_action_param_panels.lua` shows the weapon choices per group and task:

  ```text
  rg -n "weaponTable =|weaponItem\(" "$DCS_GAME_ROOT/MissionEditor/modules/me_action_db.lua"
  ```
- `Controller:setTask(task)` replaces the current tasking, whichever script or framework calls it: give each group's spawn, routing and tasking one owner; `Controller:pushTask(task)` puts an interrupting task on top of the stack; `popTask`, `resetTask` and `hasTask` manage the stack.
- A `Mission` route moving a group to X needs two points: `route.points[1]` = WP0 at the group's start position, `route.points[2]` = WP1 at X.
- Waypoint actions belong in `route.points[i].task.params.tasks` (`ComboTask`).
- `Controller:hasTask()` reports an assigned task, not active work: it stays `true` for an idle group at its final waypoint.
- Immediate commands: `Controller:setCommand(command)`; options: category-specific `Controller:setOption(optionId, value)`. `WrappedAction` places commands/options inside task lists only.
- `trigger.action.pushAITask(group, index)` / `setAITask(group, index)` run an ME Triggered Action; `index` is its one-based position in the group's current list and changes when the list is edited.
- Enroute attack and FAC tasks act only on targets the AI detects (sensors, line of sight, terrain masking: `dcs-mission`); ROE and options can stop a task.
- Task IDs and parameter names are case-sensitive; parameters ending in `Id` take numeric mission/runtime IDs: resolve live groups and units first.
- AI task tests start from a fixture: `rg -l "<TaskId>" examples -g "task-*.lua"`. Run it, or change only the unit type and the parameters under test; it carries required unit fields (`ropeLength`), waypoint types and task parameters. Write a new task script only when none matches.

## Terrain and airbases

- `land.getSurfaceType(vec2)` returns a numeric `land.SurfaceType` (`terrain-detect-hover-surface.lua`). GUI `Terrain.GetSurfaceType(x, y)` returns a string with other classes: on a runway SSE returns `RUNWAY` (`5`), GUI `"land"`.
- `Airbase.getPoint()` returns the runtime center, which can differ from the ME airdrome `reference_point`. `Airbase.getRunways()` returns `position`, `course`, `length` and `width`; `Airbase.getParking(false)` returns terminal positions and indices without the GUI stand dimensions.

## Random numbers

- `math.random` works in SSE; `math.randomseed` is missing there (present in GUI, Export and the internal `mission` state). Seeded generator: `../dcs-lua/examples/seeded-lcg-random.lua`.

## Persistence

- DCS mission-state persistence (`.miz`/`.sav`): `world.setPersistenceHandler(...)` and `world.getPersistenceData(...)` (`Scripts/World/PersistenceHandlers.lua`, loaded by `Scripts/ScriptingSystem.lua`); opt-in, saves only what registered handlers return. A restored mission is not an exact snapshot: group routes are lost or recreated. Example: `persistence-using-native-handler.lua`.
- Runtime user flags are not written into the saved mission; `mission.trig.flag` is trigger evaluation state.
- Sharing flags across campaign transitions, mission rotation or unrelated missions needs file I/O (desanitized `io`): `persistence-store-flags-in-file.lua`.

## SP-only bridges

- In SP, SSE reads the local cockpit through `net.dostring_in("export", ...)`: `examples/read-cockpit-state-from-sse-sp.lua`.
- `Unit:getSensors()` reports installed sensor capabilities, not live sensor data; controller detections are simulation-level, not player avionics state.

## Where

- Stubs: `references/stubs/sse.lua` (API), `events.lua` (events), `ai-tasking.lua` (tasks and commands).
- Examples: `examples/`, each with a one-line purpose header (`rg -n -m1 "^-- " examples`); `task-*.lua` are AI task fixtures whose `-- Task types:` line names the task IDs.
- Install sources: `$DCS_GAME_ROOT/Scripts/MissionScripting.lua` (sandbox), `Scripts/ScriptingSystem.lua` (API bootstrap), `Scripts/World/EventHandlers.lua` (event dispatch), `Scripts/World/PersistenceHandlers.lua` (persistence), `Scripts/rtsScripting.lua` (world-event and task usage).
- Debugger: `../dcs-lua/references/debugging.md` (SSE needs `package`/`require` desanitized).

## Routing

- ME, `.miz`, triggers, Waypoint/Triggered Actions: `dcs-mission`.
- Environments, bridges, paths: `dcs-lua`.
- Running code in a live mission: `dcs-opsdcs-api`.
- Hook-based injection: `dcs-hooks`.
- MIST: `dcs-mist`; MOOSE: `dcs-moose`.
- `wsType` and plugin attributes: `dcs-plugin`.
