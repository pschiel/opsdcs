---
name: dcs-hooks
description: |
  Load for GUI hooks in Saved Games/DCS/Scripts/Hooks (DCS.setUserCallbacks): load order, callback chaining, mission/session lifecycle, player/chat/slot policy, hot-reloadable logic, mission-code injection, dxgui windows, and gui-state access on MP clients.
---

## Model

- DCS loads the direct `*.lua` files of `Saved Games/<profile>/Scripts/Hooks/` once at startup, sorted by filename; files in subfolders (e.g. `Hooks/disabled/`) are not loaded. Each file runs in its own GUI Lua state, which keeps its globals across missions until DCS exits.
- `$DCS_GAME_ROOT/Scripts/UserHooks.lua` sets the hook-side `package.path`: Saved Games `Scripts/?.lua` first, then install `Scripts/`, `Scripts/UI/`, `LuaSocket/`, `dxgui/bind/`, `dxgui/loader/`, `dxgui/skins/skinME/`, `dxgui/skins/common/`, `MissionEditor/modules/`.
- `UserHooks.lua` also creates the globals `Gui` (`dxgui`), `GuiWin`, `OptionsData`, `RPC` and `me_db` (`me_db_api`, mission-editor unit database, e.g. `me_db.unit_by_type[typeName]`).
- A hook file's top-level code runs once; `DCS.setUserCallbacks{...}` registers callbacks (`Hook` class in the stub; minimal example: `$DCS_GAME_ROOT/Scripts/Hooks/common.lua`). Each call adds handlers; GUI has no `DCS.getUserCallbacks` or `DCS.removeUserCallbacks`.
- Handlers of all hook files run in filename order: use filename prefixes when order matters. For callbacks that return a value (`onPlayerTry*`, `onWebServerRequest`), a non-`nil` return stops later handlers; `nil` passes to the next.
- A new or changed hook file loads at the next DCS start; code in a running hook state is replaced through the hook's own reload logic ([Reloadable logic](#reloadable-logic)).
- Hooks hold always-on behavior that outlives missions: lifecycle, player/chat/slot policy, orchestration. Mission features ship as scripts in the `.miz`; injecting mission code from a hook serves development and cross-mission overlays.

## Loader

- A small loader in `Hooks/` `dofile`s the hook from its source location: a repository path while developing, `lfs.writedir() .. "Scripts/<project>/..."` when installed. Commenting out a loader line disables that hook at the next start.
- The loader and the files it `dofile`s share one state: a loader passes settings as globals set before `dofile` (e.g. `OpsdcsCrewBasedir`, `MissionTimeLogicPath`).
- Modules under Saved Games `Scripts/` load with `require("name")`; `package.loaded["name"] = nil` before `require` loads a changed module again.

## Reloadable logic

- Callbacks cannot be removed, so register them once and let each call a function in a global table (e.g. `MyHook.onSimulationFrame`). Code that runs later in the same hook state, a `dofile` from the hook or code injected into that state, sees the same globals and replaces those functions; the registered callbacks then run the new code. Reference: `examples/reloadable-mission-time-hook.lua`.

## Injecting mission code

- On `onMissionLoadEnd`, match `DCS.getMissionName()` against Lua patterns, then run `net.dostring_in("mission", "a_do_script('dofile([[<path>]])')")`. Reference: `$OPSDCS_ROOT/Scripts/opsdcs-crew/opsdcs-crew-hook.lua`. The pattern `.*` injects into every mission; `a_do_script` return and error behavior: `dcs-sse`.

## GUI windows and frame work

- Windows: `require("DialogLoader")` and `require("Skin")` with an inline dialog table. Reference: `examples/export-parameter-input-window-hook.lua` (EditBox writing an Export parameter).
- Per-frame GUI work: `require("UpdateManager").add(fn)` runs `fn` on every GUI update until it returns `true` or `UpdateManager.delete(fn)` removes it; adding a registered `fn` again is ignored; `UserHooks.lua` registers `UpdateManager.update` with `Gui.AddUpdateCallback`.

## MP clients

- On a connected MP client every `net.dostring_in` target returns `nil, nil`; code already running in hook states and the `gui` state keeps working. `examples/gui-state-relay.lua` (sender `scripts/gui_relay_cmd.py`) runs Lua there through files and reaches GUI dialogs such as `mul_query` join requests; install it once per DCS start, before connecting.

## Logging

- `log.write("my-hook", log.INFO, "message")` writes to the profile's `Logs/dcs.log`.

## Where

- Stub: `references/stubs/gui.lua` (globals, `DCS`, `net`, `Export`, `Hook` callbacks).

## Routing

- Environment map and `net.dostring_in` bridges: `dcs-lua`. Export callbacks: `dcs-export`. Injected SSE: `dcs-sse`. Live Lua into `opsdcs`/`gui`: `dcs-opsdcs-api`. Dedicated-server policy and the install server hooks `Scripts/Hooks/multislot.lua`, `webGUI.lua`: `dcs-server`.
