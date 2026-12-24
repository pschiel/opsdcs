---
name: dcs-edm
description: |
  Load to build, export, fix or inspect DCS models (.edm) with Blender and the official ED exporter: export collections, EDM materials and textures, argument animations, armatures, connectors, collision shells and lines, LODs, lights, damage, glass, cockpit models with their lighting and mirrors, bort numbers, imported or old Tobsen sources, ModelViewer, and which DCS system moves an argument. Has tested Blender Python helpers (audits, conversions, scaffolds, export checks), build scripts as examples, and a ModelViewer autoexec.
---

# Skill: dcs-edm

## Model

An EDM is the 3D model that DCS draws. You build it in Blender, export it with the official Eagle Dynamics exporter, check it in ModelViewer, and mount it in a mod. It contains:

| In the EDM | In Blender | Used by |
| --- | --- | --- |
| Visible geometry | meshes with EDM materials | DCS draws it |
| Animations | Actions | **arguments**: numbered values, usually -1 to 1. Each argument moves, hides or changes the parts that are animated on it. DCS, the FM or a mod's Lua sets its value |
| Connectors | Empties | named points: muzzles, clickables, displays, exhausts |
| Collision shells and lines | meshes without a render material; lines also as curves | hits, damage, ground contact, suspension |
| Boxes | Empties | size of the model, for example for drawing |
| Lights | Point and Spot lights, fake-light meshes | night lighting |

- Textures are not in the EDM. It stores only their names ([texture names](#materials-and-textures)). DCS and ModelViewer look for them in mounted texture folders or zips.
- Lua finds the parts by name or number: `GT.visual.shape` or `Shape` names the EDM, other fields name connectors, collision shells and argument numbers. The names and numbers must match exactly.
- An argument moves in DCS only if something writes its value ([Who writes an argument](#who-writes-an-argument-in-dcs)). In ModelViewer, you set it by hand.
- Axes: Blender `+X` is forward, `+Y` left and `+Z` up. In DCS, `x` is forward, `y` up and `z` right. One Blender unit is normally one metre.

## Build order

1. [Set up](#setup) Blender and the exporter. Keep the source `.blend`.
2. Set the scale, the origin and the axes, then apply rotation and scale. For an imported model, first read `references/imported-models.md`.
3. Put everything to export into [collections](#what-is-exported), and set the [object type](#object-types) of helpers.
4. Assign EDM [materials and textures](#materials-and-textures). First export a simple static mesh: add animations and helpers after that works.
5. For a cockpit, first build a simple version of [both models, with their position, lighting file and ILV](#cockpit-model). Add the keys on 114 and the bounds, do steps 7 and 8, and check F1 and F2 in DCS, and the mirrors if it has them. Add details after that, and bake the ILV again at the end.
6. Add [animations](#animations), connectors, [collision](#collision), bounds, lights and [LODs](#lods).
7. Run the [checks](#blender-helpers-edm_snippets), [export](#export) and look at the model in [ModelViewer](#modelviewer).
8. Mount the model and textures (`dcs-plugin`) and name them in the descriptor. Test in DCS when the model is right in ModelViewer. Restart DCS after changing an EDM or textures.

## Start from

| Model | Example |
| --- | --- |
| **First model:** meshes, materials, two animated arguments, connectors, collision, bounds, export in about 130 lines | `$OPSDCS_ROOT/Mods/tech/gunnery-stand/Shapes/Sources/build_gunnery_stand.py` |
| Aircraft exterior: argument Actions, collision shells and lines, connectors, over-wing vapor `.owv`, fake lights, chute, wing breakoff and debris; damage textures | `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_mod.py`, `build_debug_wing_damage_textures.py` |
| Aircraft X-ray model | `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Shapes/Sources/build_debug_xray.py` |
| Cockpit: glass, three mirror views, clickables, gauges, display connectors, audits and preflight | `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit.py` |
| Exterior and cockpit EDM from one source model: list of the cockpit parts, argument 114, two-sided walls, own origin of the cockpit, lighting file | `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt.py`, `build_kitt_split.py`, `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Cockpit_KITT.edm.lua` |
| Car side mirrors that the player can adjust: UVs, connectors turned for the driver's eyes, two arguments per mirror | `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_mirrors.py`, `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Cockpit/Scripts/mainpanel_init.lua`, `Systems/Mirrors.lua` in the same folder |
| Imported glTF model with textures | `$OPSDCS_ROOT/Mods/tech/kneeboard-overlay/Shapes/Sources/build_overlay_panel.py` |
| Statics, sling cargo | `$OPSDCS_ROOT/Mods/tech/statics-test/Shapes/Sources/`, `$OPSDCS_ROOT/Mods/tech/sling-cargo/Shapes/Sources/build_cargo_test.py` |
| Old Tobsen sources | `examples/build_vwv_*.py` |
| FBX from 3ds Max with V-Ray materials: pivot repair, scale, one material per part, RoughMet, glass and normal maps | `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt.py`, `build_kitt_textures.py`, `read_vray_materials.py` |
| Car-like exterior: doors, windows, wheels, steering and suspension travel, Spot lights, additive lamps with keyed brightness and color | `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_animations.py` |
| Image textures linked to an EDM material | `edm_material()` in `$OPSDCS_ROOT/Mods/tech/kneeboard-overlay/Shapes/Sources/build_overlay_panel.py` |
| Official demo scenes (damage, deck, emission, fake lights, glass, light maps, bones) | exporter folder, `Learning_Demo/`. Most have older materials and do not export: run `Update EDM materials` on a copy first |

A Blender Python script can be the only source of a model: start with `bpy.ops.wm.read_homefile(use_empty=True)`, build the model, then call `bpy.ops.edm.export(filepath=...)`. Run it with `blender -b --python <script>`. Without `VISIBLE` keys, repeated exports are byte-identical. With `VISIBLE` keys on many meshes, the order of the data can differ between exports of the same scene, also with the same file size: different bytes alone do not show a changed model. Create materials with `edm_snippets.create_material_node()` and set `EDMProps.SPECIAL_TYPE` for helpers.

## References

| File | Read it for |
| --- | --- |
| `references/imported-models.md` | imported assets, FBX from 3ds Max, V-Ray materials, wrong normals, transform and axis repair |
| `references/connectors.md` | connector names of aircraft, displays, clickables, cargo |
| `references/argument-writers.md` | which DCS system writes an argument |
| `references/aircraft-exterior-arguments.md` | common aircraft exterior arguments (0-336, A-4E, others) |
| `references/skinned-nla-animation.md` | skinned meshes, armature NLA, Action ownership; read it before any armature export |
| `references/constrained-strut-baking.md` | IK or Child Of struts that detach in ModelViewer |
| `references/collision-gear-cargo.md` | landing gear that swings outboard, sling cargo |
| `references/damage-textures.md` | damage shader, masks, art, `DMG_` regions, breakoff |
| `references/lights-emission.md` | lamps, fake lights, emissive parts, cockpit backlighting |
| `references/number-type-glass.md` | glass, bort numbers, rigid prop on a skinned surface |
| `references/cockpit-lighting-and-mirrors.md` | cockpit light and reflections, the lighting file `<model>.edm.lua`, the baked light `<model>.edm.ilv`, mirrors; read it before the first test of a cockpit in DCS |
| `references/modelviewer.md` | setup, reload rules, checks, menus |
| `references/tobsen-legacy-to-official-edm.md` | converting Tobsen-exporter sources |
| `scripts/blender/edm_snippets/README.md` | Blender helpers |
| `references/exporter-video-transcripts/` | English transcripts with timestamps of the four official exporter videos; part 4 covers lamps, fake lights and emission |
| `%AppData%/Blender Foundation/Blender/4.5/scripts/addons/io_scene_edm/manual/export-guide-for-blender-eng.pdf` | official exporter manual |

## Setup

- Exporter: `https://github.com/EagleDynamics/Blender-EDM-Exporter`; other official packages: `https://mods.eagle.ru/blender_plugin/files.html`. Install it with `Edit -> Preferences -> Add-ons -> Install from Disk` and enable it. Then `File -> Export -> Eagle Dynamics Model (.edm)` and the EDM tab in the sidebar (`N`) exist. Blender 4.5 folder: `%AppData%/Blender Foundation/Blender/4.5/scripts/addons/io_scene_edm`.
- The exporter changes often. The installed version decides: its Python code, manual, `CHANGELOG.md` and templates come before older guides. `inspect_exporter()` lists the installed operators, material types, inputs and object properties.
- Community guides, only as dated hints: `https://modding.caffeinesimulations.com/EDM-Export/Overview/` (local copy: `$USERPROFILE/Saved Games/DCS/Docs/dcs-opensource-modding-guide/docs/EDM-Export/`) and `https://modding.caffeinesimulations.com/UsefulBits/ModelViewer/`.
- Blender MCP lets you inspect, edit, export and view the open scene. Install or update it with `uvx mcp-for-blender install-addon`, then restart Blender or turn the add-on off and on. In the 3D View, press `N`, open `MCP for Blender`, and click `Connect to MCP server`. Keep Blender open. Without it, end the answer to a Blender task with: `Note: Blender MCP was not detected. Let me know if you want help setting it up.`
- Importing an EDM back into an editable source is limited: keep the `.blend` and the source textures.

## Blender helpers (`edm_snippets`)

Use the helpers in `scripts/blender/edm_snippets/` before writing your own Blender Python for the same job. Loading, all functions and tests: its `README.md`. Find one with `rg -n "^def (plan|apply|audit|scaffold)_" "scripts/blender/edm_snippets"`.

| Helpers | Use |
| --- | --- |
| `inspect_exporter` | the installed exporter's operators, materials, inputs and properties |
| `audit_*` | read-only checks: materials, textures, damage, collision, custom normals, animation, source format, rotation axes |
| `preflight_export`, `smoke_test_export` | check the scene and the output path, then export |
| `scaffold_*` | create argument controls, clickables, bounds over all animation states, collision boxes and lines |
| `plan_*` with `apply_*` | convert materials, assign or relink textures, remove unused nodes, convert bones to Empties, bake export copies, convert old sources |
| `plan_overwing_vapor`, `write_overwing_vapor`, `read_overwing_vapor` | over-wing vapor points (`.owv`) |

Changes to an existing scene:

1. Keep the loaded `.blend` before changing its hierarchy, armature, materials or many paths. Leave changes unsaved. Never save over the loaded `.blend` or another existing file unless the user explicitly asks for it.
2. First run `inspect_exporter()`, `audit_materials()` and `audit_textures()`; for damage work also `audit_damage_setup()`.
3. Every issue counts as a finding. Info findings about inactive nodes also count if the result should contain only EDM nodes: zero errors and warnings alone do not mean that the scene is clean.
4. Show the findings and the proposed fix, with the result of `plan_*`. Change the scene, also nodes by hand, only after the user explicitly agrees (for example `ok`).
5. Apply the plan with its `apply_*`. Then run the audits again: active EDM inputs, exact filenames on disk, intended relative paths, image color spaces, inactive nodes and the viewport.

## What is exported

The exporter reads every object in a visible collection. The name `EXPORT` has no special meaning for it: the helpers and the scripts in this repository use it as the collection to export.

| State | Exported |
| --- | --- |
| Collection: checkbox, eye or monitor icon off (also on a parent collection) | no |
| Collection: camera (render) icon off | yes |
| Single object hidden (`H`, eye, monitor or camera icon) | yes |
| Object outside `EXPORT`, in another visible collection or directly in the scene | yes |
| Visible object whose parent is in a hidden collection | the export fails |
| Sun or Area light in a visible collection | the export fails with a Python error |

- Turn off all other collections before you export, such as references and preview lights. `preflight_export()` reports objects outside `EXPORT`, hidden subcollections, hidden parents, and Sun and Area lights.
- Use Latin object and material names without spaces; underscores are safe.
- Separate render meshes, LODs, collision, connectors and other helpers clearly.
- **Names of collision objects lose a Blender suffix such as `.001`: several objects can have the same DCS name. Connectors keep it:** `POINT_GUN.001` is not `POINT_GUN`.
- The exporter uses the mesh after its enabled modifiers and splits it into triangles. Keep quads editable; triangulate yourself only if shading or deformation needs fixed diagonals. A mesh without modifiers is exported as it is, without shape keys. With an enabled modifier, the shape keys are included.
- Export from Object Mode: Edit Mode makes the export fail.

## Transforms

- Set origins and pivots before you animate. The pivots of connectors and rotating parts decide how they work in DCS.
- Apply rotation and scale (`Ctrl+A -> Rotation & Scale`; there is no separate EDM operation) before parenting and animating. Normal render meshes and armatures should have rotation `(0, 0, 0)` and scale `(1, 1, 1)`. Afterwards, check the face orientation: applying a negative scale can flip the normals.
- If the model also points the wrong way in ModelViewer, fix it in Blender, not in the aircraft Lua.
- Old bases in armatures, parent inverses or animations, and repairs: `references/imported-models.md`.

## Object types

`Obj.type` in the EDM tab (`EDMProps.SPECIAL_TYPE`) sets the role of an object. The name alone does nothing. The Blender object type must match: for example, a connector or bounding box made from a mesh is ignored without an error.

| Type | Blender object | Role |
| --- | --- | --- |
| `UNKNOWN_TYPE` (default) | mesh, armature, Empty | render mesh, armature, animation control |
| `BOUNDING_BOX` | Empty | axis-aligned bounds for camera culling. It must cover the geometry in all animation states. A malformed box can make ModelViewer reject the model |
| `USER_BOX` | Empty | tighter bounds of the geometry, for backlighting, if the model needs them |
| `LIGHT_BOX` | Empty | limits the area that a light affects |
| `SKIN_BOX` | box-shaped Empty with one child | bounds of the bones, passed down one path without branches to a skinned mesh; a branch is an export error |
| `CONNECTOR` | Empty | named point; its position and rotation matter. Names: `references/connectors.md`. The exporter runs the text in its `connector ext` field as Python and stores the number and text variables as properties: never paste untrusted text there |
| `COLLISION_SHELL` | mesh, surface | simple collision surface without an armature. Do not reuse a detailed render mesh. Use one material index for all faces: the exporter keeps only the last one |
| `COLLISION_LINE` | mesh, curve | every edge becomes a named line segment for collision and suspension |
| `FAKE_LIGHT` | mesh | light sprites with a fake-light material. Nearby geometry cuts them off: read `references/lights-emission.md` before you use them in recessed lamps |
| `NUMBER_TYPE` | mesh | digits from a texture atlas. Connect the atlas to `Decal Color`, not to Base Color: `references/number-type-glass.md` |
| `WATER_MASK` | mesh | covers the water inside boats; depends on the version, copy it only from a current working template |

- The bounds of a box come from the Empty's world position and scale: scale 1 is 1 m in each direction from its centre. The display size has no effect.
- Blender's `Show Bounds` (Sphere, Cone) is only a display, not collision.

Other object properties:

| Property | Use | Default |
| --- | --- | --- |
| `visibility` (`VISIBLE`) | Boolean to keyframe in the object's Action ([Animations](#animations)). It does not decide whether the object is exported | |
| `two sided object` | draws both sides of thin surfaces. **In ModelViewer, a one-sided face only casts a shadow when its visible side faces the sun;** with this property, it also does when it faces away. Leave it off for closed bodies: repair transforms and normals instead of hiding wrong faces | off |
| `Damage arg` | texture-damage argument for the whole object. Leave it at `-1` without damage textures, or with `DMG_<arg>` vertex groups: using both on one object is a fatal export error (`Damage block: Only one way to set argument is possible.`) | `-1` |
| `Base color arg`, `Emissive value arg`, `Emissive color arg`, `Opacity value arg` | argument of the keyed material value. `Base color arg` works only with a constant color, not with an image. On an additive material, it animates the color of the glow: `references/lights-emission.md` | `-1` |
| `LightMap arg` | argument of the light map; `-1`: no light map, or one that is always on | `-1` |

Leave the base color, emissive and opacity arguments at `-1` unless that material input is keyed. `LightMap arg` needs no keys. Light and number properties: `references/lights-emission.md`, `references/number-type-glass.md`.

## Materials and textures

- Every used material slot of a render mesh needs an EDM material. **With no material or a normal Blender material, that part of the mesh is missing in the EDM, but the export still reports success.** Only the system console shows the warning; `audit_materials()` and `preflight_export()` find it too. A `FAKE_LIGHT` without a material makes the export fail.
- Imported Principled materials are only a source: keep useful images and UVs, and rebuild every used slot with EDM nodes (`plan_edm_material_conversion()`).

| Material | Use |
| --- | --- |
| Default | normal solid surfaces |
| Glass | glass: `references/number-type-glass.md` |
| Mirror | only mirrors: `references/cockpit-lighting-and-mirrors.md` |
| Fake Omni, Fake Spot | `FAKE_LIGHT` meshes: `references/lights-emission.md` |
| Deck | see the official demo `Deck.blend` |

**Textures**

- **Link the Image Texture directly to the EDM input.** If another node is in between (Normal Map, Mix, Gamma, Reroute, ...), the texture is missing in the EDM without an error. Imported materials often have a Normal Map node: remove it. `audit_materials()` reports this (`INDIRECT_IMAGE_LINK`).
- **The texture name in the EDM comes from the image's name in Blender, not from its file.** The exporter removes the last two suffixes: `hull.png` and `hull.png.001` become `hull`, but `hull.v2.png` also becomes `hull`. Use no other dots, and give the image the name of the mounted file. Relinking changes only the path, not this name. `audit_textures()` compares both names (`RESOURCE_NAME_MISMATCH`).
- Albedo goes to Base Color. In Blender, set normal, RoughMet, masks and other packed images to Non-Color.
- RoughMet: red = ambient occlusion, green = roughness (DCS limits it to 0.02-0.99), blue = metallic, **alpha = cavity: the strength of reflections** (1 = normal, 0 = none). A file without alpha has 1. Non-metals reflect 4 % when seen straight on, multiplied by the cavity; metals reflect their base color. The exporter does not repack channels.
- Default reads roughness and metallic only from a RoughMet texture, not from fixed values in the source material. Bake fixed values into an image: a 4x4 PNG in one color is enough.
- Constant EDM colors are linear; base color images are sRGB. **A Default material without an image and with an exactly black Base Color makes the export fail** (`must have the following blocks BT_Base`): use for example 0.001. `audit_materials()` reports it (`BLACK_BASE_COLOR`).
- **DCS uses DirectX normal maps (green = down).** Invert the green channel of OpenGL maps in the image file. `Normal Encoding DirectX/OpenGL` changes only the Blender preview, not the export. One download can contain both kinds: `references/imported-models.md`.
- Put the files into a mounted texture path and give them unique names. Image data packed into the `.blend` is not exported.
- A connected UV Map node selects its UV layer, otherwise the first one is used. A UV name that does not exist is an export error. Baked light maps need their own UVs without overlaps. Keep intended overlaps for mirrored or tiled images, and use separate UVs for decals if needed.
- DDS: BC1 for opaque color, BC3 with alpha, BC5 for normal maps with two channels; BC7 has better color at twice the size of BC1. **Use the UNORM formats, also for color: DCS applies the gamma of color textures itself, and an `_SRGB` DDS comes out darker.** Check the project's channel packing before you convert. Windows: DirectXTex `texconv` (`-f BC1_UNORM`, `BC3_UNORM`, `BC5_UNORM`, `BC7_UNORM`; `-m` = number of mips). Linux: `nvcompress` (NVIDIA Texture Tools, `-bc1`/`-bc3`/`-bc5`/`-bc7`), AMD `compressonatorcli`, or `texconv` in Wine. ImageMagick cannot write BC7 and silently writes DXT1 or DXT5.
- Restart DCS after changing loose or zipped textures. ModelViewer: `references/modelviewer.md`.

**Settings**

- Set transparency, shadows and other options in the EDM material. Blender's viewport transparency, color space and preview settings do not define them. Check the direction of normal maps in ModelViewer.
- `Shadow Caster` (Default and Glass): `YES`, `NO`, `ONLY_SHADOW`. If one of two otherwise identical models is too dark, compare this setting. Use `ONLY_SHADOW` only for shadow geometry: it is invisible, and its faces follow the same rule for one-sided and two-sided objects.
- `DecalId` (`0..8`) sets the drawing order of decals and overlapping surfaces: higher is drawn later. Glass has none. **The exporter reads it only from an `Int` input, but gives new Default and Deck nodes a `Float` one: the EDM then has 0, without an error.** `create_material_node()` corrects this; `audit_materials()` reports it (`DECAL_ID_NOT_EXPORTED`). Fix: set the `socket_type` of `DecalId` in `node_tree.interface` to `NodeSocketInt`, then the value. Keep it at 0 on Additive Self Illumination: with a higher value, the glow has no bloom, the surface hides what is behind it even when off, and glass in front still darkens it.

**Errors**

| Problem | Fix |
| --- | --- |
| `OUTDATED_EDM_NODE` in `audit_materials()`, or a material or version error during export, for example after an exporter update | run the exporter's `Update EDM materials` on a copy, compare the node links with the installed templates, export again |
| duplicated node groups (fatal), for example after copying an object in Blender | `Update EDM materials` |
| `index out of range` after moving to another Blender version | save a backup, reset the active material index of the meshes, run `obj.data.validate_material_indices()`, export again |

## Cockpit model

The aircraft of the player has two models: the exterior EDM and the cockpit EDM (`shape_name` in `mainpanel_init.lua`, `dcs-cockpit`). DCS sets argument 114 of the exterior for each image:

| Image | Models | 114 |
| --- | --- | --- |
| pilot's cockpit view (F1) | both | 1 |
| mirrors in the cockpit | only the exterior | 0.5 |
| external view (F2) | only the exterior | 0 |
| camera picture in a render target (TV or FLIR sensor of the aircraft) | only the exterior | as in the current view: 1 in F1, so the parts that 114 hides are missing |

Other seats: `ExternalShapeUsed` in `../dcs-aircraft/references/stubs/aircraft-crew.lua`.

1. **Parts:** the cockpit EDM contains the interior and what surrounds the crew: walls, floor, roof, frames, doors or canopy, and windows. New displays, lamps and controls go only there. The exterior EDM stays a complete aircraft; its interior can be simpler.
2. **Argument 114:** in the exterior EDM, hide every part that the cockpit EDM replaces, but only in F1. Name the Action `114_<description>` and key `VISIBLE`: `True` at -1 and 0 (frames 0 and 100), `False` at 0.95 and 1 (frames 195 and 200). **The switch must be above 0.5: otherwise, the parts are also missing in the mirrors. Do not put it at 1 (frame 200): the part then stays visible at 1.** Parts that are only in the exterior EDM, such as the wings or the hood of a car, have no keys and stay visible in F1. Key a mesh without another Action directly. Put a mesh with another Action below an Empty that has the 114 Action; it hides everything below it ([Animations](#animations)). `LoGetAircraftDrawArgumentValue(114)` reads 0 in F1 and F2. To test 114, use a part that only 114 = 1 shows: it must appear in F1 and not in F2.
3. **Position:** choose an origin for the cockpit EDM that gives a useful view of the instruments: ModelViewer's cockpit view starts there. It does not have to be at the pilot's eyes. Seat 1's `CockpitLocalPoint` is the normal eye position of the pilot.
   - **Origin at seat 1's eyes:** set only `CockpitLocalPoint`.
   - **Origin elsewhere,** for example in the middle of the cockpit: set `ViewSettings.Cockpit.CockpitAnchorPoint` in `Views.lua`, outside the seat tables, to the position of this origin in the exterior EDM. `{0, 0, 0}` is the origin of the exterior EDM. With mirrors, also set `cockpit_local_point` to the same point ([mirror steps](references/cockpit-lighting-and-mirrors.md#mirrors)).

   If both EDMs come from one source model, either keep all coordinates and use the anchor `{0, 0, 0}`, or move the whole cockpit by minus its new origin before the export: `move_cockpit_origin()` in `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_split.py`. The Blender position `(x, y, z)` is `{x, z, -y}` in these Lua fields. Choose the origin before you bake the ILV. If it changes, update the position fields and the ILV grid, bake again, and check the light and the mirrors. If `CockpitLocalPoint` or `cockpit_local_point` changes too, also calculate the reflection offset again. Other positions: `dcs-cockpit`.
4. **Sunlight:** in ModelViewer, an inner wall whose visible side is only inside does not block the sun from outside. Make such walls [two-sided](#object-types). If the outer shell is also a cockpit part, hide its exterior copy with 114.
5. **Light:** add the lighting file `<shape_name>.edm.lua` with the size of the cabin and the offset before the first test in DCS, and bake the ILV `<shape_name>.edm.ilv`. **Without an ILV, a cabin with a strong color can get a strong tint.** Then check the cabin and the windows. Fields, steps and fixes: `references/cockpit-lighting-and-mirrors.md`.
6. **Windows:** give them their own Glass material with the type `Cockpit` and a normal map, which can be flat. Without the map, there are no visible raindrops: `references/number-type-glass.md`.
7. **Parts that move in both EDMs,** such as doors, need the animation in both. Exterior and cockpit arguments are separate: an `external_arg` gauge copies the exterior value while the cockpit view is active, so both have the same position after a view change (`dcs-cockpit`).

Mirrors, from the model to the test in DCS: `references/cockpit-lighting-and-mirrors.md`. Backlighting, `Emissive Mask` and `mfdN` images: `references/lights-emission.md`.

## Animations

**Frame = (argument + 1) x 100:** frame 0 is argument -1, frame 100 is 0 and frame 200 is 1. Later frames are also exported, for arguments above 1: frame 500 is 4.

Where the keys and the argument number go:

| Animation | Keys | Argument number |
| --- | --- | --- |
| Move, rotate, scale, `VISIBLE` | the object's active Action | start of the Action name: `<arg>_<description>` |
| Bones, one argument | the armature's active Action, without NLA tracks or with NLA off | start of the Action name |
| Bones, several arguments | NLA `CLIP` strips of the armature | start of the **strip** name |
| Fake-light brightness (`ANIMATED_BRIGHTNESS`) | the object's Action | start of the Action name |
| Point and Spot lights | Action of the light data | `LIGHT_*_ARG` of the object |
| Material values (base color, emissive, opacity) | Action of the material's node tree | the object's matching `... arg` property |
| Moving texture (UV) | Location of the Mapping node, in the node tree's Action | start of the Mapping node's **label**. Its rotation, scale and NLA are not exported |
| Texture damage | none | `Damage arg`, or `DMG_<arg>` vertex groups |
| Bort numbers | none | `NUMBER_UV_X_ARG`, `NUMBER_UV_Y_ARG` |

**One Action per object**

- An object exports only its active Action, so only one argument. NLA on anything but an armature is ignored. For two arguments, put an Empty for each one inside the other, and the mesh in the inner one.
- Give every part that moves by itself its own pivot and parent. Key only its movement relative to its parent: if the keys also contain the parent's movement, it is applied twice.
- Rigid parts can use Empties or armature bones. Empties are not required.
- Without a number at the start of its name, an Action that moves something makes the export fail. **An Action with only `VISIBLE` keys is silently left out.**
- Objects can share an Action. Give Actions that are not in use a Fake User so Blender keeps them. Check exported objects for old visibility keys or copied keys in the active Action and NLA. Unused Actions do not affect the export.

**Keys**

- Only the keys are exported, not Blender's curve between them. Use linear interpolation so that Blender shows the same movement, and add keys where a curve is needed.
- **The exporter drops a key that is too close to the straight line between its neighbours:** below 0.001 for emissive value, base color, opacity and light color, about 0.1 mm for location, 0.0001 for scale, and between 0.0002 and 0.0005 rad for rotation. Small values at the start of a brightness curve get lost this way: `references/lights-emission.md`.
- Set the rotation mode to Quaternion (WXYZ) before you add rotation keys. For 180 degrees or more, add a key about every 90 degrees.
- Wheels: two keys at 0 and 360 degrees can result in no rotation. For argument 0 to 1, use frames `100/125/150/175/200` = `0/90/180/270/360` degrees.
- A switch that faces forward and whose lever points along Blender `-X`: put the pivot at the panel and rotate around `Z` at arguments -1, 0 and 1. Rotated around the lever's own axis, it looks like a knob.
- `VISIBLE` also applies to all children.
- Constraints are not exported. Bake the movement into keys. IK or Child Of struts below animated gear: `references/constrained-strut-baking.md`.

**Below an armature**

- **An object parented directly to a bone loses its own movement and `VISIBLE` keys, without an error.** Put an Empty without an Action between the bone and the animated object. Visibility can also be keyed on the armature that the objects share (bone-parented ropes in `$OPSDCS_ROOT/Mods/tech/sling-cargo/Shapes/Sources/build_cargo_test.py`).
- A render mesh anywhere below an armature must not have its own movement: the exporter fails with a Python error. Animate an Empty and parent the mesh to it. `VISIBLE` on the mesh works, if its parent is not a bone.
- **With NLA on, any track on an armature, also an empty one, replaces the movement in its active Action** (`VISIBLE` keys still work). Remove the track, turn NLA off, or use strips.
- `audit_animation()` reports all three cases.
- Skinned meshes: name the modifier exactly `Armature`, keep the mesh transform at identity, and use at most four bones per vertex. Remove location keys from connected bones; use unconnected bones for movement. Everything else, including NLA: `references/skinned-nla-animation.md`.

### Who writes an argument in DCS

**Check this before you choose an exterior argument number.** DCS itself, the AI, the SFM and the FM write many fixed numbers, also if the aircraft does not have that part. Two writers on one number fight each other. For arguments that a device, the EFM or a gauge writes, the mod chooses the number.

- An aircraft has 1024 exterior arguments, 0-1023 (`size` in the EFM's `ed_fm_set_draw_args_v2`). A higher number reads 0. Writing one (`set_aircraft_draw_argument_value`, EFM) writes past the end of the list without an error: DCS crashes later, for example at the next mission restart. Example of a checked number layout above the stock writers (600-1023): `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_args.py`.
- All writers and their skills: `references/argument-writers.md`.
- Common aircraft numbers (gear, flaps, control surfaces, wheels, chutes, canopy, lights, bort numbers), how to move `arg_amortizer` and `arg_wheel_rotation` to other numbers, and how to read live values: `references/aircraft-exterior-arguments.md`. Infantry: `dcs-surface-unit`.
- Find the writer of a live argument: `../dcs-export/examples/draw-arg-diff.lua`.
- Exterior and cockpit arguments are separate.

## Collision

- Keep collision objects separate from render meshes, and apply rotation and scale before you note coordinates.
- For a drive-on ramp, extend its upward-facing `COLLISION_SHELL` below the terrain at the toe. At the crest, meet the cargo floor’s upward-facing shell at the same height, without a vertical collision face across the doorway. The ramp shell can follow its animated hinge while the floor shell stays fixed; the two surfaces do not need to be one mesh. For cargo-bay walls, face the inner shell into the bay. If exterior contact is wanted too, put a separate outward-facing shell at the outer skin. Example: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_semi_ramp.py`.
- Their names must match the descriptor exactly: aircraft damage cells (`dcs-aircraft`), ship `GT.DM` areas (`dcs-surface-unit`), and `collision_shell_name` in the FM suspension (`dcs-suspension`). Aircraft usually have one line per wheel: `WHEEL_F`, `WHEEL_L`, `WHEEL_R`.
- `scaffold_collision_box()` and `scaffold_collision_line()` create them from world coordinates. `audit_collision(expected_names=[...])` lists shells and lines with their bounds and endpoints, and compares the names. If a `.lods` file names a separate `collision_shell` EDM, the collision is in that model's source.
- A shell below the contact height of the wheel lines can cause a negative height above ground at spawn, sinking, bouncing or damage.
- This skill covers how to create, place and export the helpers. Which part of a line DCS uses, contacts, coordinates, strokes, tests in DCS and lines for retractable gear ("EDM contact helpers"): `dcs-suspension`. Gear that swings outboard, and the eight line names and the `AttachPoint` of sling cargo: `references/collision-gear-cargo.md`.
- X-ray model (`XRayShape`): a separate EDM with only `COLLISION_SHELL` objects. Each has the exact name of an `innards` id in the aircraft's `Damage` table and is at its aircraft coordinates inside its damage cell. Add a `BOUNDING_BOX` around the aircraft; without it, the ModelViewer camera starts inside the shells. Example: `build_debug_xray.py`.

## LODs

Either put all LODs into one EDM as collections, or export one EDM per LOD and list them in a `.lods` file.

**Collections:** use sibling collections named `LOD_<index>_<distance>`, such as `LOD_0_50`. A prefix is allowed: `Hull_LOD_0_50`. Other names, such as `LOD0_50`, are exported as normal collections without an error. The distance controls the switch; the index does not set the order.

- Every LOD is independent. Its top objects have no parent, and all its other objects are below them, in the same LOD. A parent in another LOD or outside the LODs, or an object in two LODs, makes the export fail. Copy meshes, control Empties and parents as needed. LODs can share an Action if the movement and the local axes are the same.
- An empty LOD collection is silently left out: check in ModelViewer that all LODs are there.
- Connectors and lamps belong in a visible LOD 0 collection. If one is missing, it is usually outside LOD 0 or does not have its EDM type.

**`.lods` file:** a farther LOD must not have more arguments than a closer one (`More distant lod must not have more arguments than closer!`). The highest visible argument number does not show the size of the argument table. An EDM that loads alone can still fail as a LOD: check `LOD distances info` for `FAILED_TO_LOAD`, and `$USERPROFILE/Saved Games/edModelViewerTrunk/Logs/model_viewer2.log`.

Farther LODs need fewer triangles, materials and hidden details. Check every switch and the last distance in ModelViewer.

## Lights

- Lamps are Point or Spot lights in LOD 0. Convert or remove Sun and Area lights: they make the export fail.
- An emissive mesh (a lit surface), a `FAKE_LIGHT` sprite (glare) and a Point or Spot lamp (light on nearby surfaces) are separate. One argument can control all three.
- Lamp properties, shadows, fake-light materials, `ShiftToCamera`, `Light_Dir*`, `ANIMATED_BRIGHTNESS`, night lamps of ground units and running lights: `references/lights-emission.md`.

## EDM damage textures

- Damage materials and their regions only show an argument that the unit sets. They do not define where a hit counts or how much life an area has. Every hit area is a `COLLISION_SHELL` with the exact name of its ship `GT.DM` `area_name` (`dcs-surface-unit`) or aircraft damage cell, such as `WING_R_OUT` (`dcs-aircraft`). Take the arguments from those skills before you assign render meshes. Parts that fall off are a separate system.
- Read `references/damage-textures.md` before you make damage. It covers the shader thresholds, RGBA and volume masks, `Damage Base` art, packing BC3 masks (`scripts/pack_damage_mask.py`, `scripts/audit_damage_mask.py`), `DMG_<arg>` regions, breakoff with the visibility switch at `0.99`, and checks in ModelViewer.

## Export

- Set an explicit path for the EDM. Without one, Fast Export writes beside the saved `.blend`.
- **Open the system console (`Window -> Toggle System Console`). The exporter writes its warnings only there, not into Blender's messages:** a success message can still mean a partial model. Run with `blender -b`, the script's output shows them.
- Then check that the date and size of the EDM have changed: **a failed export keeps the old file.** For an empty, tiny or unloadable EDM, read the errors and warnings (Object Mode, visible collections, EDM materials, LODs, UV names, bones per vertex). A size limit proves nothing.
- If the exporter logs an error and then stops with a Python error (for example, after a wrong LOD parent), the next export fails with the old error, also for a correct scene. Export once more.
- A warning about a missing `.edm.ilv` alone does not mean that the export failed: check the other errors and what ModelViewer shows. The exporter does not create the ILV: it is baked in ModelViewer ([Cockpit model](#cockpit-model), step 5). It is not the `.edm.lua` sidecar.
- Restart DCS after changing or adding an EDM. A mission restart reloads the cockpit Lua, but not reliably the models.
- FBX files that DCS loads (helicopter blades, hub LOD and bounds) need `UnitScaleFactor` 100 and object scale 1: in Blender's export, `apply_scale_options="FBX_SCALE_UNITS"`. The default `FBX_SCALE_NONE` writes object scale 100, and DCS draws the mesh 100 times too large.

## ModelViewer

`$DCS_GAME_ROOT/bin/ModelViewer2.exe`. Setup, mounts, reload rules, checks and all menus: `references/modelviewer.md`.

- Install `assets/modelviewer-autoexec.lua` as `$USERPROFILE/Saved Games/edModelViewerTrunk/autoexec.lua`. ModelViewer has its own mounts, separate from DCS plugins. The path of a texture folder must contain `texture`.
- A model outside the scanned mod folders gets its textures only from `<edm folder>/Textures`, which ModelViewer mounts when it loads the EDM.
- An overwritten EDM reloads by itself. `Tools -> Reload textures` reloads changed loose textures. New model files and changed zipped textures need a restart. Missing textures and LOD errors are in `edModelViewerTrunk/Logs/model_viewer2.log`.
- Move every argument from -1 to 1 in the `Args` panel. `Show -> Model shell` shows collision shells and lines. `View -> Draw mode` shows single material channels.
- `Generate/Save livery file` writes a `description.lua` with all material sections and texture channels. It is a template, not a finished livery (`dcs-livery`).
- `ImGui toolbox -> ILVBuilder` bakes an ILV (indirect light volume); in stock ModelViewer2 the bake crashes at `composing GBuffers for sun directions...`.

## Routing

- Mounts and registration: `dcs-plugin`. Aircraft descriptor, damage cells, effects: `dcs-aircraft`. Gear contacts and suspension: `dcs-suspension`. Ground units, ships, cargo: `dcs-surface-unit`. Weapons: `dcs-weapons`.
- Cockpit and clickables: `dcs-cockpit`. Displays: `dcs-indicator`. Liveries: `dcs-livery`. Native exporter or ModelViewer code: `dcs-cpp`.
