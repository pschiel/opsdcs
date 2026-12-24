# Artillery behavior with FireAtPoint

Behavior of artillery units given a `FireAtPoint` task.

| Column | Meaning |
|---|---|
| Reaction | Database values `reactionTime` / `reactionTimeLOFAC` of the unit's launcher, in seconds (`-` = not set) |
| Delay | Measured time from the `FireAtPoint` order until the first shot (`S_EVENT_SHOT`) |
| Min, Max | Minimum and maximum firing range (`-` = no minimum) |
| Turns | Yes: the unit turns toward the target by itself. No: it fires only toward the direction it was placed in |
| Shapes | Model/shape names |

The first shot follows `reactionTime` plus aiming, or the shorter `reactionTimeLOFAC` when the unit sees the aim point itself (line of sight within its visual range). Time since spawn and alarm state do not change it. In DCS of December 2026 an M-109 took 7.4 s at 2 km with the aim point in sight and 105 s at 4–10 km, also at 8 km with line of sight.

The Delay column was measured in a DCS version from about 2024–2025, with reaction times shorter than today's `reactionTime` values. Live values: `db.Units.Cars.Car[i].WS[n].LN[m]` in the GUI Lua state.

## Self-propelled guns and mortars

| Name | Reaction | Delay | Min | Max | Turns | Shapes |
|---|---:|---:|---:|---:|:---:|---|
| SPH 2S1 Gvozdika 122mm | 100 / 3 | 7 s | 30 m | 15 km | yes | `2c1`, `2c1-d` |
| SPH M109 Paladin 155mm | 100 / 3 | 9 s | 30 m | 22 km | yes | `m-109`, `M-109_p_1` |
| SPH 2S3 Akatsia 152mm | 100 / 3 | 7 s | 30 m | 23 km | yes | `2-c3`, `2-c3_p_1` |
| SPH Dana vz77 152mm | 100 / 3 | 7 s | 30 m | 19 km | yes | `SpGH_Dana`, `SpGH_Dana_p_1` |
| SPH 2S19 Msta 152mm | 100 / 3 | 9 s | 30 m | 23 km | yes | `2-c19`, `2-c19_p_1` |
| SPH T155 Firtina 155mm | 30 / 3 | 9 s | - | 41 km | yes | `Firtina_T155_trs`, `Firtina_T155_trs_p_1` |
| SPH M12 GMC 155mm | 100 / - | 20 s | - | 18 km | yes | `m12`, `m12_p_1` |
| SPH Sd.Kfz.124 Wespe 105mm | 100 / 3 | 22 s | - | 10 km | yes | `Wespe124` |
| SPM 2S9 Nona 120mm M | 100 / 3 | 9 s | 30 m | 7 km | yes | `2-c9` |
| PLZ-05 | 40 / 3 | 9 s | 50 m | 23 km | yes | `plz05`, `plz05_dstr` |
| [CH USA] PzH 2000 SPG M1711 | 4 / 4 | 9 s | 50 m | 40 km | yes | `PzH2000`, `PzH2000-dest` |
| [CH USA] PzH 2000 SPG M982 Excalibur | 4 / - | 14 s | 20 km | 50 km | yes | `PzH2000`, `PzH2000-dest` |

## Towed guns and mortars

| Name | Reaction | Delay | Min | Max | Turns | Shapes |
|---|---:|---:|---:|---:|:---:|---|
| FH LeFH/18 105mm | 100 / 3 | 9 s | - | 10 km | yes | `LeFH_18-40-105mm` |
| FH M2A1 105mm | 100 / 3 | 6 s | - | 11 km | yes | `M2A1-105mm` |
| FH Pak 40 75mm | 2 / - | 5 s | - | 3 km | yes | `Pak40` |
| Mortar 2B11 120mm | 100 / 3 | 6 s | 30 m | 7 km | yes | `2b11` |
| [CH USA] M777 LTH M795 | 4 / 4 | 6 s | - | 23 km | no | `M777` |
| [CH USA] M777 LTH M982 Excalibur | 15 / - | 28 s | 20 km | 40 km | no | `M777` |
| [CH USA] M777 LTH M795 (MTVR) | 4 / 4 | 50 s | 20 km | 40 km | no | `M777_MTVR`, `M777_MTVR-dest` |
| [CH USA] M777 LTH M982 Excalibur (MTVR) | 15 / - | 77 s | 20 km | 40 km | no | `M777_MTVR`, `M777_MTVR-dest` |
| L118 Light Artillery | 15 / - | ? | 500 m | 17 km | no | broken |

## Rocket launchers

| Name | Reaction | Delay | Min | Max | Turns | Shapes |
|---|---:|---:|---:|---:|:---:|---|
| MLRS 9A52 Smerch CM 300mm | 100 / 3 | 180 s | 20 km | 70 km | yes | `smerch`, `Smerch_p_1` |
| MLRS 9A52 Smerch HE 300mm | 100 / 3 | 180 s | 20 km | 70 km | yes | `smerch`, `Smerch_p_1` |
| MLRS 9K57 Uragan BM-27 220mm | 80 / 3 | 180 s | 11 km | 35 km | yes | `Uragan_9k57`, `Uragan_9k57_p_1` |
| MLRS BM-21 Grad 122mm | 100 / 3 | 180 s | 5 km | 19 km | yes | `bm-21-40`, `BM-21-40_P_1` |
| MLRS M270 227mm | 100 / 3 | 180 s | 10 km | 32 km | yes | `MLRS`, `MLRS_P_1` |
| MLRS HL with B8M1 80mm | 15 / 3 | 32 s | - | 5 km | yes | `ttHL-B8M1` |
| MLRS LC with B8M1 80mm | 15 / 3 | 32 s | - | 5 km | yes | `tt70-B8M1` |
