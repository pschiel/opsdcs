# Lights and emission

## Lights

- Real exported lamps are Point or Spot lights and belong in LOD0. Validate power, range, cone, specular, and animated argument fields in the installed exporter.
- To animate a lamp, key its light data (not the object), and set the argument on the object. The name of the light-data Action needs no argument number. Frames as in the skill's "Animations". A value is animated only with both:

| Keyed value (light data) | Object property (`EDMProps`) |
| --- | --- |
| `energy` | `LIGHT_POWER_ARG` (power) |
| `color` | `LIGHT_COLOR_ARG` (color) |
| `cutoff_distance` | `LIGHT_DISTANCE_ARG` (distance) |
| `specular_factor` | `LIGHT_SPECULAR_ARG` (specular) |
| `spot_size`, `spot_blend` | `LIGHT_SPOT_SHAPE_ARG` (one argument for both) |

- Turn on Custom Distance for every lamp: without it the range is 20 m, and the exporter logs a warning. Spot angles are limited to 170 degrees.
- A Spot lamp with a narrow cone (`spot_size` 16–20°) lights nothing in DCS, although it is exported and its argument is set; 40–45° lights the ground. Example: `LAMPS` in `$OPSDCS_ROOT/Mods/aircraft/skycrane/Shapes/Sources/build_s64.py`.
- Other lamp properties: `LIGHT_SOFTNESS` (0 or more) and, for volumetric light, `LIGHT_VOLUME_TYPE` (`LANDING`, `NAV`, `TAXI`, `BANO`, `NONE`), `LIGHT_VOLUME_RADIUS_FACTOR` (0..1, volume radius / light radius; 0 = not used), `LIGHT_VOLUME_DENSITY_FACTOR` (0..1) and `LIGHT_VOLUME_NEAR_DISTANCE`.
- The installed exporter reads Blender Point/Spot color, energy, specular, custom-distance range, and Spot size/blend, but does not read Blender `Light.use_shadow`. Material `Shadow Caster = YES` does not itself provide a local Spot shadow map; validate occlusion in ModelViewer and DCS.
- Convert or remove imported Sun and Area lights: in a visible collection, they make the export fail with a Python error. The exporter handles only Point and Spot lights.
- A `FAKE_LIGHT` vertex renders a camera-facing textured sprite, not illumination on surrounding geometry. Its Fake Omni/Spot material uses a mounted texture, `Luminance`, `MinSizePixels`, `MaxDistance`, and `ShiftToCamera`; fade halo RGB to black rather than relying only on texture alpha.
- A vertex-based fake Spot takes its viewing direction from a child Empty named `Light_Dir*` and its local `+X`; `Inner Angle` and `Outer Angle` limit off-axis glare. `FAKE_LIGHT` `SIZE` is the billboard half-extent along each view-plane axis.
- Keyframe a fake-light object's `EDMProps.ANIMATED_BRIGHTNESS` in an argument-prefixed Action; without delay vertex groups, the exporter multiplies its keys by the material `Luminance`. Negative `ShiftToCamera` moves the sprite toward the camera; the soft-depth shader can fade a sprite that intersects nearby geometry.
- Fake-light sprites are depth-tested per pixel: geometry near the vertex cuts a large sprite (a flat lens face cuts it diagonally; a hood or recess cuts it into wedges), and a negative `ShiftToCamera` big enough to avoid those cuts draws the whole sprite over nearby geometry, including through housings seen from above or behind. A fake Spot cannot hide it there: the exporter writes a fixed 5 % minimum outside `Outer Angle`, and `MinSizePixels` keeps that remnant visible. Place fake lights where the surrounding geometry is open; light recessed or hooded lamps with emissive geometry instead.
- `ShiftToCamera` moves the sprite along the view ray, toward the camera when negative; its screen position stays the same, but depth testing uses the shifted position.
- An emissive mesh (lit surface), a `FAKE_LIGHT` sprite (glare), and a Point/Spot lamp (illumination on nearby geometry) are separate layers; each can be driven by the same argument, with intensity, halo size, and lamp power set independently.
- Ground-unit night lamps: bind emissive, fake-light, and lamp layers to the argument in `GT.animation_arguments.headlights`; no scripting is required. Layers bound to `stoplights` stay dark during AI braking.
- Fake-light surface mode uses quad plate centers as origins and face normals as directions. It requires one or two UV sets; when two exist, one UV layer name must contain `back`.
- Rabbit-light sequencing uses animated luminance and per-vertex delay weights from the vertex's first group membership. Keep `delay` as the only group affecting those vertices, or verify membership order explicitly.

### Emission and cockpit textures

- Cockpit backlighting is self-illumination of a panel or legend, not a Point/Spot lamp or a `FAKE_LIGHT` sprite. A LightMap is baked lighting or ambient occlusion, not an active local lamp.
- **Self Illumination** (Opaque): glow = Emissive color or image x `Emissive Value`. With a constant color, an image's Alpha linked to `Emissive Mask` selects the glowing pixels. The deferred renderer cuts the glow off at 0.1 (`emissiveValueMax` in `Bazar/shaders/deferred/GBuffer.hlsl`): a higher `Emissive Value` then has no effect. Use it for backlit labels and weak lamps.
- **Additive Self Illumination** (`SUM_BLENDING_SI`), for bright lamps with bloom: **glow = Base Color (linear) x `Emissive Value` x 5** (`emissivePS` in `Bazar/shaders/model/functions/forward_def_ps.hlsl`), without the 0.1 limit. The Emissive color and `Emissive Mask` have no effect. Without images, the Emissive color must not be black, or the exporter selects another shader. An image linked to Emissive replaces Base Color: glow = image x alpha² x `Emissive Value` x 5. The same value is then much brighter than with a dark Base Color.
- At value 0, an additive surface is invisible. For a lamp that also has an off look, keep the normal opaque part and put an additive copy of its surface 0.3 mm in front, moved along the normals. Example: `add_scanner()` in `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_animations.py`.
- An additive glow only adds light: over a light unlit surface, its color washes out by day (red turns pink). Put a third copy between the two, in the lit color: opaque, the panel's own material with an image of the lit look, `VISIBLE` only while the glow is on. Example: `paint_material()` in `$OPSDCS_ROOT/Mods/aircraft/knight-rider/Shapes/Sources/build_kitt_dash_lights.py`.
- Animate brightness with `EMISSIVE_ARG` and the color with `COLOR_ARG` (keys on `Emissive Value` and Base Color). At night in ModelViewer, 0.01 with a red of 1 is already bright, and 3 turns pale yellow-white with a large bloom, so raise the values by factors. With the same hue, more green makes bright red more yellow, more blue makes it more pink.
- If keys get lost because they are too small, multiply `Emissive Value` by a factor and divide Base Color by it: the glow stays the same. Too high a factor loses the color keys instead (2-3 works for the scanner colors of KITT, from about 10 they get lost).
- **Keep glass away from additive glow:** see Glass in `number-type-glass.md`.
- Keyframe a shared EDM material node tree's `Emissive Value` once and set `EDMProps.EMISSIVE_ARG` on each mesh for independently controlled cells. A value held constant from frames `100..200` is already at full strength at argument `0`; keep raising it toward frame `200` if full strength should occur at argument `1`.
- For a cockpit-livery `mfdN` replacement, UV-map the mesh and connect an image to its EDM material's Base Color. The image can remain outside mounted runtime texture paths when the cockpit livery replaces it. The surface need not be flat: the page follows the UV layout, so curved or hanging geometry works unchanged. Builders: `$OPSDCS_ROOT/Mods/tech/kneeboard-overlay/Shapes/Sources/build_overlay_panel.py` (flat), `build_overlay_toilet_roll.py` (curved).
