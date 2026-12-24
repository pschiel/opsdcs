# SpaceX

Single-player EFM experiment: a flyable Super Heavy booster (Booster 9). Ship 25 sits on top as a store and
separates at staging.

The booster has no cockpit; fly it from the external views. It is made for the flight program. Manual flying works,
but the vertical accelerations black out the pilot: set Options → Gameplay → G-Effect to None.

Starbase Pad A comes as two Mission Editor objects:

- **[ops] Starbase Orbital Launch Mount**: the launch pad, a heliport static the booster starts from.
- **[ops] Starbase Launch Tower (Mechazilla)**: the tower, an unarmed ground unit. Its chopsticks catch the
  returning booster; alarm state RED opens them, GREEN closes them.

## Demo

Instant Action → **Booster 9 + Ship 25 - Flight Program**. The mission switches to the F2 view and engages the
flight program: countdown, launch, staging, flip, boostback, and the catch in the tower's chopsticks.

The demo scripts need a desanitized `Scripts/MissionScripting.lua` in the DCS install.

## Flight program

The other Instant Action missions run without scripts. Press `A` to engage the flight program:
a 10 s countdown, then the full flight on its own. Without the scripts the tower stays closed and the booster
lands where it started. Press `A` again to abort and take over manually.

## Controls

| Key | Control |
| --- | --- |
| `A` | Flight program engage/abort |
| `1` / `2` / `3` | Engine rings on/off: centre 3, inner 10, outer 20 |
| Throttle axis, `Num+` / `Num-` (hold), `PageUp` / `PageDown` (5 % steps) | Throttle |
| Stick pitch/roll, arrow keys | Engine gimbals |
| `J` | Ship separation |

Except `A` and `J`, the controls work only while the flight program is off.

## Notes

- Own catch missions: load `Scripts/demo.lua` with a MISSION START → DO SCRIPT `dofile` like the demo mission,
  and use this exact layout: the launch mount 27.94 m in front of the tower on its chopstick side (tower +X),
  the booster on the mount, all three with the same heading.
- EFM build and tests: `EFM/README.md`. Models: `Shapes/Sources/README.md`.
