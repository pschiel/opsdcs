# Imported models and transform repair

## Prepare an imported model

- Import OBJ/FBX/glTF or marketplace assets into a fresh scene. Audit dimensions, hierarchy, importer-created roots/helpers, object types, modifiers, material slots, UV maps, normals, and existing Actions before restructuring anything.
- For a Blender source flagged `tobsen` or `mixed` by `audit_source_format()`, follow `tobsen-legacy-to-official-edm.md` before adapting its materials, hierarchy, or Actions. In these snippets, `legacy` means the discontinued Tobsen Blender exporter (`github.com/tobi-be/BlenderEdmExporter`), not other older formats.
- Place the model against an intentional world origin/reference. Object origins define local pivots; they do not replace the world/export reference.
- Inspect duplicate/loose geometry, degenerate or non-manifold faces, unintended internal surfaces, negative scale, and face orientation. Convert visible curves/text or other unsupported render types to meshes.
- For unexpected EDM shading or apparent texture/light-map artifacts, inspect active Base Color, LightMap, and Emissive inputs and check `mesh.has_custom_normals` before changing textures. `audit_custom_normals(objects=...)` flags a negative `mesh.corner_normals[loop].vector.dot(face.normal)` (opposing corner and face directions); inspect face orientation to decide which direction to correct. After confirming outward-facing polygons and normalized transforms, remove a faulty Blender 4.5 custom-normal layer with `mesh.attributes.remove(mesh.attributes["custom_normal"])` and `mesh.update()`. Preserve intended sharp edges and validate moving parts in ModelViewer.
- Keep quads editable. The official exporter evaluates enabled modifiers and triangulates the evaluated mesh; apply or add triangulation only when deterministic diagonals are needed for shading or deformation.
- For the first export, reduce the asset to a known static render mesh with `unknown_type`, valid UVs, normalized transforms, corrected normals, and a current EDM material in every used slot. Add animation and special helpers only after this baseline works.
- Export from Object Mode. Edit Mode export is rejected.

## FBX from 3ds Max

- **Parts below a 3ds Max dummy can be in the wrong place, without a warning.** If an FBX `Null` node has a `GeometricTranslation`, Blender's importer adds it to the Empty, so all children move too. Set the Empty to the node's `Lcl Translation` (`fbx_pivots()` in `build_kitt.py`). This restores the pivot of the source file, which can still be wrong: compare it with the hinge geometry while the part is open. Check every hinge separately, and look from inside and outside. Overlap tests alone do not show a gap or a door that is too far out. To check the positions, compare the bounds of each part with the OBJ of the same model: its vertices have their final position.
- The importer can set Metallic to 1 on every material, and its roughness comes from the old `Shininess` value. Neither is usable.
- Imported images are called `Diffuse`, `Diffuse.001` and so on. All of them would export as `Diffuse`. Load the images from their files. `plan_edm_material_conversion()` and `plan_edm_texture_assignments()` do this.
- An FBX can use other materials than the store pictures: several V-Ray materials combined in one, a bump map as a color, or an unused variant. Compare it with the other formats of the download.
- If the `.blend` and the textures are on different drives, save with `bpy.ops.wm.save_as_mainfile(filepath=..., relative_remap=False)`. Otherwise Blender warns about every image.

## Materials from a V-Ray scene

A `.max` file can be read without 3ds Max. `read_vray_materials.py` in `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/` writes the `VRayMtl` settings and images of each part to a JSON file (the file layout is in its docstring). `build_kitt_textures.py` converts them:

| V-Ray | DCS |
| --- | --- |
| Glossiness | roughness = 1 - glossiness. **If the material's "use roughness" switch is on, the value is already the roughness** |
| Metalness 1 | metallic 1; base color = diffuse color |
| Reflection color, IOR | `F = reflection * ((ior - 1) / (ior + 1))^2`, without Fresnel `F = reflection`. Cavity (RoughMet alpha) = `F / 0.04`, at most 1. For a much stronger reflection, use a metal |
| Coat | DCS has one reflection layer. If the coat reflects more than the base (car paint), use the coat's roughness and strength, and add the base reflection to the base color |
| Refraction color | glass color filter, multiplied once for each surface the light passes. A closed pane has two, but DCS draws only the one that faces the camera |
| Bump map (not a normal map) | convert the heights to a DirectX normal map. Its strength has no direct equivalent: check it in ModelViewer |
| Diffuse roughness (texture slot 113, often called `*_Roughness`) | none: it is not the roughness of reflections |

**Direction of a normal map:** load it with the first row at the bottom, scale the values to -1..1, and calculate `p = -red / blue` and `q = -green / blue`. Then compare `dp/dv` with `dq/du` in all pixels: a positive correlation means OpenGL, a negative one DirectX. Below about 0.4, or on almost flat maps, the result is not reliable.

## Transforms and orientation

- Apply Object Mode `Rotation` and `Scale` (`Ctrl+A -> Rotation & Scale`; there is no separate EDM operation) before parenting and animation authoring. Ordinary render meshes and armatures should normally read rotation `(0, 0, 0)` and scale `(1, 1, 1)`.
- A heading error that ModelViewer also shows is in the exported scene/hierarchy; fix it in Blender, not in aircraft Lua.
- A model can look correct in Blender while an armature, parent inverse, or animation retains an old basis. Inspect every exported parent chain and the armature modifier target.
- After changing armature rest-bone data, update the armature and re-evaluate the current frame before inspecting the pose or exporting.
- After applying transforms, enable face-orientation display. Applying negative scale can flip normals; normalize scale before recalculating normals.

To repair an existing hierarchy or a Blender-versus-ModelViewer axis mismatch:

1. Save a backup.
2. For ordinary meshes and controls: unparent with `Keep Transform`, apply rotation and scale, then rebuild parenting (`Bone Relative` for objects parented to bones).
3. For an animated armature, especially under a rotated/scaled parent: do not apply this recipe blindly. Inspect its parent, `matrix_local`, rest bones, and constrained pose; normalize it only with a plan to rebase its rest pose and rebake affected keys.
4. Correct axes before animating. Applying armature orientation after animation authoring can break deformation or leave animation on the old axes; rebake existing animation against the corrected hierarchy.
5. Check normals, export, and validate in ModelViewer before changing Lua.
