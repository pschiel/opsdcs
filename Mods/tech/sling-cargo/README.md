# sling-cargo

This mod adds sling-load cargo versions of 81 ground units, from AA guns and radars to light armour and
artillery. Each cargo reuses the stock or CurrentHill model and adds the parts it needs to work as cargo:
a collision shell with ground contact lines, sling physics data and an attach point on the roof. Without
these, the model sinks into the ground or jumps on the hook.

All cargos were generated in bulk by the scripts listed below, so the mod also serves as a worked example
of how to make cargo statics.

`Cargo Test` is a reference cargo with its own model, built from a Blender script.

## Installation

1. Copy this folder to `Saved Games/DCS/Mods/tech/sling-cargo`.
2. Copy the `Data` folder into the DCS installation folder (`<DCS>/Data/*.csv`). DCS reads cargo CSVs only
   from there.
3. Without the CH asset packs, use `entry-no-ch.lua` as `entry.lua`.

Restart DCS after installing or updating.

## Use

Mission Editor: Static objects → Cargos, **[ops] … Cargo**. Masses are capped so the CH-47 can lift
the heavier ones.

The mission script `Scripts/sling-cargo-mission.lua` (MISSION START → DO SCRIPT FILE) turns a cargo into
the live unit when it is set down, and offers nearby units for conversion to cargo in the F10 menu.

## Scripts

Details are in each script's header comment.

| Script | Purpose |
|---|---|
| `Shapes/Sources/build_cargo_collisions.py` | Builds the collision EDMs from `cargo_collision_bounds.json` (Blender + ED exporter) |
| `Shapes/Sources/build_cargo_test.py` | Builds the self-contained `cargo_test` reference cargo |
| `Scripts/cargo-bounds-harness.lua` | Collects live model bounds into `cargo_collision_bounds.json` |
| `Scripts/build-cargo-csv.py` | Writes the data CSVs; `--deploy` copies them into the DCS install |
| `Scripts/set-attach-points.py` | Inserts a default `AttachPoint` where a definition has none |
| `Scripts/cargo-test-harness.lua` | In-mission hook/hold/release test with the CH-47 in `Missions/Single/Sling Cargo - Caucasus - Test Harness.miz` |
| `Scripts/run-cargo-validation.py` | Runs the harness over all cargos through opsdcs-api and writes a JSON report |
| `Scripts/review-attach-point.py` | Spawns one cargo and keeps it hooked to review its attach point |

## List of cargo statics

`Max kg` is the maximum mass accepted by the cargo definition.

### Air defense

| Name | Max kg | Shape |
|---|---:|---|
| AAA 8.8cm Flak 18 | 4000 | `flak18` |
| AAA 8.8cm Flak 36 | 4500 | `flak36` |
| AAA 8.8cm Flak 37 | 5000 | `flak37` |
| AAA 8.8cm Flak 41 | 6000 | `flak38` |
| AAA Bofors 40mm | 2300 | `bofors40` |
| AAA Fire Can SON-9 | 6500 | `son-9` |
| AAA Flak 38 20mm | 1000 | `flak30` |
| AAA Flak-Vierling 38 Quad 20mm | 1500 | `flak38` |
| AAA Kdo.G.40 | 1800 | `KDO_Mod40` |
| AAA KS-19 100mm | 9200 | `KS-19` |
| AAA M1 37mm | 2500 | `M1_37mm` |
| AAA M45 Quadmount HB 12.7mm | 1100 | `M45_Quadmount` |
| AAA QF 3.7 | 8000 | `QF_37_AA` |
| AAA S-60 57mm | 4700 | `S-60_Type59_Artillery` |
| AAA ZU-23 on Ural-4320 | 9200 | `Ural_ZU-23` |
| Allies Rangefinder DRT | 4500 | `Bedford_MWD` |
| HQ-7 LN | 9000 | `hq7_ln` |
| HQ-7 Self-Propelled LN | 9000 | `hq7_ln` |
| HQ-7 Self-Propelled STR | 9000 | `hq7_str` |
| Maschinensatz 33 Gen | 3000 | `Maschinensatz_33` |
| SAM Avenger Stinger | 4200 | `HMMWV_M973` |
| SAM Chaparral M48 | 10500 | `M48` |
| SAM Hawk CWAR AN/MPQ-55 | 2200 | `hawk-cwar` |
| SAM Hawk LN M192 | 9000 | `hawk-pu` |
| SAM Hawk Platoon Command Post PCP | 3000 | `hawk-cv` |
| SAM Hawk SR AN/MPQ-50 | 5000 | `hawk-rls` |
| SAM Hawk TR AN/MPQ-46 | 6500 | `hawk-upr` |
| SAM NASAMS C2 | 5000 | `NASAMS_Command_Post` |
| SAM NASAMS LN AIM-120B | 5000 | `NASAMS_Missile_Launcher` |
| SAM NASAMS LN AIM-120C | 5000 | `NASAMS_Missile_Launcher` |
| SAM NASAMS SR MPQ64F1 | 4500 | `NASAMS_Radar_MPQ64F1` |
| SAM Patriot C2 ICC | 7500 | `patriot-kp` |
| SAM Patriot ECS | 7500 | `patriot-ECS` |
| SAM Rapier Blindfire TR | 5000 | `rapier_fsa_blindfire_radar` |
| SAM Rapier LN | 2000 | `rapier_fsa_launcher` |
| SAM Rapier Tracker | 1500 | `rapier_fsa_optical_tracker_unit` |
| SAM SA-2 S-75 Guideline LN | 7000 | `S_75_Launcher` |
| SAM SA-2 S-75 RD-75 Amazonka RF | 8000 | `RD_75` |
| SAM SA-9 Strela 1 Gaskin TEL | 7500 | `9p31` |
| SL Flakscheinwerfer 37 | 8000 | `flak37` |
| SPAAA HL with ZU-23 | 6000 | `ttHL-zu23` |
| SPAAA LC with ZU-23 | 4500 | `tt70-zu23` |
| [CH GER] Skyshield C-RAM Gun | 4600 | `CH_Skyshield_Gun` |
| [CH GER] Wiesel 2 Ozelot VSHORAD | 4780 | `Wiesel2_Ozelot` |
| [CH SWE] RBS 90 Stationary SAM LN | 100 | `RBS-90-lod0` |

### Armored

| Name | Max kg | Shape |
|---|---:|---|
| APC M2A1 Halftrack | 9300 | `M2A1_halftrack` |
| APC Sd.Kfz.251 Halftrack | 7800 | `Sd_Kfz_251` |
| ATG HMMWV | 5000 | `HMMWV_M1045` |
| Car Daimler Armored | 7600 | `Daimler_AC` |
| Scout BDRM-2 | 7000 | `brdm-2` |
| Scout Cobra | 4800 | `Otokar_Cobra` |
| Scout HL with DSHK 12.7mm | 7500 | `ttHL-dshk` |
| Scout HL with KORD 12.7mm | 7500 | `ttHL-kord` |
| Scout HMMWV | 4600 | `HMMWV_M1043` |
| Scout LC with DSHK 12.7mm | 7500 | `tt70-dshk` |
| Scout LC with KORD 12.7mm | 7500 | `tt70-kord` |
| Scout M8 Greyhound AC | 7800 | `m8_greyhound` |
| Scout Puma AC | 8500 | `Sd_Kfz_234_2_Puma` |
| Tk Tetrarch | 7600 | `Tetrarch` |
| Tractor M4 High Speed | 8500 | `M4_Tractor` |
| [CH GER] Eagle IV MRAP | 8000 | `CH_EagleIV` |
| [CH GER] Wiesel 1A4 AWC | 2800 | `Wiesel1A4` |
| [CH USA] Oshkosh L-ATV (M2) | 6400 | `OshkoshLATV_M2` |
| [CH USA] Oshkosh L-ATV (Mk19) | 6400 | `OshkoshLATV_MK19` |
| [CH USA] Oshkosh M-ATV MRAP (Mk19) | 10000 | `OshkoshMATV_MK19` |
| [CH RUS] Tigr-M | 7000 | `TigrM` |
| [CH SWE] Volvo 740 IFV | 3000 | `Volvo740-lod0` |
| [CH UKR] BRDM-2L1 ARV | 7000 | `BRDM-2L1` |
| [CH UKR] Kozak-5 APC | 8000 | `Kozak5` |
| [CH UKR] KrAZ SPARTAN APC | 8800 | `KrAZ_Spartan` |

### Artillery

| Name | Max kg | Shape |
|---|---:|---|
| FH LeFH/18 105mm | 1900 | `LeFH_18-40-105mm` |
| FH M2A1 105mm | 2200 | `M2A1-105mm` |
| FH Pak 40 75mm | 1500 | `Pak40` |
| MLRS HL with B8M1 80mm | 11000 | `ttHL-B8M1` |
| MLRS LC with B8M1 80mm | 11000 | `tt70-B8M1` |
| Mortar 2B11 120mm | 250 | `2b11` |
| SPM 2S9 Nona 120mm M | 9000 | `2-c9` |
| SPH Sd.Kfz.124 Wespe 105mm | 11000 | `Wespe124` |
| [CH USA] M777 LTH M795 | 4100 | `M777` |
| [CH USA] M777 LTH M982 Excalibur | 4200 | `M777` |

### Special

| Name | Max kg | Shape |
|---|---:|---|
| Arleigh Burke IIa | 10000 | `Arleigh_Burke_IIa` |
