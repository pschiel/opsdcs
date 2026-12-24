# Action and NLA ownership, skinned animation

### Action and NLA ownership

- Ordinary objects and control empties export their active Action. Active NLA on non-armature objects is warned about and ignored by the installed official exporter.
- With NLA on, any track on an armature, also an empty one, replaces the bone movement in its active Action. `VISIBLE` keys in that Action still export. With NLA off, only the active Action exports.
- Armature NLA exports `CLIP` strips. Prefix each strip name with the argument number; the NLA path parses the strip name rather than relying on the Action name.
- Armature NLA reads Action keys directly and does not reproduce strip timing, scale, repetition, blending, or other Blender playback composition. Verify each argument independently in ModelViewer.
- The installed official exporter reads `CLIP` strips on muted armature NLA tracks. Remove a strip from the export armature to exclude its argument from the EDM.
- For cyclic gait Actions, match all animated transforms at the cycle bounds. Match transition endpoint poses to the adjacent gaits, and check consecutive runtime draw-argument values at handoffs; a continuous ModelViewer sweep does not test value jumps.
- Use quaternion curves for NLA bone rotation. Ordinary active Actions can export supported Euler or quaternion rotation curves.

### Skinned animation

- Keep the deformation modifier named exactly `Armature` and point it at the intended armature object.
- Remove location F-curves from connected pose bones before skinned EDM export. Use unconnected bones for animated translation.
- For ground-contact animation, check evaluated mesh contact vertices at keyed and intermediate frames. Use independent unconnected bones for local contact corrections while keeping already-grounded parts fixed.
- Include that armature in the enabled export collections; a skinned mesh that references bones absent from the exported armature fails export.
- EDM exports bone transforms and skin weights; skinned motion does not require a mesh copy for every frame. If a posed source becomes the export neutral pose, rebase the export rig's bone rest transforms and the skinned mesh's bind-space geometry together. Keep any authoring rig and meshes outside the enabled export collection.
- Keep each separately skinned mesh in the armature's bind space with identity object transforms, including location `(0, 0, 0)`. A translated skinned child can look correct in Blender but export detached because the exporter writes mesh-local vertices against armature-space bone matrices. Apply the mesh location to its data, then verify evaluated world vertices remain unchanged before export.
- The exporter discards skin weights below `0.001`, rejects more than four retained bone influences per vertex, and normalizes retained weights.
- Give every skinned vertex at least one retained armature-bone influence; unweighted vertices are not rejected and export with zero weights.
- Do not combine skinning with object transform animation or `NUMBER_TYPE` on the same render node; separate those responsibilities.
- Define a `BOUNDING_BOX` that encloses all animation states, not only the neutral frame.
- Do not rotate an animated armature object as a late export correction. Normalize/rebuild the rig and rebake, or convert suitable rigid bone motion to control empties.
