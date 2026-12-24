# Connector names used by DCS

A connector is an Empty with `Obj.type` = `CONNECTOR`. DCS finds it by its exact name. Some names are fixed (below), others are chosen in the Lua descriptor (`connector = "..."`, `center`, `pointer`, `connector_name`).

## Aircraft

| Connector | Use |
| --- | --- |
| `launch_bar_point` | at the nose gear: hookup point of the catapult shuttle |
| `hook_point` | at the arresting-hook tip. Also needs the `COLLISION_LINE` `HOOK` (pivot to tip when lowered; stowed, above the body floor: `dcs-suspension` "Body contact"). Animate both on argument 25 (`dcs-aircraft` "Carrier operations") |
| `AIR_REFUELING_PROBE` | refuelling point of probe receivers. Parent it to the probe-extension node so it follows the extended probe (`dcs-aircraft`) |
| `AIR_REFUELING_RECEPTACLE` | refuelling point of boom receivers; fallback for probe receivers |
| `PROP_LOCATOR_0`, `PROP_LOCATOR_1`, ... | positions of the prop blur discs (`propellorShapeType = "3ARG_PROC_BLUR"`). `SFM_Data.engine.prop_locations` overrides them |
| `FLOW_001`, `FLOW_002` | at the left and right wingtips: origin of the visible wingtip trails. They override `wing_tip_pos` for the trails. Parented to an argument-animated Empty, they move the trail origin. They do not move the wake vortices, which follow `wing_tip_pos` |
| `EXHAUST_1`, `EXHAUST_<n>_1` (`EXHAUST_1_1`, `EXHAUST_2_1`, ...) | spawn points of the EFM startup flame (`JetEngineStartup` subtype -1 and n-1; `../../dcs-aircraft/references/effects.md` "EFM side"). The flame goes along the connector's local +X: yaw the connector 180° to point it aft |
| `EXHAUST_<n>_<p>` | p = 1 ... cylinder count: piston stack-fire points of engine n (same file) |

**Internal cargo:** common names are `CARGO_VOLUME`, `RAMPA_PLATFORM` and a seat prefix such as `SIT_POINT`, used by `InternalCargo` in the descriptor. A paratrooper exit can have its own connector such as `AIRDROP_REAR` or `AIRDROP_RIGHT` (`InternalCargo.out_door.*.door_connector_name`). The names must match the descriptor exactly. Put the cargo connector into the usable volume, and point ramp and airdrop connectors toward the exit. The door's animation and mechanism belong to the aircraft descriptor and the model, not to the connector.

## Cockpit

- **Clickables:** the connector's name is the key in `elements` (`dcs-cockpit`). Its cube is only a guide in the viewport. `scaffold_clickable()` creates one with its animation control.
- **Displays with three connectors:** put `CENTER` at the centre of the display, and `RIGHT` and `DOWN` at its real half-width and half-height. The distances between the connectors set the display area. The render surface can be larger, as a border. The displayed size of a connector has no effect. Example: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit.py`.
- **Mirrors:** `cockpit-lighting-and-mirrors.md`.

## Ground units, ships, cargo

Place `master_coupler_point` at the tractor’s fifth wheel and `slave_coupler_point` at the trailer’s kingpin. For a semitrailer whose model origin is directly under the kingpin, place the slave connector slightly forward of local `x=0`. With `AttachTrailer` → **FROM START**, the Dorsey spawns inverted at `x=0` and upright at `x=+0.01 m`. Check the parked pose before towing: motion can right the trailer and hide the setup error.

Turret pivots, sights, muzzles and missile rails are named in the descriptor (`dcs-surface-unit` "Weapon stations"; example `$OPSDCS_ROOT/Mods/tech/gunnery-stand/Shapes/Sources/build_gunnery_stand.py`). Sling cargo uses `AttachPoint`: `collision-gear-cargo.md`.
