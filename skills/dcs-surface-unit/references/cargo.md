# Sling-load cargo

Complete example: `$OPSDCS_ROOT/Mods/tech/sling-cargo/Database/Cargo/cargo_test.lua`, registered through `add_cargo.lua`; `Shapes/Sources/build_cargo_test.py` builds its visual and collision EDMs. Stock: `$DCS_GAME_ROOT/CoreMods/tech/C-130-Assets/Database/db_C130_Cargos.lua`. Collision EDM: `dcs-edm`.

## Descriptor

- A cargo is its own descriptor for `add_surface_unit(...)`, not the `GT` table of the unit it looks like: set its name, shape, life and mass explicitly.
- `attribute = {"Cargos"}`, `category = "Cargo"`, `couldCargo = true`, and `mass`, `minMass`, `maxMass` in kg. `mass` is the Mission Editor default, `minMass` and `maxMass` its editable range. Fixed mass: set both to `mass`.
- `shape_table_data` registers a new shape or `.lods` wrapper. For a shape that is already registered, pass `shape_table_data = {}`, so that it is not registered twice.
- Hook: the `AttachPoint` connector of the visual model. Without one, set `AttachPoint = {x, y, z}` in the descriptor, about 0.1 m below the top surface it rests on, so that the hook touches the model. Without both, the hook floats 2 m above the model box.
- Draw argument `540` is 0 unhooked and 1 hooked, e.g. to show ropes only while hooked.

## Aerodynamic data

- DCS reads `$DCS_GAME_ROOT/Data/<ShapeName>.csv`, not `Saved Games/DCS/Data`, and not a file named after the unit's `Name`. Example: `Name = "l118"`, `ShapeName = "l118_cargo"`, file `Data/l118_cargo.csv`. `ShapeName = "foo"` can be `foo.edm` or `foo.lods`; the file is `foo.csv` even when `foo.lods` uses another EDM.
- DCS caches the CSV per session: a new or changed file needs a DCS restart.
- Without a CSV, the cargo shoots upward when hooked.
- Last sections, with DCS model axes (x forward, y up, z lateral) and L, H, W = size of the model box along x, y, z:

| Section | Value |
| --- | --- |
| `AERODYNAMIC AREAS` | `W*H; L*W; L*H` |
| `REFERENCE LENGTHS` | `max(W,H); L; L` |
| `MOMENTS OF INERTIA` | divided by mass, diagonal: `(W²+H²)/12; (L²+W²)/12; (L²+H²)/12` |
| `GEOMETRIC CENTER` | box center |
| `CENTER OF MASS` | box center in x and z, `min.y + 0.4*H` |

- Stock CSVs use the same inertia scale (`pipes_big_cargo`, 15 m: 18.75; `fueltank_cargo`, 3 m: 0.67) and have no `DAMPER COEFFICIENTS` line. If the inertia is too small for the size, the hooked cargo jumps or shoots off the ground: a CSV copied from a shorter cargo fails for a cargo longer than about 5.5 m.
- Generator: `$OPSDCS_ROOT/Mods/tech/sling-cargo/Scripts/build-cargo-csv.py` writes `Data/<ShapeName>.csv` from the live cargo bounds with the coefficient tables of the stock fuel tank; `--deploy` copies the files to `$DCS_GAME_ROOT/Data`.
