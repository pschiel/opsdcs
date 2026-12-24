# EDM damage textures

- EDM damage materials and render-region assignments display an argument supplied by the unit; they do not define hit regions or area life. Each hit region is a `COLLISION_SHELL` named exactly like its ship `GT.DM` `area_name` (see `dcs-surface-unit`) or aircraft damage cell, e.g. `WING_R_OUT` (see `dcs-aircraft`). Get aircraft cell arguments from `dcs-aircraft` and ship area arguments from `dcs-surface-unit` before assigning render geometry. Detached-part geometry is a separate system.
- Progressive texture damage appears on aircraft and ship models; no other installed ground-unit type uses it.

### Shader model

Shader source: `$DCS_GAME_ROOT/Bazar/shaders/model/functions/damage.hlsl` (stage selection), `damage_rgba_mask.hlsl`, `damage_volume_mask.hlsl`, and `damage_constants.hlsl` (`HOLE_LOW_THRESHOLD = 0.85`, `LOD_DIST_INV = 1/2000`). The damage argument is clamped to `0..1`, so negative values show no texture damage.

Two damage mask formats exist, and they are not interchangeable: a 2D RGBA mask and a four-slice volume mask. Nearly all damage maps in installed modules are volume masks.

The RGBA mask is one BC3 DDS with four greyscale stages. Selection is discrete:

| Damage argument | Mask channel shown |
| --- | --- |
| `< 0.1` | none (no damage) |
| `[0.1, 0.4)` | R |
| `[0.4, 0.7)` | G |
| `[0.7, 1.0)` | B |
| `1.0` | A |

Within the selected channel:

| Mask value | Result |
| --- | --- |
| `0` (black) | Clean material |
| `> 0` up to `0.85` | Linear blend weight toward `Damage Base`: color `lerp(clean, damage, m)`; at most 85 % damage color before a hole |
| `> 0.85` | Surface pixel discarded (hole); in 8-bit values `>= 217` cut, `<= 216` render |

- The same mask value `m` also blends the normal toward `Damage Normal`, moves roughness toward `m`, and moves metallic toward `1` by `m` × the brightness of the damage color; damage colors darker than 50 % brightness add no metallic. Soot stays dielectric; bright damage color reads as bare metal.
- The mask is sampled bilinearly with an explicit mip level of camera distance / 2000 m (mip 1 at 2 km, mip 2 at 4 km). Every mip must keep non-hole areas `<= 216`; mip averaging shrinks small holes and blurs hole edges at distance. For soot-only masks keep values `<= 200` so encoding error cannot cross the threshold.
- The volume mask is a 3D DDS with four slices, each a full RGBA image: slice `floor(arg × 3)` for `arg >= 0.1` (transitions at `0.1`, `1/3`, `2/3`, `1.0`). R is the blend weight and hole mask, G the roughness target, B the metallic target. A is unused: the shader's progressive-reveal check is disabled.
- A cut-out does not create interior walls or torn-edge geometry.
- Bilinear filtering blends mask values across a hole's edge, so every hole gets a thin rim rendered at up to 85 % `Damage Base` colour. Paint a char or burnt-edge colour in `Damage Base` around intended holes; the rim width varies with texture resolution and mip level.
- Breakoff on the main model combines visibility and the mask on the cell's damage argument: negative values hide the part; just below `1.0` visibility hides the outer part and shows a stump mesh with straight cut edges; at `1.0` the final mask stage cuts a ragged edge into the stump. A destroyed cell's argument is exactly `1.0`, so switch the visibility at about `0.99` (frame 199), never on the last frame: a switch at `1.0` (frame 200) leaves the part visible beside its falling debris. Falling debris is a separate EDM (aircraft `DamageParts` slot or cell `droppable_shape`, see `dcs-aircraft`) with its own damage materials; the F-5E debris hides itself at `>= 0.99`. Example: F-5E `lod_00.edm` argument `240` (`STABILIZER_L_IN`), debris `f-5e_oblomok_wing_r`/`_l`. Box-geometry fixture with stump, outer part, hide key, diagnostic mask, and both debris styles: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py`.
- Reference fixture: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_wing_damage_textures.py` (block-aligned RGBA stage counter and hole squares, packed with `scripts/pack_damage_mask.py`) wired by `build_debug_mod.py` (`wing_damage_material()`, object `Damage arg` per wing piece, `audit_damage_setup()` before export).

### Art (`Damage Base`)

- Start from the clean albedo the material already uses. For a model with a mounted texture `.zip`, extract that albedo (and its normal/RoughMet only when damage art must match them) into an unmounted work folder; leave the clean entry in the zip unchanged. Retain editable source art separately from the exported DDS.
- `Damage Base` is the complete damaged surface colour, not an overlay or transparent layer: typically the clean albedo darkened by soot and burns, opaque. Soot must be clearly darker than the clean albedo to read as damage after the blend.
- A hole is a mask value above `0.85`, not dark paint in `Damage Base`. Near-black disks painted into the art render as dark blobs where the mask stays at or below `0.85` and as cut-outs where it exceeds it. For soot-only damage, return hole interiors and their char halo to the clean albedo and set their mask to `0`.
- Keep insignia and undamaged texels at the clean colour with mask `0`.

### Mask (`Damage Map`)

- BC3 encodes alpha separately, but R, G, and B share two colour endpoints and one interpolation index per 4×4 block. Strongly different R/G/B stage masks therefore bleed into each other after compression; check decoded values per channel. The bleed grows in small mips, where one 4×4 block covers a large area: holes in B can appear as holes in R and G only at distance. Writing the same greyscale into all four channels gives every stage the same pattern and avoids this.
- An alpha channel left at `255`, which is what an image without alpha receives when encoded to BC3, makes the whole surface a hole at argument `1.0`. Set alpha explicitly.
- Author darkening and cut-outs separately, and inspect decoded DDS values after compression.
- Pack caller-authored greyscale stages with `python "scripts/pack_damage_mask.py" R.png G.png B.png A.png OUTPUT.dds` (BC3; source PNGs unchanged; rejects colour images, mismatched dimensions, and existing output unless `--overwrite`). Inspect a finished RGBA BC3 mask with `python "scripts/audit_damage_mask.py" MASK.dds`; it lists decoded stage ranges and pixels above the hole threshold for mip 0 and, under `mips`, the per-channel maximum and hole pixels of every mip level with its approximate viewing distance; GPU filtering can differ. Both scripts require Pillow; packing also requires DirectXTex `texconv`. Neither interprets volume DDS masks or decides where damage should be painted.

### Material and regions

- On EDM Default, connect `Damage Base` (sRGB) and `Damage Map (Non-Color)`; `Damage Normal (Non-Color)` is optional. `Damage Visibility` and `Damage Map Alpha` affect Blender preview only: the exporter never reads `Damage Visibility` and reads but never writes `Damage Map Alpha`. Leave `Damage Map Alpha` unconnected.
- Name damage textures after the clean albedo, conventionally `<albedo>_damage_base` and `<albedo>_damage_map`, and put them as DDS in the same texture zip or mounted folder as that albedo. Reference them in Blender from the blend's existing texture folder with the same relative-path style as the clean albedo. Review socket/file changes with `plan_edm_texture_assignments()`.
- Assign the object `Damage arg` when its whole render mesh shares one argument. For multiple regions on one mesh, assign `DMG_<arg>` vertex groups and leave the object argument at `-1`. Match render regions to the unit's damage-area arguments explicitly and check coverage with `audit_damage_setup()`.
- `DMG_` assignment uses group membership only; vertex weight is ignored, so a member vertex at any weight, including `0`, counts (`io_scene_edm/mesh_storage.py`).
- A triangle takes the first `DMG_` argument shared by all three vertices, in the group order of its first vertex (normally the group created and filled first). A triangle without a shared group gets no damage argument and stays clean. Avoid overlapping groups instead of relying on that order.
- Vertices are split per argument, so a region border is a hard cut along triangle edges and damage art crossing it is cut in two. Place borders along mesh edges where no damage motif crosses, and paint each region's damage inside it.

### Export and check

- Re-export the EDM after changing damage material inputs or `DMG_` vertex groups. Replacing DDS bytes under an unchanged resource name does not require a new export.
- ModelViewer indexes texture zip contents at startup: reloading the EDM picks up neither new nor replaced zip entries. Restart ModelViewer, check `model_viewer2.log` for missing texture resource names, and check each stage with the damage arguments raised toward `1.0`.
