# Goldeneye v2 WIP

Reconnaissance mission script for DCS World, made for multiplayer. Recon aircraft carry camera payloads and record while the crew switches them on. After landing the film is developed, and enemy ground units and statics the cameras saw become F10 markers for the whole coalition.

Based on [Goldeneye](https://github.com/VF29Voodoo/Goldeneye-DCS-Recon-Script) and [Recon v2](https://github.com/Yink059/DCS-Scripts/blob/main/recon_v2.lua).

## Setup

**Mission only** (no server changes):

1. Copy the [aircraft](aircraft), [sensors](sensors), [data](data) and [sounds](sounds) folders into the `.miz` (a zip file); the script loads them by these relative paths. To include only some aircraft, set `aircraftList` (e.g. `F-5E-3, AJS37`) and copy only those aircraft files plus the sensors their mounts use.
2. Add a mission start trigger with the action `DO SCRIPT FILE` → `goldeneye-mission.lua`.
3. Recon slots: client aircraft of a supported type whose group name contains `Recon` (option `reconGroupName`), one client per group.
4. Optional: a trigger zone named `Goldeneye` with options as zone properties (see [Options](#options)), e.g. `realism` = `simulation`.

**Hook** (server or host, injects the script into every mission whose name matches a pattern in `goldeneye-hook.lua`, default all): copy the [goldeneye](.) folder to `Saved Games/DCS/Scripts/goldeneye` and [goldeneye-hook.lua](goldeneye-hook.lua) to `Saved Games/DCS/Scripts/Hooks`. With the hook, ground crew sounds play only on the machine running the mission (SP, or the host); MP clients hear them only with the install inside the mission (`sounds` folder in the `.miz`).

## A recon flight

1. **Take a recon slot** without forbidden weapons. The F10 menu `Goldeneye` appears.
2. **Select a payload** (F10 → Goldeneye → Select payload): a set of cameras with fixed mounts, e.g. "SF 37 nose". The entry is shown where a payload change is allowed (normally stopped near a friendly base); the ground crew mounts it.
3. **Fly to the target** and switch the cameras on. In the air the menu starts with `REC ON` (all cameras), `Cameras` (single cameras) and, for payloads with several stations, `REC ON <station>` (e.g. `REC ON IR`). A frames-left message comes every 30 s while recording, "film low" near the end.
4. **Fly over or past the target** within the camera's range and field of view (see [Sensors and detection](#sensors-and-detection)), then `REC OFF`.
5. **Land at a friendly airbase, FARP or ship**, stop, and return the film (F10 → Return film; automatic in arcade). See [Realism stages](#realism-stages) for the conditions.
6. **Development:** the markers appear after the development time, with a message to the crew every minute for longer times. The coalition gets "film developed, intel on N objects".
7. **Markers** stay on the map; later photos update them (see [Markers](#markers)).

Losing the aircraft, ejecting or leaving the slot loses the film. Markers already placed stay.

Messages go to the crew's group, except "Recon flight started" and "film developed" (coalition) and errors (everyone, always). Debug messages (option `debug`) go to everyone.

## Realism stages

Option `realism` selects a preset at mission start; zone properties can still change each value (see [Options](#options)).

| | `arcade` (default) | `intermediate` | `simulation` | `debug` |
| --- | --- | --- | --- | --- |
| Payload change | stopped near a friendly base | same | same | anywhere |
| Payload mounted after | 5 s | 1 min | 5 min | 2 s |
| Return film | stopped near a friendly base, automatic | plus engine off, by the crew | plus engine off, by the crew | anywhere, automatic |
| Markers after return | at once | 1 min | 20 min | 1 s |

`debug` also switches on the debug menu and recording on the ground.

**Payload change:** the crew hears the ground crew request ("request rearming"), the confirmation ("copy") and "rearming complete" when the cameras are mounted. A zone property `payload-<unit name>` = payload name mounts that payload at once when a player enters that unit, e.g. for air starts.

**Film lab (optional):** with `filmLab` set to a name prefix (e.g. `Film-Lab`), the mission maker places matching units or statics at the bases. When the film is returned and no living one of the own coalition is within `filmLabDistance` (2 km) of the aircraft, development takes `slowDevelopmentFactor` (2) times as long. Destroying them is a PvP objective.

**Film transport:** with a film lab nearby and a development time (not arcade, not `reveal = instant`), a vehicle (`filmTransport`, default `Willys_MB`; `""` = none) spawns at the lab, drives off-road to the aircraft, waits `filmTransportWait` (60 s) and drives back. Development starts when it arrives at the lab. Messages: "Film transport on the way", "Film picked up", "Film at the lab". If it is stuck or destroyed, development starts anyway once the expected trip (out and back at 30 km/h plus the wait) plus `filmTransportTimeout` (120 s) is over. Without a transport, development starts at the return.

## Markers

One marker per DCS group, visible to the coalition. Units of a group farther apart than `groupDistance` (200 m) get separate markers; statics within that distance of each other share one marker. Static types listed in [data/ignored-statics.lua](data/ignored-statics.lua) (walls and other decorations) are ignored.

```
#12  45.0422, 38.4536 | 1013 | 29.92    number, center (lat, lon), QNH (hPa, inHg)
4x T-72B (1 heavy, 1 destroyed)        DCS type name, damage
2x BMP-2
2x truck (unidentified)                objects known only by class
```

The F10 box shows 5 lines, so `markerUnitLines` (4) lines are left for the units:
- up to 4 units: one line per unit (`T-72B (destroyed)`)
- up to 4 types: one line per type (`4x T-72B (1 heavy, 1 destroyed)`)
- more types: 3 type lines and `+7 more (2 destroyed)` for the rest

Only damage is shown (`light`, `damaged`, `heavy`, `destroyed`); no damage and unknown status show nothing. Details are only in the exports (see Persistence): DTG of the newest observation, position error, sensor, pilot, aircraft type.

- Better information is kept: a later IR pass does not replace a known "T-72B" with "tank".
- Other scripts can remove a marker with `Goldeneye:removeMarkers(name)`: `name` is a DCS group name or the name of a static in the marker.
- Markers are never removed automatically. Destroyed vehicles and statics stay in the world as wrecks; a new photo of them shows "Destroyed" (BDA).

## Sensors and detection

Every camera takes one frame per `frameInterval` while recording. Sensors with `night = false` record only while the sun is up (`minSunElevation`, from the map, date and time). What a frame looks at and what the marker shows depends on the sensor `type`:

| `type` | search | view check | marker shows |
| --- | --- | --- | --- |
| `Frame` | pyramid | picture: `horizFOV` wide, `vertFOV` high | exact type and damage |
| `LOROP` | pyramid | picture | exact type and damage |
| `Panoramic` | sphere | sweep: `horizFOV` across the track, `vertFOV` along it | exact type and damage |
| `IR` | sphere | sweep | class only (tank, truck, ...) |
| `SLAR` | pyramid | picture | count only |
| `ELINT` | sphere | none | only units with an active radar |

Then every type checks: slant range between `minDistance` and `maxDistance`, enemy coalition, on the ground, and terrain line of sight. The camera turns with the aircraft: banking tilts it.

**Scenery targets** (bridges, fuel tanks, hangars, ...): only map objects the mission maker marks are recorded. In the Mission Editor, right-click the object and "assign as" a trigger zone; the zone gets the properties `OBJECT ID` and `NAME`. Every coalition can record them, and zones with the same `NAME` share one marker. Other scenery is ignored: searching it costs too much time over cities.

Beyond 60 % of `maxDistance` the marker shows one level less (exact type → class → count) and the position gets an error; ELINT keeps the radar type and only the position gets the error.

## Aircraft and sensor files

One file per aircraft in [aircraft](aircraft), one per sensor in [sensors](sensors). Both are plain data; every value has a comment with its unit or allowed values.

- **Aircraft:** `stations` (up to 4 names, each one `REC ON <station>` in the menu), `mounts` (the installed cameras by name: sensor, position, direction), `payloads` (a name and the mount names per used station), `allowedAmmoTypes` (the "weapons not allowed" message lists the names of other loads). Names must match exactly: mount names in a payload, sensor names in a mount.
- **Sensors:** `type`, field of view, range, film, night capability.
- Fields below "info only" have no effect. Sensor and mount values are partly estimates; corrections are welcome.

Players carrying weapons that are not in `allowedAmmoTypes` get no recon menu. Weapons loaded after the payload remove it after the rearm (SP) or at takeoff (MP).

## Options

All options, grouped and with their defaults and meaning, are in `Goldeneye.options` at the top of [goldeneye-mission.lua](goldeneye-mission.lua): realism and debug, who may do recon, payload change, film, return and development, detection, markers, persistence, and tuning. Per mission, set them as properties of the `Goldeneye` trigger zone: key = option name, value = number, text, or `true/false` (`yes/no`, `on/off`, `1/0`). Unknown keys and bad values are shown as errors.

**Persistence** needs `io` and `lfs` in mission scripting (desanitized `Scripts/MissionScripting.lua`, which gives all mission scripts file access).

Files in `Saved Games/DCS/`:
- `goldeneye-intel-<mission>.json`: the intel of all coalitions, for follow-up missions
- `…-blue.kml` / `…-red.kml`: one placemark per marker (e.g. for CombatFlite)
- `…-blue.csv` / `…-red.csv`: one row per object (spreadsheets); columns: number, marker, type, status, latitude, longitude, error_m, dtg, sensor, pilot, aircraft

Each marker has a number (`#12`) on the map and in these files; it is saved with the intel and kept in follow-up missions.

To continue in a follow-up mission, set the `intelFiles` property of the `Goldeneye` zone to the saved files (comma separated). Files saved on another map are not loaded.

## Development

Mission start trigger `DO SCRIPT` (adjust the path), so changes are active on mission restart:

```lua
GoldeneyeBasedir = [[E:/path/to/opsdcs/Scripts/goldeneye/]]
dofile(GoldeneyeBasedir .. "goldeneye-mission.lua")
```

To reload in a running mission: `Goldeneye:stop(); Goldeneye = nil`, then `dofile` again.

Debug menu (option `debug`): Status, smoke on detections, performance counters, clear markers, save/load intel, camera view and pose capture per mount (SP).

Tests are in [tests](tests); each file explains its use in its header. The test mission is in [Missions](Missions).
