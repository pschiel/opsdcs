# camcontrol

Camera helper scripts for DCS videos: smooth the mouse look and zoom of a recorded track, record and smooth a free-camera path, and a scene runner prototype that plays scripted camera shots.

## Layout

| Path | Contents |
| --- | --- |
| `tools/cam.py` | Command line for all helpers |
| `tools/trk_smooth.py` | Track -> same track with smoothed mouse look and zoom (standalone, no DCS needed) |
| `cam-record.lua` | Records the camera relative to an object (CSV) |
| `tools/smooth_path.py` | Recording -> smoothed path (`.lua`) and plot |
| `camcontrol.lua` | Loader for the hook state: loads the `cam-*.lua` modules, registers one frame callback, `Cam.run(name)`, `Cam.stop()` |
| `cam-scene.lua` | Scene runner: parser, objects and events, step types |
| `cam-math.lua` | Vectors, object frames, easing, direction blending |
| `scenes/*.scene` | Example scene |
| `fixtures/` | Mission-script fixture for the example scene |

User data lives in `Saved Games/DCS/camcontrol/` (`lfs.writedir() .. "camcontrol/"`, created at load):

| Path | Contents |
| --- | --- |
| `recordings/` | Recorded flights (`.csv`) and smoothed paths (`.lua`, `.lua.png`) |
| `scenes/*.scene` | Your scenes; a name found here wins over the repository example |
| `keys/*.keys` | Key frame files (`key` lines, written by hand), included with `keys NAME` |

`tools/cam.py` assumes `~/Saved Games/DCS/camcontrol`; `CAMCONTROL_DATA` points it elsewhere (other DCS profile). The Python tools run through `uv` (numpy, matplotlib).

## Loading

The recorder and the scene runner run in the GUI hook state. The dev loader (`Saved Games/DCS/Scripts/Hooks/opsdcs-dev-loader.lua`) sets `CamcontrolBasedir` and loads `camcontrol.lua` at DCS start, after `opsdcs-api`. `python tools/cam.py load` reloads it (`scene` and `run` do this themselves), so Lua edits apply without restarting DCS. `trk-smooth` needs neither DCS nor the hook.

## Smoothed track replay

```text
python tools/cam.py trk-smooth NAME [OUT] [--sigma 0.25 --zoom-gap 2 --zoom-tail 0.4 --no-zoom --dump ...]
```

`NAME` is a path or a track name in `Saved Games/DCS/Tracks`; the output is `NAME-smooth.trk` next to it. The replay shows the same flight with a smoothed cockpit view.

The tool rewrites the recorded inputs: mouse look (`iCommandPlaneViewHorizontal`/`Vertical`, 2007/2008) and mouse wheel zoom (`iCommandPlaneZoomView`, 2009) are relative inputs that DCS sums. It replaces the mouse look with the differences of its Gaussian-smoothed running sum every `--dt` (0.01 s); wheel notches less than `--zoom-gap` apart count as one scroll, whose total zooms in one eased movement until `--zoom-tail` after its last notch. The total movement stays the same. The resulting head angles (`iServiceInformAboutUserHAngle`/`VAngle`, 2142/2143) are smoothed with them. The smoothing restarts at every view switch (`iCommandView*`: F1-F12, center, free camera jump, next object), so no movement moves into another view. `--sigma`, `--zoom-gap` and `--zoom-tail` are in seconds; `--dump` lists the commands of a track.

Track format: the `.trk` is a zip; `track/action` (inputs) and `track/world` are `BIN` followed by records `<f64 model time> <u32 type> <u32 seq> <u32 length> <u32 unused> <payload>`, `seq` counting over both files. An input (type 2) has a 16-byte big-endian payload `<u32 flag> <u32 command> <f64 value>`. Inserted records need `seq` renumbered over both files.

## Camera path recording

```text
python tools/cam.py rec [UNIT]             start recording the camera relative to UNIT (default: own aircraft)
python tools/cam.py save NAME              stop, write recordings/NAME.csv
python tools/cam.py smooth NAME [--speed 3 --sigma 1.5 ...]   recordings/NAME.csv -> recordings/NAME.lua (+ .lua.png plot)
```

Fly the free camera around the unit while recording; every frame stores the model time, the camera pose, the FOV and the unit's position and heading/pitch/bank. `smooth` turns the camera into a smoothed path relative to the unit, which the scene step `path NAME on UNIT` plays back. Record on a parked aircraft or in active pause (see Findings).

## Scene runner (prototype)

A scene file lists objects and timed camera steps; the runner writes the free camera every frame (live mission or track replay). Prototype, not developed further: it was built and run for `scenes/missile-shot.scene` (recorded flight around an F-16, AIM-120 launch, orbit of the missile, arc to the Su-25, look back until impact).

```text
python tools/cam.py scene missile-shot     fresh start of the scene's mission or track, then run the scene
python tools/cam.py run missile-shot       run the scene in the running mission
python tools/cam.py stop | status | load
```

One statement per line, `#` starts a comment. Positions are `forward,up,right` in metres.

Header:

| Line | Meaning |
| --- | --- |
| `mission "PATH.miz" lua=FILE` | `cam.py scene` starts this mission fresh and runs the mission-script file |
| `track PATH.trk` | `cam.py scene` plays this track |
| `timebase model` | Times are mission time (for tracks); default: seconds since the scene start |
| `keys NAME` | Also load `keys/NAME.keys` (data folder) |
| `fov-time S` | Smoothing time of FOV changes (default 0.8) |

Objects and places:

| Line | Meaning |
| --- | --- |
| `unit A CAM-A` | Unit by name; `self` = own aircraft |
| `weapon M from A [nth=1]` | The nth weapon A launches after the scene start; events `M.launch`, `M.impact` |
| `point A.pylon = A body x,y,z` | A point on an object |
| `key front = A body x,y,z [dir=x,y,z] [fov=F]` | A camera key frame on an object |

Frames: `body` (heading, pitch, bank), `flight` (heading, pitch), `heading`, `world`.

Timeline lines: `TIME STEP arguments`.

| Time | Meaning |
| --- | --- |
| `00:21.1`, `21.1` | Scene time |
| `then`, `then+1` | When the previous step's duration is over |
| `+2` | 2 s after the previous line |
| `M.launch+1`, `M.impact-3` | Relative to an event |

| Step | Arguments |
| --- | --- |
| `path FILE on OBJ` | Smoothed recording `recordings/FILE.lua` (data folder), relative to OBJ |
| `pose KEY` | `look=REF\|REF` (first available), `drift=TAU,MIN toward=REF` (slow slide toward a point), `zoom=OBJ:FRACTION` (FOV frames the object), `open-up=S` (back to the normal FOV in the last S before impact) |
| `orbit OBJ` | `from=x,y,z rate=DEG/S laps=N delay=S spinup=S frame=flight look=REF` (negative rate: other direction) |
| `arc OBJ from=KEY to=KEY` | `time=S delay=S look=REF turn=REF@FRACTION`: eased arc around OBJ, the view turns to `turn=` from that fraction on |
| `sse CODE` | Run mission-script Lua once |
| `say TEXT` | On-screen text |
| `end` | Stop; the camera stays where it is |

Every camera step accepts:

| Argument | Meaning |
| --- | --- |
| `in=S` | Blend from the previous step (both keep running) over S; `0` (default) is a hard cut |
| `ease=smooth\|linear\|ramp:R` | Position blend; `ramp:0.2` = hard acceleration and braking |
| `turn-in=S` | View blend time (default: `in`) |
| `smooth=S` | Smooth the view direction while the step runs |

## Findings

- F2 is an orbit around the selected object, its direction fixed in world axes and always aimed at the object. F4 and RCtrl+F2 are fixed to the object's body including pitch and bank; one `LoSetCameraPosition` holds the pose relative to the object. F6 follows the latest weapon. LCtrl+F11 switches to the free camera at the exact current pose.
- Writing the free camera every frame from the objects' last reported positions is smooth. Velocity extrapolation adds jitter: `DCS.getModelTime()` has 1 ms resolution.
- Export `PositionAsMatrix` is wrong; Heading/Pitch/Bank give the correct axes. World objects have no velocity.
- A track replay does not move the camera while a script writes it every frame. `DCS.startMission(<file>.trk)` plays a track.
- Recording relative to a flying object picks up about one frame of its movement (1 m at 220 m/s) as an offset; record on a parked aircraft or in active pause.
