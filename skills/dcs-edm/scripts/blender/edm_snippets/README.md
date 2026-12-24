# EDM Blender snippets

Reusable Blender Python helpers for the official Eagle Dynamics EDM exporter. EDM conventions and the audit/approval workflow are in [`SKILL.md`](../../../SKILL.md#blender-helpers-edm_snippets); this file is the helper reference. `__init__.py` lists the public helpers; each module's docstrings hold full signatures.

## Load in Blender

Run in Blender's Python console, Blender MCP, or a background Blender process with the official EDM exporter installed and enabled:

```python
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(os.environ["OPSDCS_ROOT"]) / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

print(edm.inspect_exporter())
```

Import the package from its parent `scripts/blender` directory, not from inside `edm_snippets`. Derive the path from `OPSDCS_ROOT` rather than hard-coding a checkout location. An open Blender session keeps a loaded version: after changing the helpers, remove every `edm_snippets` entry from `sys.modules` before importing again. Run audits before changing a scene; for operations with `plan_*` and `apply_*` functions, inspect the plan and resolve its issues before applying it. Keep the source `.blend` unchanged unless a save or overwrite is explicitly requested.

## Helpers

### Exporter and materials

- `inspect_exporter()`: report the installed exporter API, material types, object properties, enums, and operators.
- `is_edm_material()`, `find_edm_nodes()` and `create_material_node()`: identify EDM materials, get their EDM nodes, and create a current exporter material node (with an `Int` `DecalId`, the only type that the exporter reads).
- `plan_edm_material_conversion(specifications, texture_root=...)` and `apply_edm_material_conversion(plan)`: review explicit Default or Glass EDM-socket texture choices before making the EDM surface active. Example: `{"Hull": {"family": "EDM_Default_Material", "textures": {"Base Color": "Hull.dds"}}}`. Default accepts the optional controls `transparency` and `shadow_caster`. Glass additionally requires explicit `glass_type`, `glass_transparency`, and `glass_shadow_caster` enum controls; set its filter with a `Glass Color (Color Filter)` texture or `"glass_color": (r, g, b)` (prefer the texture: `references/number-type-glass.md`). A loaded image is reused only if its Blender name exports the file's own name (also in `apply_edm_texture_assignments()`). Preserve the original Principled graph, material name, and object slots; review animated materials and Mirror separately. Full-graph texture audits still report missing images in inactive source nodes, while export preflight checks active EDM images. Use for imported Principled materials.
- `plan_edm_texture_assignments()` and `apply_edm_texture_assignments()`: validate and apply caller-supplied file-to-EDM-socket assignments without inferring texture roles. Use for existing EDM materials. Never infer RoughMet, normal, mask, or other roles from filenames when the assignment is ambiguous.
- `create_constant_material(name, color)`: create a new opaque constant-color EDM material without replacing an existing graph; accepts RGB or RGBA channels in `0..1`, with alpha `1` only. Set exporter transparency controls separately.
- `plan_prune_inactive_material_nodes(materials=...)` (one or more materials or names; default: all) and `apply_prune_inactive_material_nodes()`: preview and remove nodes outside the active EDM output graph. Use when the requested result excludes imported shader branches; present the exact node-removal list before applying.
- `plan_legacy_diffuse_shift(material_name, action_name, argument=..., edm_input=..., uv_layer=...)` and `apply_legacy_diffuse_shift(plan)`: transfer a reviewed legacy material `EDMDiffuseShift` Action to the official Mapping-node Location animation. Requires an existing active EDM image socket, matching UV layers on its users, and no existing Vector link or node-tree Action; preserves the source Action. Material-family and texture-role choices remain explicit.

### Audits (read-only)

- `audit_materials()`: report EDM graph, render slots, image, UV, inactive-node, shared-animation, and optional expected-input issues. Also errors: images behind another node, which the exporter ignores (`INDIRECT_IMAGE_LINK`), material versions that make the export fail (`OUTDATED_EDM_NODE`), a `DecalId` that would be exported as 0 (`DECAL_ID_NOT_EXPORTED`), and an exactly black Base Color, which also makes it fail (`BLACK_BASE_COLOR`). Warning: `Cockpit` glass without a normal map, so raindrops are not visible (`COCKPIT_GLASS_WITHOUT_NORMAL`). Empty collision-helper slots do not require render materials; pass `objects` to scope an export collection. For a project-defined material contract, pass `expected_inputs={...}`; do not impose Base Color, RoughMet, and Normal as universal requirements because EDM inputs are surface-specific and optional.
- `audit_textures()`: inventory image users and report paths, missing or packed files, source types, duplicate resource names, and image names that differ from their file (`RESOURCE_NAME_MISMATCH`: the EDM name comes from the Blender image name); pass `materials` to scope an export collection or `edm_only=True` to inspect only active EDM inputs.
- `audit_damage_setup(objects=..., expected_arguments=..., require_damage=False)`: inspect damage-material sockets and image files, whole-object arguments, `DMG_<arg>` groups, and source-mesh triangle coverage. Pass descriptor argument numbers explicitly; collision shells do not supply render-region ownership. Topology-changing modifiers need an evaluated-mesh review. Also run `audit_materials()` and `audit_textures()` for general graph and resource problems.
- `audit_collision(objects=..., expected_names=..., max_segments=16)`: report `COLLISION_SHELL` and `COLLISION_LINE` objects with parent, collections, world location, world bounds/size, element counts, shell material indices, and line segment endpoints (Blender world space, evaluated mesh). Pass names from the unit descriptor (ship `GT.DM` area names, FM `collision_shell_name` values, sling-cargo corner names) as `expected_names`; it reports missing names, unlisted names, and same-named objects without a collision type. Also flags multi-material shells, unapplied rotation/scale, animated or skinned helpers, and empty geometry. Collision kept in a separate `.lods` collision EDM is not in the render blend.
- `audit_custom_normals(objects=...)`: report meshes with imported corner normals opposing face normals; pass `bpy.data.collections["EXPORT"].all_objects` to scope an EDM export. Opposing normals require a winding check before repair; the audit does not edit mesh data.
- `audit_animation()`: report missing numeric prefixes, out-of-range keys, ignored non-armature NLA, non-exported channels, singular animated object bases, nested controls driven by the same argument, bone-parented objects with their own Action (`BONE_CHILD_ACTION_LOST`: the exporter drops it), moving render meshes below an armature (`MESH_UNDER_ARMATURE_ACTION`: the export fails), and armature Actions that NLA tracks replace (`ARMATURE_ACTION_IGNORED`). A nested-argument warning requires ModelViewer verification.
- `audit_source_format()`: flag Tobsen-legacy or mixed sources; see `references/tobsen-legacy-to-official-edm.md`.

### Textures

- `plan_relink()`, `apply_relink()`, and `restore_relink()`: preview, apply, and reverse texture-root changes with a manifest; prefer the original relative subfolder suffix, then exact filename or unique same-stem matching. Present the plan's ready, missing, ambiguous, and skipped results before applying. Distinguish path relocation from a filename or extension change; same-stem matches such as `.jpg` to `.jpeg` must be visible in the plan. Retain the manifest for `restore_relink()`. Relinking changes only the path: if the filename changes, rename the Blender image too, then run `audit_textures()`.

### Animation and controls

- `scaffold_argument(..., rotation_space="ABSOLUTE")` and `key_argument(...)`: map argument `-1..1` to frames `0..200`. Scaffolded location keys are pivot-relative; existing-object location and scale keys are absolute local values. Quaternion keys are absolute by default; use `rotation_space="PARENT"` for a rotation offset under a rotated parent or `"LOCAL"` for an offset after the control's neutral local rotation. A parented roll keyed to identity at argument zero can otherwise change the neutral child pose. `VISIBLE` keys are Boolean.
- `scaffold_clickable(mesh, collection, control_name, connector_name, argument, description, property_name, keyframes, connector_world=..., pivot_world=...)`: scaffold a rigid argument control and world-placed `CONNECTOR` under it. Include a neutral key at argument `0`; supply world-space coordinates for frame `100`. The connector's cube is only a viewport guide; define the actual interaction in the cockpit's `clickabledata.lua` using its name and argument.
- `scaffold_collision_box(collection, name, minimum, maximum)` and `scaffold_collision_line(collection, name, start, end)`: create a closed, outward-facing `COLLISION_SHELL` box or a one-segment `COLLISION_LINE` from world-space coordinates, with identity object transforms and one material index. Use the exact descriptor name (ship `GT.DM` area, FM `collision_shell_name`, sling-cargo corner); existing names are refused. Check the result with `audit_collision()`.
- `plan_swept_bounds(objects, frames)` and `scaffold_bounds(collection, name, plan)`: sample evaluated mesh geometry over animation frames and create an EDM `BOUNDING_BOX` of that size (its scale is half the size). Pass only intended render meshes; the plan restores the original frame.

### Rig conversion

- `compose_action_neutral_pose(rig, actions, base_pose=..., channel_owners=..., reference_frames=...)`, `plan_bone_hierarchy_transfer(rig, bindings, actions, neutral_pose=..., axis_matrix=...)`, and `apply_bone_hierarchy_transfer(plan, collection)`: convert rigid source bones to a parented Empty hierarchy using explicit Action ownership, bone-relative transforms, and authored keys; leave skinned armatures alone. Review shared-bone Action order (`action_order`), non-neutral operating poses (`operating_pose`), constrained motion (`constraint_policy`/`seed_actions`), and invertible scale references (`reference_frames`/`minimum_scales`). An unmatched Action or reference blocks transfer.
- `fit_bone_hierarchy_interpolation()`: add only poses required by measured source-motion error when Blender Bezier interpolation or source constraints cannot be exported directly. Run `audit_bone_hierarchy_motion()` **after** adding wheel roll or other controls; Blender geometry parity does not replace ModelViewer validation of the EDM.
- `audit_rigid_rotation_axis(rig, bone_name, bone_local_axis, control, mesh, axis_matrix=...)`: report the evaluated bone axis and pivot in the new control basis, compare the neutral wheel-face normal, and check face-normal stability plus centre drift over explicitly isolated roll frames. Specify a pivot or face normal when bone-head or automatic thin-axis inference does not match the geometry.
- `audit_rotation_axis_parent_states(control, local_axis, parent_deltas=..., expected_world_axes=...)`: compare the world axis after named parent-argument states against explicitly measured source axes. A passing isolated Action or wheel-roll check does not validate steering after gear extension.

### Snapshots and legacy conversion

- `plan_evaluated_export_snapshot(objects, axis_matrix=..., roles=..., connector_rotations=...)` and `apply_evaluated_export_snapshot(plan, collection)`: bake reviewed neutral meshes and typed Empties. Optional per-connector rotations replace Empty orientation while retaining converted position; originals remain intact.
- `plan_legacy_connector_orientations(connectors)`: calculate converted rotations and expected exported axes for selected Tobsen-source connector Empties using the two exporters' connector transforms. Pass `rotations` to the snapshot plan; use `audit_connector_axes(connectors, expected_axes, root_rotation=..., connector_rotation=...)` to compare signed exported forward/up axes.
- `plan_legacy_visibility_transfer(source_action, bindings, argument=...)` and `apply_legacy_visibility_transfer(plan)`: transfer an explicitly selected Tobsen mesh `hide_render` Action to shared argument-prefixed `Object.VISIBLE` keys on converted meshes; `hide_render=true` maps to `VISIBLE=false`. Inspect every source owner and target before applying.

### Effects

- `plan_overwing_vapor(objects, spacing=0.1, min_up=0.5, onset=..., peak=...)`, `write_overwing_vapor(plan, path)`, `read_overwing_vapor(path)`: sample upward-facing evaluated surfaces into the 10 over-wing vapor slices and write or read the `.owv`. `onset(x, y, z)` (vapor power at which a point appears; `None` leaves the point out, e.g. behind the wing's suction area) and `peak(x, y, z)` (its weight at full power) take DCS model coordinates: x forward, y up, z right. The file layout is in the module docstring.

### Export

- `preflight_export(filepath, overwrite=False)` and `smoke_test_export(...)`: validate Object Mode, the visible `EXPORT` collection, material/texture/animation audits, and destination before an explicit EDM export. They also report hidden subcollections, objects outside `EXPORT` that the exporter would include (`EXPORTED_OUTSIDE_EXPORT`), hidden parents (`PARENT_NOT_EXPORTED`), and Sun and Area lights (`UNSUPPORTED_LAMP`). An existing output requires `overwrite=True`; inspect Blender's operator reports. Passing preflight does not establish animation parity in ModelViewer or DCS.

## Mutation tracking

Mutating helper results include `tracking`: dirty state before/after and whether Blender created an undo checkpoint. The helper still applies an approved change if tracking fails; report its warning immediately because the title-bar `*` and exit save prompt may not appear. Review generated-name collisions and the scope of every bulk operation before applying a plan.

## Integration tests

`tests/test_export_traps.py` compares the checks with real exports, except cases that make the exporter fail (only audited; prints `EXPORT_TRAPS_OK`). `tests/test_material_helpers.py` checks material conversion, texture reuse, node pruning, box sizes, black materials, `DecalId` and `Cockpit` glass without a normal map (prints `MATERIAL_HELPERS_OK`). The other `tests/test_*.py` run the same way.

`tests/test_bone_hierarchy.py` creates a temporary scene, exercises nested bone transfer and export preflight, then exports an EDM and removes it. Run it with Blender, the official exporter enabled, and `OPSDCS_ROOT` set:

```text
blender --background --python "$OPSDCS_ROOT/skills/dcs-edm/scripts/blender/edm_snippets/tests/test_bone_hierarchy.py"
```

Success prints `BONE_TREE_FIXTURE_OK`. The test replaces Blender's current scene with an empty one; run it in a separate background process, not inside an open working scene.
