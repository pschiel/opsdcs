---
name: dcs-indicator
description: |
  Load to build or fix cockpit displays (HUD, MFD, gunsight, 2D overlays): indicator init and page scripts, elements (text, meshes, textures, lines), controllers, clipping masks (h_clip_relation, level), fonts, materials, connector geometry, render-target textures and monitor viewport export. Also for blank, clipped or misplaced symbology. Has a stub for init globals, elements and controllers.
---

# Skill: dcs-indicator

## Model

- `device_init.lua` registers an indicator in `indicators`: class, init script, optional parent device, optional geometry and render target (fields: `../dcs-cockpit/references/stubs/device-init.lua`; load order: `dcs-cockpit`). Numeric indicator IDs follow array order; the stock kneeboard appends itself last (`dcs-device`).
- The **init script** sets the indicator type, the render passes (`purposes`), the page files and the first page.
- **Page scripts** create elements; `Add` draws them in that order.
- **Parameters** (`dcs-device`) drive elements through controllers. Init and page scripts share no globals with device or mainpanel scripts. An indicator is neither its parent device nor a mainpanel gauge.
- Stub: `references/stubs/indicator.lua`. Shared cockpit functions: `../dcs-device/references/stubs/device.lua`, section "Functions available in device and indicator env".
- Example, `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/`: `device_init.lua` (`ccIndicator` entries), `Displays/MFD/MFD_init.lua` (type, purposes, pages), `Displays/MFD/MFD_pages.lua` (one page set for three MFDs, each gated on its own page parameter; pages in `Pages/`, order in `MFD_page_list.lua`), `Displays/MFD/MFD_helpers.lua` (elements, `Add`). Stock composition: `$DCS_GAME_ROOT/Mods/aircraft/F-16C/Cockpit/Scripts/device_init.lua`.

## Init script

- Load `devices_defs.lua` (`indicator_types`, `render_purpose`), then set the globals under "Indicator init globals" in the stub.
- `page_subsets[subset_id]` = page file; `pages[page_id]` = subset IDs in draw order (shared backgrounds, overlays); `init_pageID` = first page.

| `indicator_type` | Use |
| --- | --- |
| `COMMON` | page or MFD |
| `COLLIMATOR` | collimated HUD or sight |
| `HELMET` | symbology positioned by the current view transform; needs `page_subsets`, `pages`, `init_pageID` and `purposes` like the others |

- Collimated sight: `SetScale(MILLYRADIANS)`, `collimated = true` on projected elements, `additive_alpha = true` for HUD glow. Keep glass and occlusion masks separate from the symbology; tune `collimator_default_distance_factor` to the sight geometry. Example: `$DCS_GAME_ROOT/Mods/aircraft/P-51D/Cockpit/Scripts/Gunsight_K14/Indicator/`.

### Render purposes

`purposes` lists every render pass the indicator draws in. All values with their stock users: `render_purpose` in the stub.

| Purpose | Draws |
| --- | --- |
| `GENERAL` | the page on its cockpit geometry in cockpit view (Debug Mod displays) |
| `SCREENSPACE_INSIDE_COCKPIT` | `screenspace = SCREENSPACE_TRUE` overlays in cockpit view |
| `SCREENSPACE_OUTSIDE_COCKPIT` | the same overlays in external views |
| `HUD_ONLY_VIEW` | in the HUD-only view, cockpit hidden |
| `BAKE` | nothing directly; a native producer fills the render target ([Render-target textures](#render-target-textures)) |

- Element controllers `{"render_purpose", purpose, ...}` and `{"screenspace_position", purpose, x, y}` show or displace one element per pass.
- `try_find_assigned_viewport(...)` replaces `purposes` when a monitor viewport is assigned ([Monitor viewports](#monitor-viewports)).

### Geometry and scale

- Three EDM connectors (center, down, right; `device_init.lua` geometry) position a 3D page. With orthogonal connectors, half-width = `|RIGHT − CENTER| + sw` and half-height = `|DOWN − CENTER| + sh`, in metres. `sw`/`sh` = wanted half-size minus connector distance; `sx_l`/`sy_l`/`sz_l` offset the centre in metres.
- `SetScale(FOV)`: `GetScale()` is the half-width; `x = ±1` and `y = ±GetAspect()` are the page edges. A square page covers `-1..1` on both axes.
- Init global `geometry = {Width = W, Height = H}` (full size) or `{HalfWidth = w, HalfHeight = h}` overrides the connector size. Each axis resolves on its own; `Width` wins over `HalfWidth`, `Height` over `HalfHeight`. Without size fields the connectors set the size; without both, a `ccIndicator` has half-size 0.1 × 0.1. Separate globals `Width`, `Height`, `HalfWidth`, `HalfHeight` do nothing.

## Elements

`CreateElement`, unique `name`, fields of its type, `Add`. Fields and types: stub. Paths below are in `Cockpit/Scripts/` of the mod under `$OPSDCS_ROOT/Mods/aircraft/`; the Debug Mod pixel page is optional and not loaded.

| Element | Main fields | Example |
| --- | --- | --- |
| `ceStringPoly` | `value`, font `material`, `stringdefs` | debug-mod `Displays/MFD/MFD_helpers.lua` `mfd.text_page` (monospace TTF) |
| `ceMeshPoly` | `vertices`, `indices`, `material` | debug-mod `Displays/MFD/Pages/pixel_display.lua` |
| `ceTexPoly` | texture `material`, `vertices`, `indices`, `tex_coords` | flying-carpet `Displays/TV/indicator/TV_helpers.lua` (`tv.picture`) |
| `ceSimpleLineObject` | `vertices`, `width`, optional point controllers | kitt `Displays/TV/Pages/wireframe.lua` |
| `ceSimple` | named parent | debug-mod `Displays/MFD/Pages/pixel_display.lua` |

- Assigning a table to an element field copies it: build `vertices`, `indices` and other lists completely first.
- `vertices` and `tex_coords` are 1-based arrays; `indices` are 0-based into them. A `[0]` entry is appended after the last vertex and shifts every index by one.

### Controllers

- `element_params` lists parameter names exactly as published. Controllers use **zero-based** positions in that list. Example: `Displays/TV/Pages/wireframe.lua` with `Displays/TV/Wireframe/projection.lua` (KITT).
- Controllers start from `init_pos` and the parent transform, not from the previous frame.
- `move_left_right_using_parameter` / `move_up_down_using_parameter`: X/Y offset = value × gain, in metres. With `SetScale(FOV)`, multiply a page-unit gain by `GetScale()`. Example: `Screen:crt` in `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Cockpit/Scripts/Displays/Common/text_screen.lua`.
- `line_object_set_point_using_parameters`: `x_gain`/`y_gain` offset a line point from its base vertex.
- `ceTexPoly` texture states: `{"change_texture_state_using_parameter", param_index}` with `state_tex_coords = {{uv_set_1}, {uv_set_2}, ...}`; state 0 is `tex_coords`, state n is `state_tex_coords[n]`.

### Clipping masks

- Every pixel has a level (stencil buffer), 0 before the first mask. `h_clip_relation` compares the pixel's level with the element's `level` or changes it. Relations: `h_clip_relations` in the stub; load `elements_defs.lua`. An element without a relation ignores levels.
- Example, all steps below: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Displays/MFD/Pages/clipping_test.lua` (MFD page 16). `BASE` is the indicator's first level:

| Step, in draw order | Relation | `level` | Result |
| --- | --- | --- | --- |
| Display area mask | `REWRITE_LEVEL` | `BASE` | display = `BASE` |
| Symbol inside the display | `COMPARE` | `BASE` | cut at the display edge |
| Window mask (occultation window) | `INCREASE_IF_LEVEL` | `BASE` | `BASE + 1` where the window overlaps the display |
| Symbol hidden by the window | `COMPARE` | `BASE` | shown in the display outside the window |
| Symbol only in the window | `COMPARE` | `BASE + 1` | shown in the window inside the display |
| Remove the window: same shape and position | `DECREASE_IF_LEVEL` | `BASE + 1` | window = `BASE` again |

- Masks affect only elements drawn after them (`Add` order, then subset order in `pages`).
- `*_IF_LEVEL` elements draw and change the level only where the level matches, so a window stays inside the display. `REWRITE_LEVEL`, `INCREASE_LEVEL` and `DECREASE_LEVEL` act on every pixel they cover, also outside the display.
- Levels carry over to indicators drawn later (Debug Mod MFDs: `indicators` order) wherever they cover the same pixels, e.g. a HUD in front of an MFD. Give each indicator its own level range, including its window levels; indicators that share page files need a base per indicator. Examples: `MFD_CLIP_LEVEL` in Debug Mod's MFD page subsets (`Displays/MFD/MFD_*_pages.lua`); `DEFAULT_LEVEL` in `$DCS_GAME_ROOT/Mods/aircraft/A-10C/Cockpit/Scripts/MFCD/indicator/MFCD_useful_definitions.lua`. Levels up to 15 are the usual range; higher ones work.
- Invisible masks: `isvisible = false` or `blend_mode = IBM_NO_WRITECOLOR`. Opacity 0 and material alpha 0 also still write the level.
- Switch a mask with a visibility controller: a hidden mask writes no level, the same as `isdraw = false`. Use the same controllers on the element that removes it. A visibility controller overrides `isdraw = false`.
- `SetDefaultClip` sets `COMPARE` at `DEFAULT_LEVEL + 1` (2), **not** at `DEFAULT_LEVEL` (1).
- To debug a mask, set `isvisible = true` and a half-transparent material.

### Fonts and colors

- `MakeFont(description, rgba, material_name?)` returns a text material. `stringdefs` = `{glyph height, glyph width, ...}`; adjust the width if text looks stretched.

| Font | Description |
| --- | --- |
| Built-in | `{used_DXUnicodeFontData = "font_dejavu_lgc_sans_22"}` |
| TTF | `{class = "ceUITTF", ttf = "DejaVuLGCSansMono-Bold.ttf", size = 17}`; use fonts from existing cockpit scripts, GUI and Windows font paths may not work. Example: `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/KNEEBOARD/indicator/definitions.lua` |
| Texture atlas | `texture`, `size`, `resolution`, `default`, `chars` (stub). Example: `$DCS_GAME_ROOT/Mods/aircraft/F-4E/Cockpit/Scripts/Common/fonts.lua` |

- The `MakeMaterial` RGBA of a solid color can differ from its final cockpit color. MFD colors drawn directly in the cockpit can get much brighter and more saturated at night; a dedicated viewport keeps the input colors. Orange `(255, 165, 0, 255)` can look yellow in the cockpit: use much less green. Compare both views in the intended lighting.

## Where the indicator draws

### Monitor viewports

- Init script: `dofile(LockOn_Options.common_script_path .. "ViewportHandling.lua")`, then `try_find_assigned_viewport("LEFT_MFCD")`. The selected `Config/MonitorSetup/*.lua` defines `LEFT_MFCD = {x = ..., y = ..., width = ..., height = ...}`. Other common names: `CENTER_MFCD`, `RIGHT_MFCD`.
- With an assigned viewport, the helper sets the viewport, sets `render_target_always = true` and replaces `purposes` with `GENERAL`, `HUD_ONLY_VIEW`, `SCREENSPACE_OUTSIDE_COCKPIT` and `SCREENSPACE_INSIDE_COCKPIT`. The export does not create a `render_target_K` texture.
- `update_screenspace_diplacement(aspect, is_left, zoom_value)` (optional) sets the default HUD-only viewport rectangles; `aspect` = width / height (`GetAspect()` is height / width).
- Order: `purposes`, `update_screenspace_diplacement`, `try_find_assigned_viewport`. A later `purposes` or `update_screenspace_diplacement` overwrites the assigned viewport's values.
- Examples: `$OPSDCS_ROOT/Mods/aircraft/debug-mod/Cockpit/Scripts/Displays/MFD/MFD_left_init.lua`, `../dcs-config/examples/Config/MonitorSetup/MFD Example.lua`.

### 2D overlays

- List the `SCREENSPACE_*` and `HUD_ONLY_VIEW` passes in `purposes`, set `screenspace = ScreenType.SCREENSPACE_TRUE` (`elements_defs.lua`) on each element and size it with its vertices. `screenspace_position` places it per view.
- `SetCustomScale(...)` changes `GetScale()` and non-screenspace FOV geometry, not the pixel size of these elements.
- Examples: `$OPSDCS_ROOT/Mods/aircraft/spacex/Cockpit/Scripts/Displays/Telemetry/indicator/` (cockpit, external and HUD-only views), `$DCS_GAME_ROOT/Mods/aircraft/TF-51D/Cockpit/Scripts/ControlsIndicator/`.

### Render-target textures

- Numbering: target `K` is one-based, source `N = K - 1` zero-based. `mirrorsN` is a separate family (`dcs-cockpit`).

| Name | Where |
| --- | --- |
| `K` | third geometry value in `device_init.lua`, e.g. `{{}, {}, 2}` |
| `N` | indicator init `render_target` |
| `render_target_K` | Lua material |
| `mfdN` | cockpit runtime texture (stock kneeboard: target 4, `mfd3`) |

- Only a native producer fills a target: TV/FLIR cameras, moving maps, the stock kneeboard and module-specific bake indicators. A plain `ccIndicator` never does: with `purposes = {render_purpose.BAKE}` and a target number the texture stays empty, whatever the element settings.
- A native camera indicator chooses its picture with its screen condition: 1 = TV scene in colour, 2 = FLIR (hot white). Changing it during a mission leaves the camera pictures half gray until the mission restarts. Several cameras render at the same time, each with its own indicator and render target: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/EFM/src/cockpit/camera.cpp`.
- Lua pages without native code: the stock kneeboard renders `Cockpit/Scripts/KNEEBOARD/pages/*.lua` into target 4 (`1.lua` is the default page). Map `mfd3` onto the mesh; it shows the selected kneeboard page.
- Lua pages with native code: a small indicator class in the mod's DLL renders its page into its target. Example: `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/EFM/src/cockpit/bake_indicator.cpp` with `Cockpit/Scripts/Displays/TV/indicator/` (`BAKE`, screen connectors, target 1) and the cockpit livery mapping `OldTV_Screen` to `mfd0`. Elements need no special `screenspace` or controller. Build and loading: `dcs-cpp`.
- A page baked with connector geometry fills the texture: `x = ±1` and `y = ±GetAspect()` are its edges. A mesh with UVs `0..1` shows the full page, stretched to the mesh's aspect. Check the orientation with corner markers.
- Fine repeating patterns alias against the target's pixels: use coarse periods with soft alpha for overlays such as scanlines. Example: `Screen:scanlines` in `$OPSDCS_ROOT/Mods/aircraft/flying-carpet/Cockpit/Scripts/Displays/Common/text_screen.lua`.
- Show a baked Lua page through `mfdN`: cockpit livery on an EDM material, or `MakeMaterial("mfdN", {255, 255, 255, 255})` on a `ceTexPoly`. A page element with material `render_target_K` draws through DCS's MFD material instead. On every draw it takes colour or black and white, negative, brightness and contrast from the element. A Lua element sets none of them, so it shows a washed-out gray. Native code sets them per element with `ceSimple::set_custom_mfd_material_params(colored, inverted, brightness, contrast, 0)` (0..1, 0.5 = unchanged), also live. Example: `$OPSDCS_ROOT/Mods/aircraft/knight-rider/EFM/src/cockpit/bake_indicator.cpp` with `Cockpit/Scripts/Displays/TV/TV_helpers.lua` (`tv.camera`). Flying Carpet's TV pages show the camera (`mfd2`) and the map (`mfd1`) this way (`Displays/TV/indicator/Pages/`). The camera target refreshes only while something draws with `render_target_3`: a tiny quad in the `GENERAL` pass, `Sensors/Camera/indicator/`.
- `{"increase_render_target_counter"}` counts draws with the indicator's own `render_target_K` material; baking does not need it. `{"to_render_target", 0|1}` works only in the kneeboard.
- `render_target_always = true` keeps an active target updating outside its own cockpit. Without it, an exported camera feed can stay visible but freeze in external or other-aircraft views. It creates no target; some module video producers also need their own bake-always call.

## Blank indicator

| Check | What |
| --- | --- |
| `dcs.log` | init and page load errors |
| Loading | `device_init.lua` entry and init path, `page_subsets` paths, `pages`, `init_pageID`, `Add` calls |
| Parameters | published names, zero-based controller indexes, controller arguments, gain and value type; live values: `show_param_handles_list(true)` (turn it off afterwards) |
| Drawing | `purposes`, clip level and order, alpha and material, parent transform, `screenspace`, `collimated` |

## Where

- `$DCS_GAME_ROOT/Scripts/Aircrafts/_Common/Cockpit/`: `devices_defs.lua` (types, purposes, page-by-mode helpers), `elements_defs.lua` (scales, `ScreenType`, clip relations and levels, blend modes, `set_circle`, `buildConvexPolyIndices`, `drawIndicatorRefGrid`), `ViewportHandling.lua`.

## Routing

- `device_init.lua`, connectors, gauges, mirrors: `dcs-cockpit`. Parameters, devices, stock kneeboard and padlock: `dcs-device`. Connector placement, screen meshes: `dcs-edm`. Cockpit livery mappings: `dcs-livery`. Monitor setups: `dcs-config`. Native indicators: `dcs-cpp`. Overlays on another aircraft: `dcs-plugin-system`.
