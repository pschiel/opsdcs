# opsdcs-crew

Interactive checklists for procedures like cold start and shutdown, with a virtual crew that talks you through
them. Each item checks itself as soon as the cockpit shows it done, and the checklist moves on to the next step by
itself.

Single-player only. Use it in single missions, or in every mission with the hook.

## Features

- **Live checklists:** items react to switches, lights and displays in real time.
- **Voice:** crew calls and replies, e.g. CH-47 copilot and flight engineer, F-16 crew chief.
- **Cockpit highlights:** the next switch is highlighted in the cockpit.
- **Kneeboard page:** the checklist on the kneeboard instead of, or together with, the text messages.
- **Ground crew:** wheel chocks and ground power are requested at the right step.

Procedures start from the F10 menu **Crew**. A procedure starts only in the right situation, e.g. Cold Start on the
ground with engines off near an airbase; otherwise a message says why. Mission scripts can start procedures
themselves (DO SCRIPT):

```lua
OpsdcsCrew:startProcedure("Cold Start")
```

## Install

Copy the `opsdcs-crew` folder to `Saved Games/DCS/Scripts/`, then choose one:

- **Every mission:** copy `opsdcs-crew-hook.lua` to `Saved Games/DCS/Scripts/Hooks/` and restart DCS. Missions
  that load the script themselves then load it twice: remove their trigger.
- **One mission:** add a MISSION START trigger with the action DO SCRIPT:

  ```lua
  OpsdcsCrewBasedir = lfs.writedir() .. "Scripts/opsdcs-crew/"
  dofile(OpsdcsCrewBasedir .. "opsdcs-crew-mission.lua")
  ```

  This needs `lfs` in mission scripts (desanitized `Scripts/MissionScripting.lua` in the DCS install).
- **Inside the mission, nothing installed:** copy the `aircraft` and `sounds` folders into the `.miz` and add a
  MISSION START trigger with DO SCRIPT FILE `opsdcs-crew-mission.lua`.

Kneeboard page (option `output`): copy `kneeboard/1.lua` to `Saved Games/DCS/Kneeboard/<type>/`, e.g.
`Kneeboard/CH-47Fbl1/`. The kneeboard opens on this page.

## Configuration

General options are at the top of `opsdcs-crew-mission.lua`, aircraft options at the top of each file in
`aircraft/`. A mission overrides both with a global table, also while it runs:

```lua
OpsdcsCrewOptions = { playSounds = false }
```

The most important:

| Option | Values |
| --- | --- |
| `output` | `"text"` (messages), `"kneeboard"` (kneeboard page), `"both"` |
| `showHighlights` | `true`: highlight the next switch in the cockpit |
| `playSounds` | `true`: crew voice |
| `showMenu` | `false`: no F10 menu, the mission starts procedures |

## Aircraft

| Module | Procedures |
| --- | --- |
| CH-47F | Cold Start, Cold Start (Full) with voice [(Preview)](https://www.youtube.com/watch?v=jiLiqa6Xmrk) |
| F-16C | Cold Start with voice (by Bogey Dope) |
| OH-58D | Cold Start [(Preview)](https://www.youtube.com/watch?v=wwbpFXVOp2M), Engine Shutdown [(Preview)](https://www.youtube.com/watch?v=COZI8mpOZ4w) |
| SA342 (L, M, Minigun) | Cold Start |
| UH-1H | Cold Start |
| A-4E-C (mod) | Cold Start |
| Ka-50 III | Cold Start (work in progress) |

New aircraft: add `aircraft/<type>.lua`, named after the DCS type name; `tools/cockpit_args.py` creates its argument
tables.
