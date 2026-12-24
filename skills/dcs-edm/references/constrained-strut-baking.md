# Constrained rigid-bone struts under animated parents

Use when a strut follows IK or Child Of correctly in Blender but detaches or drifts in ModelViewer. Part of `dcs-edm`; general armature and Action rules stay in its SKILL.md.

## Exporter model

- Diagnose the symptom as an **exported-matrix/keys** problem first. The installed exporter (`io_scene_edm/export_armature.py`, `animation.py`, `collection_walker.py`) builds rest-relative bone transforms, inserts the armature object's `matrix_local` and its inverse around bone animation, and attaches rigid bone-parented objects through a transform at the bone tail `(0, bone.length, 0)` followed by the object's local transform. It exports keyed transforms, not evaluated IK or Child Of constraints.

## Inspect

- Inspect the armature's `matrix_local` (not just its displayed rotation/scale), parent and parent inverse, bone rest matrices, mesh `matrix_local`, and animated argument ownership.
- `Keep Transform` when parenting an armature under a rotated or scaled gear control can leave compensating rotation/scale in `matrix_local`; a neutral pose that looks correct in Blender is not proof of correct EDM motion. Empty display size is not object scale.
- In Blender 4.5, check that Action groups and fcurves are unmuted for playback. Set a Child Of inverse through the operator with the intended active pose bone rather than assuming a world-matrix inverse has the right constraint space.

## Repair (on a copy)

- Hold the parent gear extension at neutral, record evaluated world bone and mesh transforms, remove unwanted armature local rotation/scale while preserving its parent-relative placement, and rebase rest bones and child attachments to preserve the recorded world pose. Re-evaluate at frame 100 before baking.
- Do not simply apply armature transforms or rewrite `matrix_world` while Actions are active: parent inverses, constraints, and fcurves can change the result.
- Perform edit-bone writes in a verified Armature Edit Mode context; restore bone connection flags after any temporary disconnection.

## Bake

- Sample each argument's evaluated pose with unrelated arguments held at neutral.
- Root quaternion: `rest.inverted() @ pose`. Child quaternion: `(parent_rest.inverted() @ rest).inverted() @ (parent_pose.inverted() @ pose)`. All matrices in armature space.
- Key only channels the exporter needs on the export rig, typically upper/lower strut rotations. Keep connected-bone location zero; put any required translation on an unconnected bone.
- Choose consistent quaternion signs across samples, use linear keys on frames `0..200`, and check the neutral at frame 100.
- If the source compression driver is muted, explicitly evaluate its fcurves when sampling; scene playback does not reflect them.
- Keep extension (commonly right 3 / left 5) fixed while baking compression (right 4 / left 6). Validate each separately and together in ModelViewer.
- This is a diagnostic procedure, not a one-click conversion: compare source/evaluated and exported strut positions at neutral, endpoints, and intermediate values before accepting a bake.
