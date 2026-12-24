# Extended opsdcs-api operations

## Installation and runtime

- Install `assets/opsdcs-api.lua` as `$USERPROFILE/Saved Games/DCS/Scripts/Hooks/opsdcs-api.lua`, or `dofile` it from a hook loader; hook changes load at the next DCS start. Ask for confirmation before a first-time installation: the hook exposes trusted local Lua execution and database access. The hook needs no mission desanitization.
- LuaSocket accepts nonblocking in `onSimulationFrame`, but reads an accepted client synchronously with a 60-second timeout: send complete requests only.
- Callbacks: `onSimulationStart/Stop/Pause/Resume`, `onMissionLoadBegin/End/Fail`, and frame-driven request handling. The hook logs `[opsdcs-api] ready` in its first frame (`dcs_control.py start` waits for it).
- Route handlers are `pcall`-wrapped; socket and body reads outside the wrapper block or fail with errors only in `dcs.log`.
- `/health` mode flags per runtime mode: `dcs-server`.
- CORS allows all origins, methods GET/POST/DELETE/OPTIONS, and Content-Type.

## VS Code injector

- VSIX: `assets/opsdcs-api-vscode-inject.vsix`; install or update with `code --install-extension "assets/opsdcs-api-vscode-inject.vsix" --force`.
- `Alt+D` sends the selection to `POST /lua`; the environment selector offers the `/lua` envs and defaults to `sse`.
- To modify: `7z x opsdcs-api-vscode-inject.vsix -o<work-dir>`, edit `<work-dir>/extension/src/extension.ts` or `package.json`, run `npm install`, bump the version, then `npx --yes @vscode/vsce package --no-dependencies --allow-missing-repository --skip-license`.

## Camera

- `/view/ground`, `/view/aircraft` or `/view/weapon` frame an object; `/camera-position` sets an exact overview pose.
- In F4 mounted-object view, `Export.LoGetCameraPosition()` reports the world pose. A single `Export.LoSetCameraPosition()` call establishes a pose relative to the moving object: transform the desired local offset and orientation through its world transform first.
- After `POST /view/free`, Export `LoSetCameraPosition({ p = {...}, x = {...}, y = {...}, z = {...} })` sets a world pose (x forward, y up, z right). Read it back with `LoGetCameraPosition()` in a later call (the pose applies in the next frame) before `POST /screenshot`.
- The view-movement commands (`iCommandViewDown` 31 and the other `iCommandView*` moves) start a continuous movement that only `iCommandViewStop` (209) ends; set a view with `LoSetCameraPosition` instead.

## Combined Arms vehicle control (SP, requires Combined Arms)

- A ground unit is player-controllable when the mission unit has `playerCanDrive = true` and a weapon station has a CA sight (`GT.WS[ws].cockpit`, `dcs-surface-unit`); Flak 18/36/37, KS-19 and QF 3.7" have none.
- Jump in from a script: `POST /view/ground` puts the camera on the vehicle, then Export `LoSetCommand(192)` (`iCommandPlaneJump`) takes control; `LoSetCommand(7)` (`iCommandViewCockpit`) selects the gunner view. `unit:getPlayerName()` then returns the player name; `/player-unit` stays empty.
- In the gunner view `LoGetCameraPosition()` is the sight pose at the `POINT_SIGHT` connector; rounds leave from the launcher connector (`dcs-surface-unit`).
- Turret axes from Export: `LoSetCommand(2033, v)` (rotate, + right) and `LoSetCommand(2034, v)` (elevate, + up) act as rates; values below about 0.06 do not move the turret. `iCommandGViewWSCenter` (1607) aligns the turret with the hull. Fire: `iCommandPlaneFire` (84) / `iCommandPlaneFireOff` (85).

## Simulation time

- `/time/faster`, `/time/slower`, `/time/normal` map to `iCommandAccelerate`, `iCommandDecelerate` and `iCommandNoAcceleration`.
- From 1×, each `faster` step through step 19 adds ~1× (step 9 ≈ 10×, step 19 ≈ 20×). Steps 20–27 add ~10× each (~30× to ~100×); steps 28–30 give ~200×, ~300× and ~400×. These are model time over real time; a heavy mission reaches less.
- `{"steps":1..19}` schedules separate commands 0.12 seconds apart, because several `LoSetCommand` calls in one frame count as one step. `POST /time/normal` cancels pending steps; restore normal time before precision events.
