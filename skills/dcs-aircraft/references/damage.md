# Aircraft damage model

## Damage cells (`Damage.lua`)

- `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Damage.lua` defines `damage_cells` name-to-index mappings, global tuning constants, `planes_dmg_properties` presets, and `planes_dmg_parts` breakoff debris slots ("Breakoff debris").
- `critical_damage` is the destruction threshold of a cell, separate from the unit life (`shape_table_data` `life`); `damage_boundary` is a fraction of it (both: `references/stubs/aircraft-damage.lua`).
- Aircraft damage tables use numbered cells (`[35] = {...}`) or named cells (`["WING_L_IN"] = {...}`) converted with `verbose_to_dmg_properties(...)`; conversion preserves `critical_damage`.
- Cell fields include `args` for visual arguments, `deps_cells` and `children` for dependencies, and `droppable`, `construction`, `innards`, and `failures` for additional structural behavior.
- To add progressive visual damage to an editable aircraft model, inventory its `Damage` cells, collision-shell regions, existing `args`, and render meshes. Map each intended cell argument explicitly to EDM render geometry; cell names, shell names, and argument numbers are distinct. Use `dcs-edm` for mesh assignments, damage materials, textures, and ModelViewer validation; use `dcs-livery` only for optional texture replacements on an existing damage-enabled material. Detached-part meshes and `DamageParts` are separate from texture masks.
- Damage examples: `$USERPROFILE/Saved Games/DCS/Mods/aircraft/AI_Lancaster/Lancaster_damage.lua` and `Lancaster.lua` (verbose conversion, `XRayShape`, and collision shapes). The Lancaster's non-flyable aircraft descriptor has unusually detailed `damage_boundary`, `children`, `innards`, `construction`, `skin`/`wall` thickness, and droppable-cell definitions; “AI” here means non-flyable aircraft, not mission AI scripting.
- This shared damage-table baseline covers aircraft and helicopters; surface-unit damage belongs to unit-specific ground/naval descriptors.
- FM suspension `damage_element` refers to a numeric cell in the aircraft `Damage` map. `verbose_to_dmg_properties(...)` converts named cells to numeric indexes using `Damage.lua`; `WHEEL_F`, `WHEEL_REAR`, and `FRONT_WHEEL` map to 83, `WHEEL_L` and `LEFT_WHEEL` to 84, `WHEEL_R` and `RIGHT_WHEEL` to 85, `WHEEL_FL` and `WHEEL_AUX_L` to 173, and `WHEEL_FR` and `WHEEL_AUX_R` to 174 (four-wheel example: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/`). Match the cell to the aircraft's wheel layout rather than treating 83 as always the nose wheel.
- Aircraft structural `Damage` and flyable cockpit-device `Damage` tables are separate definitions. Use the aircraft map for suspension-cell references.
- `verbose_to_dmg_properties(verbose_table, alias_table)` resolves each cell name through `damage_cells`, then the optional `alias_table`. Remaining names get new indices starting at `damage_cells.MaxValue` (175), in alphabetical order, so custom cell names are valid.
- Cells outside the built-in `damage_cells` list only accumulate damage and drive their `args`; they have no built-in effect on flight behavior, smoke, or fire.

## Hits, cell damage, and breakoff

- A hit damages the cell whose `COLLISION_SHELL` in the collision model has the cell's name (`WING_R_OUT`, `AILERON_R`, `ENGINE_1`, ...); `COLLISION_LINE` segments bind the same way (`WHEEL_F`/`WHEEL_L`/`WHEEL_R` or their aliases `FRONT_WHEEL`/`LEFT_WHEEL`/`RIGHT_WHEEL` for cells 83–85). The cells of body lines also decide how the body rests on the ground (`dcs-suspension` "Body contact"). The engine works with cell indices; `damage_cells` in `Damage.lua` maps names to indices (`WING_L_OUT = 23`, `WING_R_OUT = 24`), and numeric `Damage` tables work the same.
- Shell and line names must match `Damage` cells one to one, in both directions. `dcs.log` reports mismatches when the unit spawns, followed by `Corrupt damage model`:
  - `No property record for cell "X"` / `for segment "X"`: a shell or line without a cell; its hits only reduce unit life.
  - `No cell for property records A B ...`: cells without a shell or line (unnamed indices appear as `CELL#n`); they cannot be hit directly.
- Each hit raises the cell's damage arguments. Before destruction an argument stops at an aircraft-dependent ceiling below `1.0`.
- Only a cell with `droppable = true` is destroyed once its damage exceeds `critical_damage`: its arguments jump to `1.0`, unit life drops sharply, and debris spawns. With `droppable = false` the cell keeps taking damage at the ceiling but never breaks off.
- AI aircraft spawned on the ground (parking or ground start, cold or hot) take no damage and report no `S_EVENT_HIT` for about 27.6 s after spawning; a hit just before the end is applied when it ends. Ground vehicles take damage at once.
- Debris is visual only; it is not a world object in SSE `world.searchObjects` or Export `LoGetWorldObjects()`.
- On the main model, hide the lost part and show a stump through EDM visibility on the cell's damage argument, switching at about `0.99`; see `dcs-edm` "EDM damage textures". Smaller parts can also vanish through visibility alone at lower argument values, without debris.

## Breakoff debris

Two definitions name the falling debris models (separate EDMs, conventionally `<model>_oblomok_<part>`):

| | Fixed slots | Per-cell shape |
| --- | --- | --- |
| Definition | Aircraft `DamageParts = { [slot] = "<debris shape>" }`, or `planes_dmg_parts[<type>]` in `Damage.lua` | Cell `droppable = true` plus `droppable_shape = "<debris shape>"` |
| Mapping | Built-in cell-index → slot rule with fixed slot meaning: `[1]` right wing (cell 24 `WING_R_OUT`), `[2]` left wing (cell 23 `WING_L_OUT`), `[3]` nose, `[4]` tail; helicopters also `[5]` main rotor/blade and `[8]` cargo (AB-212). Omit unused slots. | The cell names its own debris model. It needs no `DamageParts` entry and replaces the cell's slot. |
| Examples | F-5E, Lancaster, ED WWII modules (`-- wing R`, `-- wing L`, `-- nose`, `-- tail` comments), `Damage.lua` presets | C-130J (`C_130J_30.lua`: wings, stabilizers, rudder, ailerons), OH-58D (rotor blades) |

- Both definitions require a destroyed cell; `droppable` defaults to true, and `droppable = false` holds the cell at its ceiling ("Hits, cell damage, and breakoff") so nothing breaks off.
- `deps_cells` lists cells lost with a destroyed cell; C-130J `WING_L_IN` takes `WING_L_OUT`, `FUEL_TANK_LEFT_SIDE`, and `ENGINE_1`.
- A breakable cell's fire slot burns on in the air after breakoff, unless the cell is lost through `deps_cells`. Place that `fires_pos` slot on the part that remains, or list the cell in the `deps_cells` of the cell that breaks it off.
- Fire slots belong to fixed damage cells ("Fire slots"), so a slot only burns if the aircraft defines that cell and a matching collision shell. Engine fire needs `ENGINE_L`/`ENGINE_R` or `ENGINE_L_OUT`/`ENGINE_R_OUT`; `ENGINE_1`–`ENGINE_4` never burn.
- The C-130J also lists every `droppable_shape` model in its `DamageParts` (`[1]`..`[7]`) in an order unrelated to the fixed slots; with per-cell shapes that order has no effect.
- The debris model receives the part's damage state; give it the same damage material as the main model.
- Reference fixture with one wing per style (left slot `[2]`, right `droppable_shape`): `$OPSDCS_ROOT/Mods/aircraft/debug-mod/debug-mod.lua`, model builder `Shapes/Sources/build_debug_mod.py`, test notes in `EFM/README.md`.

## Fire slots

`fires_pos` positions by slot; destroying the slot's cell lights the fire.

| Slot | Airplane | Helicopter (untested) |
| --- | --- | --- |
| `[1]` | fuselage, `MAIN`/`FUSELAGE_RIGHT_SIDE` 10 (no fire observed) | fuselage, `MAIN` 10 |
| `[2]` | right inner wing, `WING_R_IN` 36 | left engine, `ENGINE_L` 11 |
| `[3]` | left inner wing, `WING_L_IN` 35 | right engine, `ENGINE_R` 12 |
| `[4]` | right wing center, `WING_R_CENTER` 30 | tail, `TAIL` 55 |
| `[5]` | left wing center, `WING_L_CENTER` 29 | left fuel tank, `FUEL_TANK_LEFT_SIDE` 61 (alias `FUEL_TANK_F`) |
| `[6]` | right outer wing, `WING_R_OUT` 24 | right fuel tank, `FUEL_TANK_RIGHT_SIDE` 62 (alias `FUEL_TANK_B`) |
| `[7]` | left outer wing, `WING_L_OUT` 23 | |
| `[8]` | right inner engine, `ENGINE_R` 12 | |
| `[9]` | left inner engine, `ENGINE_L` 11 | |
| `[10]` | right outer engine, `ENGINE_R_OUT` 18 | |
| `[11]` | left outer engine, `ENGINE_L_OUT` 17 | |

## X-ray damage model (`XRayShape`)

- `XRayShape = "<edm>"` routes hits through the X-ray model: the round is ray-cast through the X-ray shells, each innard's `skin` and `wall` decide penetration, and the innard type sets the effect (fuel tank fire, system failures, crew injury). Shell model: `dcs-edm`.
- Cell `construction` and `innards` act only with `XRayShape`; without it they have no effect.
- Innard ids follow fixed types with an index; copy them from the official warbirds (`MosquitoFBMkVI.lua`, `P-51D.lua`) and `AI_Lancaster/Lancaster_damage.lua`: `XFuelTank<n>`, `XCrew<n>`, `XArmor<nn>`, `XEng<n><Part>` (`Case`, `Carb`, `OilTank`, `WaterRadiator`, …; `<n>` = engine), `XSpar…` (any suffix), `XJoint`.
- Every shell in the X-ray model needs an innard with its id in a cell's `innards`; a missing one logs `No property record for innard "X"`, then `Corrupt damage model` / `Invalid Unit Module`, and the unit does not spawn.
- Innard effects (crew, engines) act only on an active aircraft: hits on a parked cold (`uncontrolled`) AI damage the cells but trigger no innard effect; with engines running they do.
- Set innard `skin` and `wall` (metres) to the real part's material and thickness. Against 12.7 mm, about 3.3 cm of `Steel` or `CastIron` stops the round; HE fragments pass only thin skin. Limits per weapon and material: "X-ray penetration limits".
- Innards along the round's path act in sequence and their thicknesses add up; a stopped round leaves the innards behind it untouched. Penetration falls with range (about −30 % at 400 m for 12.7 mm) and with the impact angle (at 60° from perpendicular, about a third of the head-on thickness stops the round).
- A penetrating hit on an `XCrew<n>` shell kills the crew: `S_EVENT_PILOT_DEAD` (9), then `S_EVENT_UNIT_LOST` (30). An `XArmor<nn>` innard in front of it shields the crew by its `skin` and `wall`.
- A penetrating hit on an `XFuelTank<n>` (fuel from `M_fuel_per_tank`) sets the aircraft on fire and costs most of its life within a few hits; a burning fuel leak shows at the hit point. Without `XRayShape` the same hits show no leak or fire.
- A penetrating hit on `XJoint` destroys its droppable cell.
- A wing breaks through its `XSpar…` innard: each round that penetrates it weakens the spar until the cell is destroyed. `construction.spar` sets the spar strength, weakest to strongest: `Rod`, `Truss`, `FlangeBeam`. A spar innard the round does not penetrate keeps the wing intact.
- `XEng<n>Case` needs a piston engine: on a jet, the first hit on it crashes DCS. `XEng<n>Carb` works on a jet.
- A penetrating hit on `XEng<n>Carb` sets that engine on fire within a few hits: unit life drops to about a quarter and the AI aborts its mission (event 38). `XEng<n>OilTank`, `XEng<n>WaterRadiator`, `XEng<n>Case` and `XEng<n>KillTrigger` alone show no effect at idle. An engine shutdown (`S_EVENT_ENGINE_SHUTDOWN`, 19; propeller rpm arg 475+ drops to 0) needs several penetrated engine parts and depends on where the rounds pass; no single part reliably shuts the engine down. Hits on stopped engines damage the cell but do not prevent a later start.
- Reference fixture: debug-mod X-ray model, `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/README.md` "X-ray damage fixture".

## X-ray penetration limits

Values for innard `skin` + `wall` (thickness in metres) in the `XRayShape` model. A round penetrates an innard
plate when its `wall` is below the limit for that weapon and material; the limits are
deterministic. Set `skin` to the real material of the part and `wall` to its real thickness.

### Single plate, crew behind it

Plate innard `XArmor00`, crew innard `XCrew0` directly behind it; penetrated = crew killed. Range 40 m, target an
active AI aircraft (engines running), fire starting 30 s after the target spawned.

| Weapon | Material | penetrated at `wall` | stopped at `wall` | Limit |
| --- | --- | --- | --- | --- |
| 12.7 mm (M2) | `Steel` | 0.030 | 0.035 | ~3.3 cm |
| | `CastIron` | 0.030 | 0.035 | ~3.3 cm |
| | `Aluminum` | 0.11 | 0.12 | ~11.5 cm |
| | `ReinforcedGlass` | 0.10 | 0.15 | ~12 cm |
| | `Glass` | 0.30 | 0.45 | ~37 cm |
| | `Plastic` | 0.3 | 0.6 | ~45 cm |
| | `Fabric` | 2 | 5 | ~3.5 m |
| | `Plywood` | 3 | 4.5 | ~3.7 m |
| | `Rubber` | 4 | 8 | ~6 m |
| 100 mm AP (KS-19 `KS19_100AP`) | `Steel` | 0.20 | 0.40 | 20–40 cm |
| 57 mm HE-T (S-60) | `Aluminum` | 0.01 | 0.05 | 1–5 cm |
| | `Steel` | – | 0.01 | < 1 cm |
| | `Fabric` | 0.5 | – | > 0.5 m |
| 88 mm HE (Flak 18 `Flak18_Sprgr_39`) | `Steel` | – | 0.02 | < 2 cm |
| | `Aluminum` | – | 0.05 | < 5 cm |

- Relative to steel against 12.7 mm: aluminium ≈ 3.5×, reinforced glass ≈ 4×, glass ≈ 11×, plastic ≈ 14×,
  fabric and plywood ≈ 100×, rubber ≈ 180× the thickness.
- HE shells penetrate only thin skin with their fragments, but drive the hit cell's damage to its ceiling and
  splash neighbouring cells.

### Several plates, range, angle (12.7 mm, `Steel`)

- Plates along the round's path add up: two 0.02 plates stop a round that passes each one alone.
- Range: limit ~3.3 cm at 40 m, ~2.8 cm at 200 m, ~2.3 cm at 400 m.
- Impact angle from perpendicular: ~1.5–2 cm stops at 45°, ~1.1 cm at 60° (head-on ~3.3 cm). Near the limit at an
  angle the result depends on where the round meets the plate.

### Spar (`construction.spar`)

12.7 mm hits through an `XSpar…` innard (`Aluminum`, `wall = 0.005`) until the wing cell is destroyed: `Rod` 1,
`Truss` 2–3, `FlangeBeam` 4–5.

### Cell skin (`construction`)

Damage per 12.7 mm hit on a body cell without innards in the path (cell damage arg increase per hit after the
first): `Aluminum` durability 1 +0.057, durability 10 +0.006, `Steel` +0.065; `Fabric` reaches the ceiling on the
second hit.
