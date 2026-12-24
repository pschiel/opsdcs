# ModelViewer

Standalone EDM viewer installed with DCS (`ModelViewer2`). Part of `dcs-edm`; the skill keeps the essentials, this file holds setup, behavior, and the menu reference.

## Setup and mounts

- Profile: `$USERPROFILE/Saved Games/edModelViewerTrunk/`. Log: `Logs/model_viewer2.log` (missing texture resource names, LOD load failures).
- Startup script: `Saved Games/edModelViewerTrunk/autoexec.lua`. Install `assets/modelviewer-autoexec.lua` there and set `saved_games_path` to the active profile, e.g. `C:/Users/name/Saved Games/DCS/`. Restart ModelViewer after changing it. Autoexec globals: `references/stubs/modelviewer-autoexec.lua`.
- Install-side configuration: `$DCS_GAME_ROOT/Config/ModelViewer*` and `ModelViewer.lua`; then Saved Games ModelViewer `Config/autoexec.cfg` and optional `Config/ModelViewer.cfg` (see `dcs-config`).
- ModelViewer mounts are separate from DCS plugin mounts. The scanner recursively mounts `Mods` and `Liveries`, but texture directories must contain `texture` in their path.
- Exporter preferences can launch ModelViewer after export with arguments such as `--reload --single s $FILE$`; disable auto-run for overwrite-only workflows.

- **Every further ModelViewer window (`ModelViewer2:1`, ...) has its own profile, `Saved Games/edModelViewerTrunk_1/` and so on. Without its own `autoexec.lua` there, it does not mount the mods and shows `MISSING TEXTURE`.**
- Screenshot from a script: keep the user's window open, so that the new one uses its own profile (otherwise it uses the main one). Start `ModelViewer2.exe "<model>.edm"`, wait about 12 s, save its window with `PrintWindow(hwnd, hdc, 3)` and stop only that process ID. Copy `autoexec.lua` into its profile for the textures and remove the copy afterwards. To show arguments and angles without clicks, export small preview EDMs: fixed values with the argument at -1, and the model turned instead of the camera. For night, send `WM_LBUTTONDOWN`, `WM_MOUSEMOVE` and `WM_LBUTTONUP` with `PostMessage` to drag the Sun slider (`WEATHER`) down; its position depends on the window size.

## Reload behavior

- An overwritten EDM hot-reloads.
- `Tools -> Reload textures` applies an overwritten loose texture in a mounted folder without a restart.
- Loading a model mounts its folder to `/models/` and the `Textures` folder inside it (`<edm folder>/Textures`) to `/textures/`. A mod's `Textures` folder next to `Shapes` loads only through the `autoexec.lua` scan of the Saved Games `Mods` folders; for a model outside them, put its textures in `<edm folder>/Textures`.
- `Tools -> Mount textures -> Mount zip` must run before the texture is first requested. A zip mounted after that keeps the `MISSING TEXTURE` placeholder through `Tools -> Reload textures` and another `File -> Load model`.
- A mounted zip is locked while ModelViewer runs. Close ModelViewer to replace it.
- `Show -> View mounts` with `View only textures` lists mounted texture folders and zips.
- `Tools -> Reload shaders` is disabled and logs `Shader reloading is disabled for performance reasons`.
- Restart to index new model filenames, texture directories added after startup, changed `description.lua` files, and `autoexec.lua` changes.

## Validation workflow

- `Args` panel (Arguments): lists every exported argument; sweep each through `-1..1` for direction, neutral state, deformation, visibility thresholds, material changes, damage stages, and animated collision alignment. `BOARDNUMBER (ACFT ONLY)` sets an aircraft board number; `SELECT ARGS` filters the list.
- Before DCS testing, also check top/front/side orientation, scale, bounding/user boxes, collision views, connector names/orientation, LOD transitions, transparent sorting, normal-map direction, RoughMet response, alpha, decals, and emissive/fake lights.
- ModelViewer treats a loaded model as a cockpit when its file name starts with `Cockpit_`: it keeps the current camera instead of switching to `Object view`, enables cockpit lighting (cockpit cubemap, ILV status), and in `Camera -> Cockpit view` draws connectors as boxes at their exported size. Under any other name, every connector draws as a default-size cube.
- LODs: `LOD distances info` reports `FAILED_TO_LOAD`; a farther `.lods` LOD with more arguments than a closer one is rejected with `More distant lod must not have more arguments than closer!`.
- `Generate/Save livery file` writes a `description.lua` scaffold listing every material section and texture channel of the loaded EDM; use it to read channel numbers (see `dcs-livery`).
- `ImGui toolbox -> ILVBuilder` bakes an Indirect Light Volume, the `<model>.edm.ilv` data used by `View -> Cockpit Global Illumination`. In stock ModelViewer2 the bake crashes at `composing GBuffers for sun directions...`.
- `Tools -> Collision shell picker` / `Tools -> Collision segment picker` list the model's shell or segment names with colors; clicking a name blinks that object. Enable `Show model collision` in the toolbar to see the collision objects.
- `Tools -> Liveries tool` applies a livery from the selected database type. A type that does not match the model logs `Set livery` and changes nothing: for `f-16c_bl50.edm`, `F-16C_50` applies and `f-16c bl.50` does not.
- `Tools -> File system browser` loads an EDM with one click and stays open for browsing models.
- `View -> Draw mode -> Material errors` shows in-range base color as dark grey, too dark as blue, too bright as orange-red, and clipped color as magenta. Limits are in `CheckMaterialError`, `$DCS_GAME_ROOT/Bazar/shaders/deferred/compose.hlsl`.
- `Tools -> Test With Model` (Ctrl+Shift+X) draws spheres at the hit points between loaded models. Load the second model with `File -> Add model`.
- `Tools -> Test Shell Fragment Volumes` (Ctrl+Shift+Z) draws a cone and shows its collisions with a second model loaded through `File -> Add model`.
- `Edm Tools -> Convert gltf model` accepts `.gltf`, not `.glb`. It writes `<name>.edm` beside the source without a save prompt and loads the result.

## Menu reference

Entries as shown in the current build; shortcuts in parentheses. Behavior is noted only where verified.

### File

Open containing folder; Copy full path; Load model (Ctrl+N); Add model (Ctrl+M); Load animation (Ctrl+T); Recent Files; Load session; Save session; Save session as; Exit (Ctrl+Q).

### Camera

Default; Top; Bottom; Left; Right; Front; Back; Object view; Cockpit view; Set camera mode Ortho; Rotate model; FOV controller.

### Show

- Show statistics; User box; Bounding box; Bounding box NDC; View mounts; Show box angles; Free camera mode; Show connectors (Ctrl+M, S); Show model grid; Show world grid; Log view.
- Model shell: Model (Shift+1); Model _Shell _Line (Shift+2); Model _Shell (Shift+3); Model _Line (Shift+4); Shell _Line (Shift+5); Shell _BVH (Shift+0); Shell (Shift+6); Shell Skin (Shift+-); Line (Shift+7); BVH (Shift++); GShell (Shift+8); Model _GShell (Shift+9). `Shell` shows `COLLISION_SHELL` geometry, `Line` shows `COLLISION_LINE` segments, and the combined modes overlay them on the render model.

### View

- Draw mode: Wireframe (F2); Default (F1); Albedo (F3); Normals (F4); Roughness (F5); Metallic (F6); Emissive (F7); Material errors (F8); Ambient occlusion (F9); Cavity (F10); GBuffer layers (F11); Cockpit GI (F12); Diffuse light (Shift+F11); Selected objects (Shift+F2). The single-channel modes show each material input separately, which exposes wrong channel packing.
- Model render mode: Default (Ctrl+1); Only transparent (Ctrl+2); All shadowcasters (Ctrl+3); Only fake lights (Ctrl+4); Only skins (Ctrl+5); Only meshes with 1 control node (Ctrl+6); Only glass (Ctrl+7); Only decals (Ctrl+8); Only deck (Ctrl+9). Isolates meshes by material or node type.
- Draw bones; Shadows; Cockpit Global Illumination (Shift+C, G); MSAA; Paint nodes.

### Tools

- Enable/disable animation (Ctrl+A); Cleanup model (Ctrl+Alt+C); Capture cubemap; Reload shaders (Ctrl+Shift+E); Reload models (Ctrl+Shift+M); Reload textures; Mount textures (Mount folder, Mount zip); Connectors on top; Add cubemap; Benchmark Mode (Ctrl+B); Preferences (Ctrl+P).
- Animation player; Animator plugin ui; Enable graphics parts collision check (Ctrl+Shift+C); Carrier plugin ui; Collision segment picker; Collision shell picker; Connector master (Ctrl+M, M); Connector tools (Ctrl+M, C); Decal plugin ui; File system browser (Ctrl+Shift+F); Grid options; LOD tool (Ctrl+Shift+L); Move objects; Weather tools.
- Start intersection benchmark (Ctrl+I); Clear intersection benchmark data (Ctrl+Shift+I); Start closest point benchmark (Ctrl+J); Clear closest point benchmark rays (Ctrl+Shift+J).
- Liveries tool (Ctrl+L); Clear decals (Ctrl+Shift+D); Show plane (Ctrl+Shift+P); Test Shell Fragment Volumes (Ctrl+Shift+Z); Test With Model (Ctrl+Shift+X); Enable texel density checker (Ctrl+Shift+T).

### Effects

- Add movable: Wingtip contrails; Touchdown smoke; Smoke and fire; Exhaust trail for aircraft; Waves from ship; Overwing vapor.
- Add static: Piston engine pipe fire; UH-1H exhaust fire; UH-1H exhaust smoke; Mi-8 APU fire; Ground puff (reference); Ground puff (test).
- The Effects menu entries draw nothing on a model with connectors, and some crash ModelViewer; test effects in DCS.
- Clear all.

### Edm Tools

edm -> edm2 (Ctrl+Shift+W); Convert gltf model (Ctrl+Shift+Backspace); Resave current model (Ctrl+Shift+S); Build gpu flag (Ctrl+G); Build flag (Ctrl+F).

### ImGui toolbox

ILVBuilder; ParticleSystem Stat; shellFragmentVolumes; TargetView; VP00_ToneMapper.
