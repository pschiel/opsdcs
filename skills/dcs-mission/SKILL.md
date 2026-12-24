---
name: dcs-mission
description: |
  Load for DCS Mission Editor and .miz work: mission file structure, triggers and flags, zones, groups, routes and waypoint actions, AI task concepts, templates, CLIENT/PLAYER slots, logistics rules, and live Mission Editor automation.
---

## Model

- A mission is a `.miz` zip archive (read with `minizip`); its `mission` entry is a Lua table with coalitions, countries, groups, units, routes and triggers ([Packaging](#packaging-the-miz)).
- Three layers:
  1. Authored data: SSE sees the `mission` and `warehouses` entries as `env.mission` and `env.warehouses`.
  2. The internal `mission` state evaluates the compiled triggers (`a_*` actions, `c_*` conditions); stub `references/stubs/mission.lua`.
  3. SSE, the mission scripting the author writes (`dcs-sse`).
- The Mission Editor runs in the GUI Lua state (`me_*` modules). It saves authored trigger rules in `trigrules` and regenerates the compiled `trig.conditions`, `trig.actions`, `trig.func`, `trig.events` and `trig.funcStartup` from them: edit the authored rules, because a save overwrites compiled-field edits.
- AI behavior is authored per group: Mission Task role → route → ordered Waypoint Actions; Triggered Actions are a separate list.
- Player slots: `PLAYER` (SP) and `CLIENT` (MP).

## Editing a mission

- The open editor document lives in the GUI state, not in SSE or the internal `mission` state. Live editor control (open, create, author, save, run, return from Debriefing): load `../dcs-opsdcs-api/examples/gui-live-control.lua` in the `gui` env (`dcs_control.py lua --env gui`); its functions and comments hold the editor calls.
- Airbase runway and stand geometry as editor trigger zones: `examples/me-draw-airbase-geometry.lua`.
- AI action inventory of the installed DCS: `require("me_action_db")` in the GUI state (`ActionId`, `actionsData`); parameter panels add context-dependent fields.

## Placing groups

- Group `NAME` and `UNIT NAME` are trigger targets: keep them unique.
- Visibility and activation: `HIDDEN ON MAP`, `HIDDEN ON PLANNER`, `VISIBLE BEFORE ACTIVATION`, `LATE ACTIVATION`, `GAME MASTER ONLY`.
- User group templates persist in `$USERPROFILE/Saved Games/DCS/MissionEditor/templates.lua`. ED group templates, including complete SAM battery compositions and spacing, are in `$DCS_GAME_ROOT/MissionEditor/data/scripts/templates.lua` (read the installed file; it changes between versions). Simpler generated compositions: `$DCS_GAME_ROOT/Scripts/GeneratedTasks/modules/airdefence_*.lua`, `MissionEditor/data/MissionGenerator/GeneratorData/combathelpers.lua`.
- A SAM battery's required elements must be in one vehicle group. Component chains (SR/TR/LN/CP), ME ring colors, engagement ranges, azimuth limits: `references/sam-sites.md`.

## Routes and timing

- `route.points[1]` is WP0, the group's start; moving to X needs WP1 at X. Put arrival actions on their destination waypoints (e.g. WP1 pickup, WP2 drop-off). Lua table shape: `dcs-sse`.
- `GS` lock forces the leg speed from the previous waypoint; `ETA/Fix Time` lock forces arrival/start time, otherwise ETA is computed. Invalid ETA/speed combinations show red validation and cause save/close errors.
- A start-waypoint ETA after mission start delays a spawn without triggers. For activation at an unknown time, set a far-future start ETA (e.g. day 100) and activate by trigger.

## AI behavior

- Waypoint action families:
  - **Perform Task**: current behavior (attack, follow, orbit, land, FAC assign, …).
  - **Start Enroute Task**: ongoing search/engage/support while moving along the route.
  - **Perform Command**: immediate command or state change (frequency, run script, switch waypoint, invisibility, immortal, EPLRS, transmission).
  - **Set Option**: behavior rules (ROE, threat reaction, radar, ECM/chaff/flare, RTB, attack restrictions, radio usage).
- Ground Alarm State controls readiness, ROE controls firing, Hold keeps position at a waypoint. The Mission Task (group role) filters the available actions and sets AI defaults; availability also depends on group category, unit attributes, coalition, waypoint position and installed content.
- Waypoint Actions run in order when the group reaches the waypoint; a task whose start condition fails then is skipped. Triggered Actions are a waypoint-independent list that triggers invoke with `AI TASK PUSH` or `AI TASK SET`, interrupting or replacing current behavior.
- Start conditions decide whether a task begins; stop conditions end it by duration, flag/script condition, time, or (supported enroute tasks) a later waypoint. Commands and options apply immediately; options keep affecting behavior while other tasks run.
- Traps:
  - Start Enroute attack tasks (Search Then Engage*) act only on detected targets; failed detection is the common reason they seem broken.
  - During attacks, ROE takes precedence over Reaction to Threat.
  - Switch/Go To Waypoint skips all actions and options of the skipped waypoints.
  - Orbit also ends at Bingo fuel.
  - AI taxi routing follows the active runway; a surface headwind above `6 kt` influences it; some airfields are fixed or bugged.
- Group categories: aircraft and helicopters have the full stack (search/engage enroute, escort, follow, FAC, orbit, refuel). Naval groups have Perform Task, commands and options but no Enroute tasks. Ground groups: FAC, fire at point, hold, go to waypoint, commands/options; transport and embark need explicit infantry setup.
- FAC/JTAC:
  - Airborne FAC (AFAC) needs a BLUE air group.
  - FAC Assign Group gives the designated target group with full awareness; FAC and FAC Engage Group as Enroute tasks depend on detection (LOS, weather, terrain).
  - JTAC nine-line lines 1–3 need a same-coalition Initial Point more than 9,250 m and less than 27,750 m from the target (nominal 5–15 NM).
  - Ground FAC reports `problem: no LOS` without line of sight. Smoke and laser designation need an armed/designator-capable unit; datalink needs EPLRS-capable units and settings.
- Task tables, controller calls and Triggered Actions from Lua: `dcs-sse`; AI task tests start from its `examples/task-*.lua` fixtures.

## Triggers and zones

- Compiled actions and conditions use predicate names such as `a_set_flag`, `c_time_since_flag`, `a_set_ai_task`; `DO SCRIPT` / `DO SCRIPT FILE` compile to `a_do_script(...)` / `a_do_script_file(...)`. Saved `trig` fields: `env.mission.trig` in `../dcs-sse/references/stubs/sse.lua`.
- **CARGO IN ZONE** tests for unhooked cargo inside the zone (predicate `c_cargo_unhooked_in_zone`).
- Zone shapes and runtime access: `dcs-sse` (Trigger zones).

## Logistics

- FARP support vehicles serve within ~150 m of the FARP center; heliport types and service objects: `references/farp-service-objects.md`.
- Ground ammo resupply uses supply vehicles within ~200 m as warehouse sources; units outside the radius are not resupplied.
- Helicopter repair at a FARP or airfield starts ~3 minutes after rotor stop.
- A destroyed airfield tower removes the radio service request path; a mobile command post restores comms.
- `trigger.action.setUnitInternalCargo(unitName, mass)` and the ME action set internal cargo mass without cargo objects (passengers, rescued pilots, abstract inventory).

## Players and multiplayer

- `X: COCKPIT...` actions and conditions act on the local player cockpit: SP only.
- The Failures tab exists only for a `PLAYER` unit; changing the unit away from `PLAYER` resets its failures.
- MP player slots are `CLIENT` units; the ME offers Client on every unit of a flyable group, Player only on unit 1. A `CLIENT` group exists once a client spawns into it: before that, `Group.getByName` returns nil and ME "group dead" is true, also for AI units in that group. The group stays alive while any slot is occupied, including by a dead player, and is dead once the last occupant leaves.
- Several `CLIENT` aircraft can share a group. Its F10 group menus (`missionCommands.addCommandForGroup`) then appear for every pilot of the group, and the callback does not say who clicked; `coalition.getGroups()` lists the group once per unit spawned into it. Use one `CLIENT` aircraft per group when scripts need per-player menus or iterate groups.
- An AI unit in a `CLIENT` group spawns with the first client, is not respawned when a client respawns, and disappears without a `DEAD` or `UNIT_LOST` event when the last client leaves.
- A `CLIENT` unit exists only while its slot is occupied: initialize player logic when the unit exists.
- Dynamic Spawn client slots get runtime IDs from `1000000` upward.
- Campaign Builder stage transition by score: `<=49` back one stage, `50` stay, `>=51` advance.

## Packaging the `.miz`

- Entries: `mission`, `options`, `theatre`, `warehouses`, `l10n/DEFAULT/dictionary`, `l10n/DEFAULT/mapResource`. A mission saved right after terrain selection has exactly these six: `$OPSDCS_ROOT/Missions/Empty/<Terrain> - Empty.miz` (e.g. `Missions/Empty/Caucasus - Empty.miz`), the base for spawns and injected scripts.
- DCS loads a `.miz` that contains only the `mission` entry; `env.mission.theatre` selects the terrain. Without `warehouses`, the terrain airbases start without fuel; the editor-saved `warehouses` entry holds their default stock. To move an empty mission to another terrain, change only `theatre`.
- SSE sees `env.mission` and `env.warehouses`. `options` is not in SSE; the internal `mission` state has an `options` global, and GUI code uses `DCS.getMissionOptions()`. The `theatre` entry duplicates `env.mission.theatre`; terrain selection also sets the default date, map center, coalition bullseyes and terrain-airbase warehouse IDs.
- `env.mission` is authored data: runtime-created or destroyed objects come from SSE object APIs.
- Keep the `warehouses` entry when repacking: it holds the authored warehouse settings and inventory.
- Put added files in a top-level folder outside `l10n/` (`scripts/`, `sounds/`); ME saves keep them and drop unreferenced files at the archive root.
- A mission with `signature.bin` is signed and read-only in the ME; keep `signature.bin` and `manifest.json` when round-tripping it.

## Where

- Stub: `references/stubs/mission.lua` (internal `mission` state).
- References: `references/sam-sites.md` (SAM sites), `references/farp-service-objects.md` (FARP services).
- Install sources (`$DCS_GAME_ROOT/MissionEditor/modules/` unless noted):
  - `me_action_db.lua`: AI action/task database; `me_action_edit_panel.lua`, `me_action_param_panels.lua`, `me_action_condition.lua`: task wrappers, context-added parameters, start/stop conditions.
  - `me_trigrules.lua`, `me_predicates.lua`: trigger actions and conditions.
  - `me_mission.lua`: authoring, serialization, `.miz` load (`extractMission`, mission table restored in an isolated env); `me_exportToMiz.lua`: chunk writes.
  - `me_map_window.lua`, `me_toolbar.lua`: live map, selection, placement, toolbar; `me_draw_panel.lua`: drawing primitives; `me_terrainDATA.lua`, `me_parking.lua`: terrain/airdrome and stand data.
  - `$DCS_GAME_ROOT/Scripts/GeneratedTasks/modules/*.lua`: generated group/route/task examples.

## Routing

- Mission Lua, task tables, zones and airbases at runtime, persistence: `dcs-sse`.
- Environments and bridges: `dcs-lua`.
- Running and controlling DCS: `dcs-opsdcs-api`.
- Hook-based injection across missions: `dcs-hooks`.
