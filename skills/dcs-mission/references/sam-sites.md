## SAM sites: composition, dependencies, ranges, ME rings

Values come from the installed unit database (`me_db.unit_by_type[type]` in the GUI env) and ED group templates in `$DCS_GAME_ROOT/MissionEditor/data/scripts/templates.lua`. Re-query after DCS updates (see "Live lookup").

### Mission Editor rings

| Color | ME class / descriptor field | Drawn on | Meaning |
| --- | --- | --- | --- |
| Yellow | `DetectionRangeBorder` / `DetectionRange` | Radars (SR, TR, STR, EWR) | Detection range |
| Red | `ThreatRangeBorder` / `ThreatRange` | Launchers and armed units | Maximum engagement range |
| Green | `ThreatRangeMinBorder` / `ThreatRangeMin` | Launchers with a minimum ring (SA-2 7 km, SA-5 17 km) | Minimum engagement range |
| Black | `WarehouseRangeBorder`, fixed 200 m | Units with `warehouse = true` (supply trucks: `GAZ-66`, `Ural-4320T`, `Ural-375`, `Ural-4320-31`, `KAMAZ Truck`, `M 818`, `ZIL-135`, `S_75_ZIL`, ...) | Ground resupply radius |

- Rings are centered on each unit, not on the group. A battery shows one yellow ring per radar and one red/green ring per launcher.
- Units with `AuthoritySector` (stock: `Patriot str` ±55°, `Patriot ln` ±110°) draw a sector around the unit heading instead of a circle.
- A selected group always shows all its rings. Other groups show them only when the ME map options for detection/engagement areas are enabled.
- Ring radii are ME descriptor values. Launcher weapon-station limits can differ (SA-11 red ring 50 km, launcher max 35 km; SA-3 has no green ring, launcher min 1.5 km).

### Engagement envelope for placement

A target is engageable only when all of these hold:

- Inside the red ring and outside the green ring (or launcher minimum range) of at least one launcher.
- Inside the yellow ring of the radar that launcher depends on, with line of sight from that radar. Terrain masking blocks tracking. Minimum radar/launcher elevation is about -4° to -5°.
- Below the launcher's maximum elevation angle. Directly above the site there is a dead cone with radius `altitude / tan(maxElevation)`: at 5 km altitude, about 1.3 km for SA-2 (75°) and 2.3 km for SA-3 (65°).
- Every required component is alive and in the same vehicle group (see the dependency chains below).

Detection rings are much larger than launcher reach. Seeing the target inside the yellow ring is not enough.

### Target direction sets the real range

The red ring is the maximum range against a target flying straight at the site. AI SAMs evaluate the actual intercept, so the usable range shrinks when the target is not closing:

- **Inbound:** the TR locks slightly outside the red ring and launches near it.
- **Converging or circling:** expect lock and launch only well inside the red ring, roughly two-thirds of its radius.
- **Crossing at constant range or receding:** often no engagement at all, even well inside the red ring.
- **Stationary (player in Active Pause):** detected, never engaged.

Practical rules:

- Place sites so the expected attack path points toward the site and crosses the red ring.
- The TR locks only when the AI intends to shoot. A TR lock on the RWR means a launch is coming, usually within tens of seconds; search signals alone do not.
- To test a placement, send an inbound AI target from just outside the red ring and allow about a minute. Respawn the site between runs so each run starts with an unalerted radar.

### Orientation

- All stock Soviet/Russian SAMs, Hawk, NASAMS, and Rapier have 360° azimuth (`WS.angles` ±180°). Heading is cosmetic for engagement.
- Tracking radars (`SNR_75V`, `snr s-125 tr`, `Hawk tr`) use a ±10° tracking station mounted on a 360° rotating base. `S-300PS 40B6M tr` tracks ±45° and `SA-11 Buk LN 9A310M1` tracks ±60° on a 360° base. None of these need pre-orientation.
- Patriot is sector-limited: `Patriot str` covers ±55° and `Patriot ln` covers ±110° around unit heading. Point the STR and launchers along the threat axis.

### Systems

NATO / native designation, ME template, and unit types (`type` strings).

| System | ME template | Search radar (SR) | Track / fire control (TR) | Launcher (LN) | Command / other |
| --- | --- | --- | --- | --- | --- |
| SA-2 Guideline / S-75 Dvina, Volkhov | `SA-2 SAM Battery`, `SA-2 SAM Battery (early)` | `p-19 s-125 sr` (Flat Face), optional | `SNR_75V` (Fan Song); optional `RD_75` Amazonka rangefinder | `S_75M_Volhov` x6 | — |
| SA-3 Goa / S-125 Neva/Pechora | `SA-3 SAM Battery` | `p-19 s-125 sr`, optional | `snr s-125 tr` (Low Blow) | `5p73 s-125 ln` x4 | — |
| SA-5 Gammon / S-200 Angara/Vega | `SA-5 SAM Battery` (+ Iran/Syria/Ukraine/USSR) | `RLS_19J6` (Tin Shield), `p-19 s-125 sr`, `P14_SR` (Tall King), optional | `RPC_5N62V` (Square Pair) | `S-200_Launcher` x6 | — |
| SA-6 Gainful / 2K12 Kub | `SA-6 SAM Battery` | — | `Kub 1S91 str` (Straight Flush, search + track) | `Kub 2P25 ln` x4 | — |
| SA-10 Grumble / S-300PS | `SA-10 SAM Battery` | `S-300PS 64H6E sr` (Big Bird), `S-300PS 40B6MD sr` (Clam Shell), `S-300PS 40B6MD sr_19J6` (Tin Shield) — at least one required | `S-300PS 40B6M tr` (Flap Lid-A) or `S-300PS 5H63C 30H6_tr` (Flap Lid-B) | `S-300PS 5P85C ln`, `S-300PS 5P85D ln` | `S-300PS 54K6 cp` required |
| SA-11 Gadfly / 9K37 Buk | `SA-11 SAM Battery` | `SA-11 Buk SR 9S18M1` (Snow Drift) | Built into LN (Fire Dome) | `SA-11 Buk LN 9A310M1` x4 | `SA-11 Buk CC 9S470M1` |
| MIM-23 Hawk | `Hawk SAM Battery` | `Hawk sr` (AN/MPQ-50), `Hawk cwar` (AN/MPQ-55) | `Hawk tr` (AN/MPQ-46) | `Hawk ln` (M192) x6 | `Hawk pcp` required |
| MIM-104 Patriot | `Patriot site` | Built into STR | `Patriot str` (AN/MPQ-53) | `Patriot ln` | `Patriot ECS` required; `Patriot cp`, `Patriot EPP`, `Patriot AMG` have no weapon stations |
| NASAMS | `NASAMS Bty USA` (+ NOR/FIN/CJTF) | `NASAMS_Radar_MPQ64F1` | via C2 | `NASAMS_LN_B` / `NASAMS_LN_C` | `NASAMS_Command_Post` required |
| Rapier | `Rapier SAM Battery UK` (+ others) | Built into LN | `rapier_fsa_blindfire_radar`, `rapier_fsa_optical_tracker_unit` | `rapier_fsa_launcher` | — |

Self-contained single-vehicle systems: SA-8 Gecko / 9K33 Osa (`Osa 9A33 ln`), SA-15 Gauntlet / 9K330 Tor (`Tor 9A331`), SA-19 Grison / 2K22 Tunguska (`2S6 Tunguska`), SA-13 Gopher / 9K35 Strela-10 (`Strela-10M3`), SA-9 Gaskin / 9K31 Strela-1 (`Strela-1 9P31`), Roland (`Roland ADS`), HQ-7 (`HQ-7_LN_SP`, optional `HQ-7_STR_SP`).

### Dependency chains

From launcher/radar `WS[i].LN[1].depends_on_unit`. Each entry lists alternatives, and the station needs one of them alive in the group. `self` means the unit's own radar.

| System | Chain |
| --- | --- |
| SA-2 | LN → `SNR_75V`. SNR searches with its own radar or the P-19. `RD_75` → self, P-19, or SNR. |
| SA-3 | LN → `snr s-125 tr`. TR searches with its own radar or the P-19. |
| SA-5 | LN → `RPC_5N62V`. TR → self, `RLS_19J6`, `p-19 s-125 sr`, or `P14_SR`. |
| SA-6 | LN → `Kub 1S91 str`. |
| SA-10 | LN → either TR. TR → `54K6 cp`. CP → any one of the three SRs. Minimum: SR + CP + TR + LN. |
| SA-11 | LN → own radar or `Buk CC`. CC → `Buk SR`. A single LN can engage on its own; SR + CC add search coverage. |
| Hawk | LN → `Hawk tr`. TR → `Hawk pcp`. PCP → `Hawk sr`, `Hawk cwar`, or `Hawk tr`. Minimum: PCP + TR + LN; add SR/CWAR for search. |
| Patriot | LN → `Patriot str`. STR → `Patriot ECS`. Minimum: ECS + STR + LN. |
| NASAMS | LN → `NASAMS_Command_Post`. CP → `NASAMS_Radar_MPQ64F1`. |
| Rapier | Blindfire and optical tracker → `rapier_fsa_launcher`. The launcher works alone. |

### Ranges (km)

ME ring = descriptor radius. Launcher limits = `WS.LN` `distanceMin`–`distanceMax`. Elevation = launcher `WS.angles` max elevation.

| System | Yellow (detection) | Red / green (ME) | Launcher min–max | LN max elev |
| --- | --- | --- | --- | --- |
| SA-2 | SNR 100, P-19 160 | 43 / 7 | 7–43 | 75° |
| SA-3 | TR 100, P-19 160 | 18 / — | 1.5–18 | 65° |
| SA-5 | TR 400, Tin Shield 150, Tall King 400 | 255 / 17 | 17–255 | 50° |
| SA-6 | STR 70 | 25 / — | 4–25 | 70° |
| SA-10 | 40B6M TR 160, 30H6 TR 120, Big Bird 160, Clam Shell 60, Tin Shield 150 | 120 / — | 5–120 | 90° |
| SA-11 | SR 100, LN 50 | 50 / — | 3–35 | 60° |
| Hawk | SR 90, CWAR 70, TR 90 | 45 / — | 1.5–45 | 70° |
| Patriot | STR 160 | 100 / — | 3–100 | 85° |
| NASAMS | Radar 50 | 15 / — | 1–15 | 60° |
| SA-8 | 30 | 10.3 / — | 1.5–18 | 78° |
| SA-15 | 25 | 12 / — | 1.5–12 | 85° |
| SA-19 | 18 | 8 / — | gun 0–3.5 | 87° |
| SA-13 | 8 | 5 / — | 0.8–5 | 70° |
| Rapier | LN 30, Blindfire 30, optical 20 | 6.8 / — | 0.4–30 | 60° |

EWRs (detection only): `1L13 EWR` 300, `55G6 EWR` 400, `FPS-117` 463.

### Template layouts

ED templates place the TR/STR (or PCP) at the group origin. Typical launcher distances from it: SA-2 ~100 m, SA-3 ~50 m, SA-5 110–170 m, SA-6/SA-11 ~100 m, SA-10 ~85 m, Hawk 145–180 m, Patriot 110–325 m. Supply trucks sit within 200 m.

`../dcs-lua/examples/generate-sam-site-static-templates.lua` generates static templates with launcher rings for SA-2, SA-3, SA-5, SA-6, and Hawk.

### Live lookup

In the GUI env with the ME open:

```lua
local u = me_db.unit_by_type["S_75M_Volhov"]
-- ME rings
return { u.DetectionRange, u.ThreatRange, u.ThreatRangeMin, u.AuthoritySector }
-- Launcher station: u.WS[1].angles = {{azLeft, azRight, elMin, elMax}} (radians)
-- u.WS[1].LN[1].distanceMin/distanceMax, u.WS[1].LN[1].depends_on_unit
```

Placed units in the open mission store their drawn rings in `unit.zones` (`classKey`, `radius`) under `me_mission.mission.coalition[*].country[*].vehicle.group[*].units`.
