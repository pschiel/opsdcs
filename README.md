# opsdcs

**Agent skills, tools, and example mods for Digital Combat Simulator (DCS).**

Requirement: a local coding agent such as Claude Code, OpenCode, Grok Build or Codex.

With this skill set, an agent knows how DCS is put together: its Lua environments, module and cockpit stack, EDM pipeline, and mission scripting. It can also control a running DCS: start it, load missions, inject Lua, and inspect live state.

Example prompts of what you can do:

- "My script dies when the mission starts. Run it, read the log, fix it, and restart until it works."
- "Start DCS and load my mission. Check whether the SAM site can actually see the player, then spawn a tanker orbit near them. Unpause and take a screenshot."
- "My suspension setup looks wrong. Get telemetry output of everything related and fix it."
- "Add a clickable switch to my cockpit that turns on a new MFD page, with a sound and a light in the Blender model."
- "Make the right wing of my aircraft take visible damage and break off when destroyed, with falling debris. Test by spawning small explosions near wing tip."
- "Scaffold a basic EFM for my aircraft mod."
- "Create a static fortification mod out of this model I downloaded."
- "Build a small CAP mission where red fighters spawn whenever blue enters this zone, with an F10 radio menu to call them off."
- "How does the F-16 cold start sequence work? Cite the manual page."

## Install

Clone the repository, open an agent in it, and ask:

```text
Set up the DCS skills
```

The agent follows the [setup guide](skills/dcs/references/setup-dcs-skills.md), reports what already exists, and asks before each change.

- Requires Windows, DCS World and Python; the agent installs the other tools.
- Setup sets `OPSDCS_ROOT` and `DCS_GAME_ROOT`, used by skills and scripts. Restart the agent afterwards.
- The `opsdcs-api` hook is a local service for live control: while DCS runs, it executes Lua sent from programs on this PC (`127.0.0.1`, no authentication). Delete `Saved Games/DCS/Scripts/Hooks/opsdcs-api.lua` to remove it.

You choose which optional items to install; installing everything is recommended. If you don't intend to work with surface units, you can leave out the CH and VWV packs. If you don't do modding, you can skip all reference mods.

## Skills: Core

### dcs

Agents load `dcs` first. It routes each task to the skills below, and most tasks use several.

- DCS architecture, install and Saved Games locations
- Lua runtime domains, logs, reload boundaries
- Process control
- Search of the installed DCS manuals by page

### dcs-lua

Loaded for every Lua task.

- Environment and VM boundaries, `require` and `package` availability
- Sanitization, path resolution, cross-state bridges
- Detailed stubs for the Lua packages
- Full `iCommands` reference
- Runtime API discovery with a global enumerator

### dcs-learn

Used to self-improve this skill set.

- Example prompt: "Use dcs-learn to inspect this session and put critical new findings into skills."
- Defines what belongs in the skills, stubs and examples
- Works new results into the existing structure instead of just appending them
- Small edits: you approve the exact lines. Larger changes: you approve an outline and do the final review.

## Skills: Configuration and Server

### dcs-config

- Config files, graphics, monitors, views, input
- `autoexec.cfg`
- Example monitor setups and snap views
- Updater operations, module IDs, version checks, repair, and cleanup

### dcs-server

- Installation and operation of the dedicated server
- `serverSettings.lua`, WebGUI, integrity settings, logs, and ports

## Skills: Live Control and Runtime

### dcs-opsdcs-api

Uses the `opsdcs-api.lua` API hook that allows runtime control/inspection.

- Lua execution in every environment: SSE, mission, GUI, export, server, config, scripting
- Runtime datamining: dumps of the internal databases, such as units, weapons, launchers, sensors, plugins, and terrains
- Mission and UI control, camera handling, screenshots, spawning

### dcs-hooks

GUI state and hooks in Saved Games.

- Mission and session lifecycle
- Player, chat, and slot policy
- Load order
- Detailed `gui` environment stubs
- Example hooks, including ImGui windows and hot-reloadable logic

### dcs-export

Handles the Export environment.

- `Export.lua`, `LuaExport*` callbacks
- Detailed `export` environment stubs, `Lo*` data APIs
- Permissions and telemetry
- Examples for UDP streaming to Python and CSV logging

## Skills: Missions and Mission Scripting

### dcs-mission

General mission guidance:

- Mission Editor authoring and automation
- `.miz` structure
- Triggers and zones
- AI task concepts
- Mission flow
- Detailed `mission` environment stubs
- SAM site and FARP service object references

### dcs-sse

Mission Scripting Environment:

- Events, timers, `missionCommands`, coalition and object APIs
- Spawning
- AI controllers
- Complete stubs for SSE, AI tasking, and events
- Working examples for most tasks: AI tasking, spawning, events, radio menus, persistence, sound

### dcs-mist

Mission scripting with `MIST`: Databases, scheduling, spawning, routing, and zones.

### dcs-moose

Mission scripting with `MOOSE`: Wrappers, event dispatch, schedulers and FSMs, `SPAWN`, `SET_*`, and high-level modules.

## Skills: Plugins and Modules

### dcs-plugin

Handles module registration.

- `entry.lua` and `declare_plugin`
- VFS mounts, binaries, input profiles
- `wsType` conventions
- Detailed plugin environment stubs and registration examples

### dcs-aircraft

Describes the aircraft descriptor for use with `add_aircraft`.

- Identity, shapes, tasks, pylons, systems, radio and input fields, and damage tables

### dcs-fm

Flight models:

- SFM versus EFM
- Selectors, callbacks, coordinate frames
- Forces, coefficients, and tuning

### dcs-suspension

Suspension setup:

- Landing gear, contact points, struts
- Collision shells
- Spring and damping tuning
- Telemetry

### dcs-flyable

Player-flyable aircraft.

- `make_flyable`
- Cockpit root
- FM selector
- `comm.lua`
- Startup conditions and multicrew

### dcs-cockpit

Cockpit script stack used in `make_flyable`:

- `mainpanel_init.lua`
- `clickabledata.lua`
- Gauges
- Cockpit arguments
- Command routing

### dcs-device

Cockpit devices.

- `avLuaDevice` and native creators
- Lifecycle
- Commands
- Parameter flow
- Detailed stubs for the cockpit device classes

### dcs-indicator

Cockpit displays.

- Symbology, clipping, fonts
- Render targets
- HUD and MFD composition
- Viewport export

### dcs-plugin-system

Cockpit overlays such as the NS430:

- Host matching, attachment
- Device visibility
- Command routing

### dcs-surface-unit

Surface units, used with `add_surface_unit`:

- Ground vehicles
- Ships
- Statics
- Sling-load cargo

### dcs-weapons

Weapon handling:

- Loadouts, pylons, CLSIDs
- Missiles, bombs, shells
- Guidance, warheads, and fuzes

## Skills: EDM, Blender and Liveries

### dcs-edm

The `.edm` pipeline:

- Blender and the official exporter
- Materials, textures, animation arguments
- LODs
- Connectors
- Collision
- Damage
- ModelViewer
- Tested Blender helpers: audits, scaffolding, legacy conversion, export preflight
- Transcripts of the ED exporter videos

### dcs-livery

Liveries:

- Livery folders
- `description.lua`
- Material mappings, texture channels
- `custom_args`

## Skills: Sound, Native Code

### dcs-sound

Sound handling:

- Sounders
- Unit fields
- Cockpit hosts
- `.sdef` and wave assets
- Missions and the GUI

### dcs-cpp

Native code with C++:

- EFM DLLs, also from ED's template
- Cockpit parameters and draw arguments from C++ (official API)
- Lua C modules
- MSVC and CMake builds, loading
- What Lua cannot do, with examples

## Example Mods

This repo contains a series of example mods and scripts, outside of the `skills` folder:

### debug-mod

- Generic aircraft for test/experiment/debug purposes
- Contains helpers to dump Lua devices and environments
- Minimal working EFM
- Examples for all avLuaDevice based devices
- C++ radio and intercom control, multicrew sync, ground and air radar
- Landing chute
- Refuel probe
- Arresting hook and catapult launch bar
- Folding, steerable landing gear with strut and wheel animations
- Suspension force log (EFM) and cockpit suspension telemetry CSVs
- `DebugMod-SFM`: the same aircraft on the built-in SFM

### flying-carpet

- Flyable carpet as a collection of native C++ cockpit examples: moving map, cameras (also FLIR), Link 16, Lua pages in render targets
- Dynamic bort numbers, gun mount

### knight-rider

- Drivable KITT with a detailed clickable cockpit and its own EFM (single-player fun mod)
- TV cameras, moving map, voice and sounds, F.L.A.G. trailer to drive into

### spacex

- Super Heavy booster with its own EFM; Ship 25 as a store that separates at staging
- Automatic flight program, caught by the Mechazilla tower

### curtiss-f

- Curtiss Model F flying boat skeleton: placeholder EFM that floats on water, animated controls

### skycrane

- Sikorsky S-64E Skycrane heavy-lift helicopter (main and tail rotor), test harness for helicopter features
- Procedural rotor (blade FBX on a hub EDM), sling-load hook, simple test EFM

### kneeboard-overlay

- Cockpit overlay adding a kneeboard prop to other modules (host allow-list, per-host shape and placement)
- Optional example of device access between overlay and host

### bm-13

- Ground vehicle example
- Shoots unguided rockets

### gunnery-stand

- Ground guns for testing damage models: scripts aim and fire at exact spots on aircraft or vehicles (needs Combined Arms)

### l39-smoke-light

- Plugin system example: lights an unused L-39 caution lamp while the smoke is on (Lua C module)

### missile-stand

- Ground launcher for guided missile tests
- Custom SAM with search and tracking radar on one unit

### infantry-dog

- Ground infantry example
- Working smooth animations

### statics-test

- Various static objects
- Offshore platform
- Invisible oilrig
- Road, Skijump

### sling-cargo

- Converts a series of existing statics into cargo statics

## Example Scripts

### goldeneye

- Reconnaissance mission script
- Shows usage of: world object search, radio menus, event handling

### camcontrol

- Camera helper scripts for videos: smooth mouse look and zoom in a track, record and smooth a free-camera path
- Scene runner prototype: a timeline scene file moves the free camera around aircraft and weapons (GUI hook state, next to `opsdcs-api`)

### opsdcs-crew

- Virtual Crew mission script (SP-only)
- Shows usage of: export and GUI environments, advanced mission scripting techniques

### pmca

- Poor man's Combined Arms
- Unit control via F10 map
