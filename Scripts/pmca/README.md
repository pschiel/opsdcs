# Poor Man's Combined Arms (pmca)

Command your own coalition's AI groups with F10 map markers, similar to the Combined Arms F10 panel. One mission script, no MIST or MOOSE.

## Install

Mission Editor: trigger `MISSION START` → action `DO SCRIPT FILE` → `pmca.lua`. Settings are in the `cfg` table at the top of the file.

## Usage

Place an F10 marker at the target point and write a command as its text:

```text
[who] <verb> [options]
```

- A one-time command (move, fire, attack, …) runs once and the script removes the marker. The order is drawn as a dashed line from the group to its target plus a label with the remaining distance; both follow the group every `cfg.updateSeconds`. The line runs straight, also for road moves. The drawings go when the group arrives (`move`, `land`, …), the target dies (`attack`), the group gets another order, or after `cfg.drawSeconds` (`fire`, `bomb`, `strafe`).
- A standing order (`orbit`, `cas`) keeps its marker. Edit the text to issue the order again; delete the marker to cancel it (the groups hold).
- On an error the script replies with a message and leaves the marker for correction.
- Marker text that does not start with a known group, `@class` or verb is an ordinary note and is ignored. Set `cfg.prefix` (e.g. `"!"`) to require a prefix on every command.
- Only groups of the marker's coalition react. Player-occupied groups are not commanded.

### who

| Form | Selects |
| --- | --- |
| `A1` | Group or unit name (a unit selects its group), case-insensitive |
| `arm*`, `t?` | `*` any text, `?` one character |
| `A1,A3,@arty` | List |
| `@arty`, `@arty:2` | Class; `:N` = the N nearest to the marker |
| left out | The author's last selection |

A marker with only `who` selects those groups; following markers can start with the verb.

Classes (plural `s` optional): `all ground air plane helo ship arty mlrs tank ifv apc armor inf sam aaa ad truck`.

### Verbs

| Verb | Ground | Ship | Helo / plane |
| --- | --- | --- | --- |
| `move` (`go`) | Route to marker | Route | Route |
| `stop` (`hold`, `halt`) | Hold | Stop | Orbit at current position |
| `fire` | FireAtPoint; artillery range checked | FireAtPoint | – |
| `attack` | Drive at the nearest enemy near the marker | Same | AttackGroup |
| `bomb`, `strafe` | – | – | Bombing / Strafing at marker |
| `cas` (`engage`) | – | – | Fly there, orbit, engage in radius (standing) |
| `orbit` | – | – | Orbit at marker (standing) |
| `land` | – | – | Helo: land at marker; plane: nearest friendly airbase |
| `rtb` | – | – | Nearest friendly airbase |
| `follow X`, `escort X` | – | – | Follow / Escort; GroundEscort for a ground group X |
| `pickup` (`load`), `drop` (`unload`) | Transports: board own infantry near marker / drop it | – | Same |
| `set` | Options only | Options only | Options only |
| `cancel` (`clear`) | Reset task | Reset task | Reset task |
| `info`, `list`, `help` | Groups near marker, all groups, syntax | | |

`pickup` takes own infantry within `cfg.cargoRadius` of the marker. The infantry gathers at the marker first; the transport gets its boarding order only when all of it waits within `cfg.embarkZone`, because a transport that arrives first and finds nobody waiting takes off again. pmca reports when everyone is on board. `drop` lands at the marker and unloads.

`attack` uses only enemies the own coalition has detected (`cfg.attackDetectedOnly`); search radius `cfg.attackRadius` or `rN`.

### Options

Any order; `key=value` works too.

| Option | Meaning |
| --- | --- |
| `40`, `40kmh`, `25kt`, `30mph` | Speed (bare number = km/h; for `fire`, `bomb`, `strafe` = rounds) |
| `3000m`, `9000ft` | Altitude (helo AGL, plane MSL) |
| `6x` | Rounds (`fire`), attack quantity (`bomb`, `strafe`) |
| `r200` | Radius: fire spread, attack search, CAS zone, `info` |
| `road offroad rank cone vee diamond echl echr` | Ground formation |
| `free return hold` | ROE |
| `red green auto` | Alarm state (ground) |
| `range=80`, `aw=on\|off` | SAM engagement range %, engage air weapons (ground) |
| `then <options>` | Options applied on arrival (`move`) |

Macros in `cfg.macros`: `reloc` = `move hold green then free red` (SAM relocation).

### Examples

```text
A1 move road 60
@arty fire 6x r100
F1 cas r3000
H1 orbit 300m
SAM2 reloc
A1,A2 set hold green
help
```

F10 radio menu `PMCA`: Help, List groups.

`artillery.md`: measured artillery behavior (delay until the first shot, range, whether the unit turns toward the target).

## Debug

`cfg.debugEvents` logs every world event to `dcs.log`, `cfg.debugMarksOnScreen` shows marker events on screen, `cfg.debugDrawToAll` shows the order drawings to spectators. `PMCA.run(text, side, x, z)` runs a command without a marker.
