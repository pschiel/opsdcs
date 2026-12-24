# Cockpit lighting and mirrors

Use for the light, reflections and mirrors of a cockpit EDM. Part of `dcs-edm`; parts, argument 114 and position: "Cockpit model" in `../SKILL.md`.

## Lighting file (sidecar)

- The optional Lua file is beside the cockpit EDM and has its exact name plus `.lua`: `foo.edm` and `foo.edm.lua`. Fields and defaults: `stubs/cockpit-edm-sidecar.lua`. Starter: `../examples/cockpit-edm-sidecar.lua.example`; copy and rename it.
- Restart DCS after adding the file. A file that exists when DCS starts is read at every mission start, so a mission restart applies changes; how to judge the light and reflections: [below](#light-and-reflections). `dcs.log` then has `get cockpit shading params from /models/<shape>.edm.lua`. Changes to the EDM need a DCS restart.

## Light and reflections

The reflections in a cockpit come from a picture of the cockpit itself, its cube map (`SampleCockpitCubeMapMip()` in `$DCS_GAME_ROOT/Bazar/shaders/deferred/environmentCube.hlsl`). It is projected onto an ellipsoid that stands for the walls of the cabin, so reflections can have the wrong shape. **Every reflecting surface of the cockpit EDM uses it, also on the outside of the model: walls do not block it.**

The indirect light of solid surfaces depends on the shader (`shadingCockpit.hlsl`, same folder). Cockpit global illumination is a DCS graphics option. The ILV is the baked Indirect Light Volume `<shape_name>.edm.ilv`:

| Shader | Diffuse indirect light of solid surfaces |
| --- | --- |
| With cockpit global illumination (`ShadeSolidCockpitGI`) | bounced sunlight from the ILV, and light from the environment map that the ILV darkens, multiplied by the third `CockpitIBL` value. The ILV also darkens the cube map reflections on solid surfaces |
| Without it (`ShadeSolidCockpit`) | the cockpit cube map, multiplied by the first `CockpitIBL` value |

With the option on and an ILV, DCS uses the first shader. Without an ILV, the cabin behaves like the second one, also with the option on. DCS with an ILV and the option off is untested. Glass does not use the ILV.

DCS can light each new cube map with the previous one (`recursiveIBL` in `$DCS_GAME_ROOT/Bazar/shaders/enlight/cockpitCube.fx`). This can increase a tint of the cabin. **With global illumination and an ILV, the diffuse light of solid surfaces no longer comes from the cube map.** The cube map itself can still be lit by the previous one, and reflections still show it: `CockpitBanRecursiveIBL` can remove this tint.

**Reflection point:** the cube map is taken at P + `CockpitElipsoidOffsetPos`. This point is also the middle of `CockpitElipsoid` and `CockpitElipsoidGlassReflection`. P is seat 1's `CockpitLocalPoint`. With `CockpitAnchorPoint`, a `cockpit_local_point` (`mainpanel_init.lua`) replaces it; without an anchor, its effect on P is untested. Measure P and the reflection point from the origin of the exterior EDM, in DCS axes (forward, up, right). Offset = reflection point - P. If P changes, subtract the same change from the offset and check the light again. The sign of the sideways value in the offset is untested.

Set this up for every new cockpit, before you tune materials or lamps:

1. Measure the cabin between its walls, windows, floor and roof.
2. `CockpitElipsoid` = half of its length, height and width. `CockpitElipsoidOffsetPos`: start with the middle of the cabin as the reflection point.
3. Bake the ILV (`ImGui toolbox -> ILVBuilder` in ModelViewer2) and put the `<model>.edm.ilv` beside the cockpit EDM. Restart DCS. `dcs.log` then has `ILV loaded  for /models/<shape_name>.edm.ilv`; without the file, it has `ILV for cockpit '<shape_name>' not found`. The cockpit also loads without an ILV, but its indirect light can be wrong. Bake again after larger changes to the shape, materials or origin of the cockpit.
4. Start a day mission with cockpit global illumination on. Look at large colored surfaces and their shaded parts, dark trim, smooth metal and the instruments in F1, also after a minute: the tint can increase slowly.
5. Look through all windows from the normal eye position, with the aircraft in different directions. A faint reflection of the cabin or a glare from the sun is fine. For a cut-off seat or another distracting shape, use the table below, also if it changes with the sun and the viewing angle.
6. If necessary, set the brightness with `CockpitIBL`.
7. Check evening and night, and cockpit global illumination off. These cases are untested with an ILV.

**Check after a new start of DCS and after a start from the Mission Editor. A mission restart alone is not enough:** it can hide reflections of the cabin in the windows. Without an ILV, it can also change an orange cabin to a darker gray-green.

| In F1 | Fix |
| --- | --- |
| The cabin has a strong tint of its own color, such as orange with beige walls, mostly in the shade | Bake an ILV (step 3) and turn on cockpit global illumination. Without an ILV, a reflection point outside the cabin can avoid the tint, for example 0.5 m above the roof; this is untested with the option off. `CockpitBanRecursiveIBL` alone, lower `CockpitIBL` values or only another model origin do not remove it |
| Dark trim and window frames have a tint from the cabin, also with an ILV | With the origin of the cockpit EDM at P and the offset `{0, 0, 0}`: `CockpitBanRecursiveIBL = {{ 0, 0, 0 }}`. With an ILV and another offset, the ban is untested. If you change the offset to 0 for the ban, check the windows again: a seat near P can be visible in them. In this case, choose between the ban and another reflection point |
| A window shows a cut-off seat or another shape that cannot be recognized | The reflection point is close to this part. Move it away, for example 0.5 m above the roof. The ellipsoid then no longer fits the cabin, and the glass range moves too: check the reflections again. Or reduce `CockpitElipsoidGlassReflection`: outside this range, the glass gradually changes to a reflection of the surroundings, and at twice its size, the cabin is almost gone. Normal reflections of the cabin fade too. The ban and the ILV do not change the shape |
| Smooth metal outside the cabin, such as a side mirror without a mirror image, shows the cabin | `CockpitElipsoid`, after the offset. It is a reflection of the cube map, not a mirror image: for that, use [mirrors](#mirrors) |
| The same lighting difference in ModelViewer alone | The cause is in the model, not in the cockpit scripts: compare the EDM files, their ILV and lighting files (exact name), model origin and bounds, RoughMet channels, normals, and `Shadow Caster` |

In ModelViewer, the outside of a cockpit EDM can also show the cabin, such as seats on the roof. This alone does not mean that the roof has wrong faces or is transparent.

Example, with the reflection point above the roof: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Cockpit_KITT.edm.lua`.

## Mirrors

DCS draws a separate image for each mirror view and puts it on the mirror surface. **A mirror shows only the exterior EDM, with argument 114 = 0.5** ("Cockpit model" in `../SKILL.md`). **The connector is the mirror, not a camera:** DCS reflects the line from the eyes to the connector on it, so the image changes with the head position. The shape of the surface has no influence: a faceted or curved surface only shows the same image on its UVs.

Examples:

- Two side mirrors, calculated for the driver's eyes, each with two axes: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_mirrors.py`, `Shapes/Cockpit_KITT.edm.lua`, `Cockpit/Scripts/mainpanel_init.lua`, `Cockpit/Scripts/Systems/Mirrors.lua` and `Liveries/Cockpit_KITT/default/description.lua` in the same mod.
- Three views: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit.py`, with `cockpit_debug-mod.edm.lua` in `Cockpit/Shape/`. The surface, housing and connector of its center mirror move together on argument 340. It has an anchor, but does not set `cockpit_local_point`: see step 4.

Lua fields: `mirrors_data` in `../../dcs-cockpit/references/stubs/mainpanel-init.lua`.

1. **Surface:** give each view its own EDM Mirror material. It needs no image: the exporter writes the placeholder `mirror_texture`, which the livery replaces. Set the UVs to 0..1 over the surface, **flipped left to right**: as the pilot sees it, U is 1 at the left edge and 0 at the right edge, and V is 0 at the bottom. Without the flip, left and right are swapped. DCS does not use the name of the surface object.
2. **Connector:** put a `CONNECTOR` Empty at each mirror. **Its -X axis is the direction that the mirror faces, and +Z is up.** Start with the direction of the surface. If the mirror then shows the wrong area from the normal eye position, turn the connector: its -X axis must be halfway between the direction to the eyes and the direction of the wanted view. Calculation: `adjusted()` in `build_kitt_mirrors.py`.
3. **`mainpanel_init.lua`:** set `mirrors_present = true` and add one `flaps_data` record per view, with the connector as `elem_name` and `connector`, and `target` numbers 0 to 2. A record with target 3 or higher overwrites other mirror settings: tilted views and a crash at mission start. **Set `use_z_correction = false` in `mirrors_data`,** and `connector_flip = false` in each record. Start with `aspect` = width / height of the surface and `width = 1.5`, then adjust the view.
4. **Position:** if the origin of the cockpit EDM is at seat 1's `CockpitLocalPoint` and there is no anchor, as in KITT, the mirrors need no other position setting. With `CockpitAnchorPoint`, set `cockpit_local_point` to the same point. Otherwise, the mirror views can be shifted, for example up by the height of the eyes. The model and the eyes stay where they are, but the light changes: adjust the offset ([Light and reflections](#light-and-reflections)).
5. **Lighting file:** set `MirrorsRenderScheme` to the number of views, at most 3 (targets 0 to 2, step 3). Moving mirrors need records with the targets 0 and 1. For a single moving mirror, set it to 2 and add a dummy record with target 1 (`dcs-cockpit`).
6. **Livery:** put `mirrors0`, `mirrors1`, ... on the exact material names (`dcs-livery`).
7. **Adjustable mirrors:** move the surface and its connector together, with the same cockpit arguments. Include the housing if it moves too. For two axes, put two Empties at the pivot of the mirror, one inside the other, each with its own argument. The surface and the connector are in the inner one. Write the arguments from a device, as in KITT's `Mirrors.lua`: a parameter gauge can go past the value (`dcs-cockpit`). The view turns up to twice as far as the mirror, depending on the axis.
8. **Check in F1,** after a DCS restart: the aircraft is visible, the horizon is level, left and right are correct, and the image changes when the head moves. Then check the light again.

| In the mirror | Cause |
| --- | --- |
| Parts of the aircraft are missing | They are only in the cockpit EDM, or their 114 switch is not above 0.5 |
| The mirror is black or has no image | In Lua: `mirrors_present`, `elem_name` (must exist in the EDM), `availability_arg` with its range, `target`. `MirrorsRenderScheme`. Livery: folder, mount and exact material name (`dcs-livery`) |
| The view is too high or shifted | `cockpit_local_point` (step 4) |
| The horizon is tilted | `use_z_correction` (step 3) |
| The view points in the wrong direction from the normal seat | Angle of the connector (step 2) |
| Left and right are swapped | U is not flipped (step 1) |
| Views are tilted, or DCS crashes in `CockpitBase.dll` (`get_mirrors_camera`) at mission start | A `flaps_data` record with `target` 3 or higher (step 3) |

- Without an `.edm.ilv` file, `dcs.log` has one `texture 'mirrorsN' not found` ERROR_ONCE for each view after the ILV message. The mirrors still work.
- When a mirror is off, a Default material with a metal texture, painted highlights and a weak glow still looks like a mirror, also where the cube map has nothing useful to reflect. Example: `silver_mirror_material()` in `build_debug_cockpit.py`.
