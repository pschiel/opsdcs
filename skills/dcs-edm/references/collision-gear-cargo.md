# Collision helpers: swinging gear and sling cargo

### Landing gear that swings outboard with strut compression

Retraction follows other rules: `dcs-suspension` "EDM contact helpers".

- Put each rigid gear leg's pivot at its fixed upper attachment. Rotate the leg outward under its suspension argument; do not scale the strut to imitate compression.
- Carry the wheel along the leg's arc. Counter-rotate the wheel assembly about its axle if the tire must remain upright, and keep wheel spin on a separate argument. Mirror left/right pivot positions and swing directions.
- Keep each named `COLLISION_LINE` vertically aligned with its ground reference: its lower endpoint must remain at the authored virtual-ground height throughout compression. If it follows the wheel sideways, translate the entire line horizontally on a separate argument-driven control; do not parent it to the leg that rotates with compression or animate its Blender Z / DCS vertical Y position. Check both endpoints at neutral, intermediate, and full compression.
- Check tire clearance and swept model bounds. Validate the exported motion in ModelViewer and the selected FM's contact behavior in DCS; visible motion alone does not prove the collision line drives physical contact.
- To synchronize with another gear's vertical travel `h(a)`, set the swing angle from neutral to `acos(cos(t0) - h(a) / R) - t0`, where `t0` is the neutral leg's outward angle from vertical (0 = vertical), `R` is the pivot-to-axle distance in the swing plane and `a` is the compression argument. Compare tire-bottom heights at several values with wheel spin held neutral; require `0 <= h(a) <= R * cos(t0)`.

### Sling-load cargo

- Create a `COLLISION_SHELL` and these eight required `COLLISION_LINE` corner names, built to the cargo extents:
  - lower corners: `ENGINE_R`, `MTG_L`, `RIGHT_GEAR_BOX`, `MTG_L_BOTTOM`
  - upper corners: `NOSE_RIGHT_SIDE`, `NOSE_LEFT_SIDE`, `NOSE_CENTER`, `PYLONL`
- Cargo with the shell floor and lower line endpoints at model Z=0 settles with its origin about 0.0245 m below flat terrain; lowering floor and lower endpoints by 0.0245 m puts the origin on the terrain (within 0.04 mm). Treat the offset as per-cargo, not a general EDM coordinate rule, and verify per cargo and surface. Whether the floor or the lines set contact is unknown.
- Add ordinary `COLLISION_LINE` edges where upper cargo geometry, rigging, or rope regions need physical contact. In the cargo template, `COCKPIT` is a four-edge collision-line mesh beneath the hook/ropes; its inherited name implies no cockpit-specific behavior, and it is not established as mandatory.
- Add a connector named `AttachPoint` at the sling-hook attachment position. With separate visual and collision EDMs in a cargo `.lods`, put `AttachPoint` in the visual EDM; a connector only in the collision EDM does not align the visible hook with the model's lifting point.
- Export the shell and named segments in the visual EDM or in a separate collision EDM selected by the `.lods` file's `collision_shell` field.
