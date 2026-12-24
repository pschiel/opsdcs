"""Cockpit animations of the S-64 cockpit EDM, imported by build_s64.py.

The animated cockpit parts are copied from the source objects (OBJ pose, world coordinates) into the COCKPIT
collection and rigged under controls there; build_s64.py keeps them out of the merged cab shell and parents the
top controls under the cockpit origin. Every function returns pending keys [(control, argument, description,
samples)] for build_s64.key(). Cockpit arguments (Cockpit/Scripts/mainpanel_init.lua drives them):

  201  cyclic pitch      -1 = stick back .. 1 = forward (both front sticks; aft side-stick mirrored)
  202  cyclic roll       -1 = left .. 1 = right
  203  pedals            -1 = left pedal forward .. 1 = right pedal forward

Axes: Blender world (x forward, y left, z up), metres.
"""
import math

import numpy as np
from mathutils import Quaternion, Vector

ARG_STICK_PITCH, ARG_STICK_ROLL, ARG_PEDALS = 201, 202, 203
STICK_PITCH_DEG = 12.0     # stick tilt at +-1
STICK_ROLL_DEG = 12.0
PEDAL_DEG = 9.0            # pedal swing at +-1
SIDE_STICK_DEG = 15.0      # aft pilot's side-stick tilt at +-1
SEATS = {"pilot": "", "copilot": ".001"}   # OBJ name suffix: pilot right seat (y < 0), copilot left


def verts(objects):
    return np.array([tuple(o.matrix_world @ v.co) for o in objects for v in o.data.vertices])


def bounds(objects):
    p = verts(objects)
    return Vector(p.min(0)), Vector(p.max(0))


class Rig:
    """Copies parts into the cockpit collection and collects their controls and keys."""

    def __init__(self, collection, objs, control, attach):
        self.collection, self.objs, self.control, self.attach = collection, objs, control, attach
        self.pending, self.tops, self.used, self.copies = [], [], set(), {}

    def copy(self, key):
        """Cockpit copy of OBJ part `key` (once); the key leaves the merged cab shell."""
        if key not in self.copies:
            src = self.objs[key]
            new = src.copy()
            new.data = src.data.copy()
            new.name = new.data.name = "S64_Cockpit_" + key
            self.collection.objects.link(new)
            self.copies[key] = new
            self.used.add(key)
        return self.copies[key]

    def ctl(self, name, pivot, parent=None):
        c = self.control(self.collection, "S64_Cockpit_" + name, pivot, parent=parent)
        if parent is None:
            self.tops.append(c)
        return c

    def tilt(self, name, pivot, steps, parent=None):
        """Chain of controls at pivot, one per (argument, axis, degrees at +-1); returns the last."""
        c = parent
        for i, (argument, axis, deg) in enumerate(steps):
            c = self.ctl(f"{name}_{i}", pivot, parent=c)
            turn = math.radians(deg)
            self.pending.append((c, argument, f"{name}_{i}",
                                 {-1.0: {"rotation_quaternion": Quaternion(axis, -turn)},
                                  0.0: {"rotation_quaternion": Quaternion()},
                                  1.0: {"rotation_quaternion": Quaternion(axis, turn)}}))
        return c

    def connector(self, name, position, half_size):
        """Clickable point: a CONNECTOR whose unit box, scaled by half_size, is the click volume (use_OBB)."""
        import bpy
        con = bpy.data.objects.new(name, None)
        self.collection.objects.link(con)
        con.empty_display_type = "CUBE"
        con.empty_display_size = 1.0
        con.location = position
        con.scale = half_size
        con.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        self.tops.append(con)
        return con

    def hang(self, keys, parent):
        for k in keys:
            self.attach(self.copy(k), parent)

    def surface_normal(self, p, n0, skip):
        """Normal of the panel surface around the vertices p (unit vector toward the crew): a plane through ray hits
        on the static parts in a ring around them, cast along -n0. Falls back to n0."""
        from mathutils.bvhtree import BVHTree
        if not hasattr(self, "boxes"):
            self.boxes = {}
            for k, o in self.objs.items():
                try:
                    if o.type != "MESH":
                        continue
                    c = np.array([tuple(o.matrix_world @ Vector(b)) for b in o.bound_box])
                except ReferenceError:     # joined into another object by build_s64.py
                    continue
                self.boxes[k] = (c.min(0), c.max(0))
        lo, hi = p.min(0), p.max(0)
        centre = Vector((lo + hi) / 2)
        reach = max(float(np.linalg.norm(hi - lo)) / 2 + 0.008, 0.015)
        pad = reach + 0.02
        near = [k for k, (blo, bhi) in self.boxes.items() if k not in skip and not k.startswith("needle")
                and (blo <= np.array(tuple(centre)) + pad).all() and (bhi >= np.array(tuple(centre)) - pad).all()]
        if not near:
            return n0
        vs, fs = [], []
        for k in near:
            o = self.objs[k]
            base = len(vs)
            vs.extend(o.matrix_world @ v.co for v in o.data.vertices)
            fs.extend([base + i for i in poly.vertices] for poly in o.data.polygons)
        bvh = BVHTree.FromPolygons(vs, fs)
        u = n0.orthogonal().normalized()
        w = n0.cross(u)
        hits = []
        for r in (reach, reach + 0.006):
            for i in range(16):
                a = 2 * math.pi * i / 16
                start = centre + n0 * 0.05 + (u * math.cos(a) + w * math.sin(a)) * r
                loc, _, _, dist = bvh.ray_cast(start, -n0, 0.1)
                if loc is not None:
                    hits.append(tuple(loc))
        if len(hits) < 6:
            return n0
        h = np.array(hits)
        for _ in range(3):                  # plane fit, dropping hits off the plane (screws, bezels, other parts)
            m = h.mean(0)
            normal = np.linalg.svd(h - m)[2][2]
            d = np.abs((h - m) @ normal)
            keep = d < max(0.0015, np.median(d) * 2.5)
            if keep.sum() < 6 or keep.all():
                break
            h = h[keep]
        n = Vector(normal).normalized()
        if n.dot(n0) < 0:
            n = -n
        return n if n.dot(n0) > math.cos(math.radians(25)) else n0


def base_normal(p, n):
    """Turning axis of a knob or button: normal of its flat base face (skirt or end cap, the vertices nearest the
    panel), refined from the estimate n; n if the base is not a usable plane."""
    for _ in range(4):
        depth = p @ np.array(tuple(n))
        base = p[depth < depth.min() + 0.0015]
        if len(base) < 4:
            break
        sv, vt = np.linalg.svd(base - base.mean(0))[1:]
        if sv[1] < 1e-3 * math.sqrt(len(base)):        # a line, not a face
            break
        m = Vector(vt[2]).normalized()
        if m.dot(n) < 0:
            m = -m
        if m.angle(n) > math.radians(30):
            break
        n = m
    return n


def axis_centre(p, n):
    """Point on the turning axis of a round knob (normal n): circle fit to the vertices projected on the panel plane,
    dropping the worst points (pointer fins) a few times; the bounding-box centre if the fit fails."""
    u = n.orthogonal().normalized()
    w = n.cross(u)
    basis = np.array([tuple(u), tuple(w)])
    depth = p @ np.array(tuple(n))
    base = p[depth < depth.min() + 0.0015]          # skirt or end cap at the panel: a clean circle
    q = (base if len(base) >= 6 else p) @ basis.T
    mid = (q.min(0) + q.max(0)) / 2
    keep = np.ones(len(q), bool)
    c = mid
    for _ in range(4):
        a = np.c_[2 * q[keep], np.ones(keep.sum())]
        s = np.linalg.lstsq(a, (q[keep] ** 2).sum(1), rcond=None)[0]
        c, r = s[:2], math.sqrt(max(s[2] + s[:2] @ s[:2], 0.0))
        res = np.abs(np.linalg.norm(q - c, axis=1) - r)
        keep = res <= np.quantile(res, 0.8)
    half = (q.max(0) - q.min(0)) / 2
    if np.linalg.norm(c - mid) > 0.25 * half.max():
        c = mid
    # Better: a clean ring of vertices at one height (knob body, cap edge); pointers make the others irregular.
    layer = np.round((depth - depth.min()) / 0.0005).astype(int)
    best = None
    for h in set(layer.tolist()):
        ring = p[layer == h] @ basis.T
        if len(ring) < 8:
            continue
        a = np.c_[2 * ring, np.ones(len(ring))]
        s = np.linalg.lstsq(a, (ring ** 2).sum(1), rcond=None)[0]
        r = math.sqrt(max(s[2] + s[:2] @ s[:2], 0.0))
        res = np.abs(np.linalg.norm(ring - s[:2], axis=1) - r).max()
        if r > 0.002 and res < 0.0003 and (best is None or res < best[0]):
            best = (res, s[:2])
    if best is not None:
        c = best[1]
    return Vector(tuple(c @ basis)) + n * float(np.mean(depth))


def panel_frame(n):
    """(forward, lateral) on a panel with normal n: forward = +x in the panel plane (up on the instrument panel),
    lateral = n x forward, so a turn about lateral by + moves the normal toward forward."""
    ref = Vector((1, 0, 0)) if abs(n.x) < 0.7 else Vector((0, 0, 1))
    f = (ref - n * ref.dot(n)).normalized()
    return f, n.cross(f)


def boot_rings(rig, name, rings, pivot, height, steps):
    """Boot rings around a moving rod: each ring turns with the rod by its height above the pivot / height."""
    for k in rings:
        lo, hi = bounds([rig.objs[k]])
        f = max(0.0, min(1.0, ((lo.z + hi.z) / 2 - pivot.z) / height))
        end = rig.tilt(f"{name}_{k}", pivot, [(a, axis, deg * f) for a, axis, deg in steps])
        rig.hang([k], end)


def flight_controls(rig):
    """Cyclic sticks with grips, buttons and boots; pedals with rods and boots; the aft side-stick."""
    report = {}
    pitch_axis, roll_axis = Vector((0, 1, 0)), Vector((1, 0, 0))   # +: top forward / top to the right
    for seat, sfx in SEATS.items():
        side = -1 if seat == "pilot" else 1                       # sign of y on that side
        boot = [f"portboot{i}{sfx}" for i in range(1, 7)]
        lo, hi = bounds([rig.objs[boot[-1]]])
        pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
        grip = [f"manche{sfx}", f"chapeau{sfx}"] + [k for k in rig.objs if k.startswith("btn")
                                                    and side * bounds([rig.objs[k]])[0].y > 0]
        steps = [(ARG_STICK_ROLL, roll_axis, STICK_ROLL_DEG), (ARG_STICK_PITCH, pitch_axis, STICK_PITCH_DEG)]
        rig.hang(grip, rig.tilt(f"Stick_{seat}", pivot, steps))
        top = bounds([rig.objs[boot[0]]])[1].z - pivot.z
        boot_rings(rig, f"Stick_{seat}_Boot", boot, pivot, top, steps)
        report[f"stick_{seat}"] = tuple(round(c, 3) for c in pivot)
        for pedal, sign in (("L", -1.0), ("R", 1.0)):              # pedals +1: right forward, left back
            rod = f"{pedal}pedalRod{sfx}"
            lo, hi = bounds([rig.objs[rod]])
            pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
            steps = [(ARG_PEDALS, pitch_axis, sign * PEDAL_DEG)]
            rig.hang([f"{pedal}pedal{sfx}", rod], rig.tilt(f"Pedal_{pedal}_{seat}", pivot, steps))
            rings = [f"{pedal}boot{i}{sfx}" for i in range(1, 7)]
            boot_rings(rig, f"Pedal_{pedal}_{seat}_Boot", rings, pivot, bounds([rig.objs[f"{pedal}pedal{sfx}"]])[0].z - pivot.z,
                       steps)
            report[f"pedal_{pedal}_{seat}"] = tuple(round(c, 3) for c in pivot)
    # Aft pilot's side-stick (faces aft): his forward is -x and his right is +y.
    lo, hi = bounds([rig.objs["boot"]])
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    steps = [(ARG_STICK_ROLL, roll_axis, -SIDE_STICK_DEG), (ARG_STICK_PITCH, pitch_axis, -SIDE_STICK_DEG)]
    rig.hang(["cranejoystick"], rig.tilt("Side_Stick", pivot, steps))
    boot_rings(rig, "Side_Stick_Boot", ["boot"], pivot, 0.02, steps)
    report["side_stick"] = tuple(round(c, 3) for c in pivot)
    return report


# ----------------------------------------------------------------------------------------- switches, knobs, levers
# Panel controls: (OBJ parts (first = the moving part that defines the pivot), kind, label, options). Arguments and
# commands follow the order: argument FIRST_ARG + index, command FIRST_COMMAND + index (never reorder; append).
# Kinds and their argument values (rest = the pose in the source model):
#   toggle2   lever, 2 positions: -1 aft, 1 forward (ON is forward on both consoles)
#   toggle3   lever, 3 positions: -1 aft, 0 centre, 1 forward (options["sideways"]: -1 left, 1 right)
#   toggle3m  spring-loaded both ways: 0 centre, -1 / 1 while held
#   toggle2m  spring-loaded one way: 0 rest, 1 while held (the other side of the rest pose)
#   knob      continuous 0..270 deg clockwise: -1 .. 1 (light dimmers, heaters)
#   trim      continuous +-135 deg: -1 .. 1, 0 = rest
#   detent    n positions, step deg apart clockwise: -1 .. 1 in n steps; the source pose is position options["start"]
#             (default 0, the first)
#   button    pushed 3 mm: 0 .. 1
#   cover     switch guard opened 90 deg about its front edge: 0 .. 1
#   slide     quadrant lever, continuous 0 .. 1 = 0 .. deg about the quadrant axis (QUADRANT_AXIS), 0 = rest
#   lever2    2 positions: 0 rest, 1 = deg about the lateral axis at the base (or at options["pivot"] part, or about
#             the quadrant axis with options["quadrant"])
#   pull      T-handle pulled 3 cm toward the pilot: 0 .. 1
# Switches, knobs, buttons and guards move relative to the panel surface around them (Rig.surface_normal): the centre
# console and the instrument panel are tilted.
FIRST_ARG, FIRST_COMMAND = 300, 3100
TOGGLE_MIN_DEG = 20.0
QUADRANT_AXIS = (9.0315, -0.6371)   # x, z of the overhead quadrant face's arc (r 105 mm); levers slide along it
PANEL_CONTROLS = [
    # centre console: master switches, heaters, power
    (["master-bat"], "toggle2", "Battery", {}),
    (["gen-1"], "toggle3", "Generator 1 (ON / OFF-RESET / TEST)", {}),
    (["gen-2"], "toggle3", "Generator 2 (ON / OFF-RESET / TEST)", {}),
    (["rect-1"], "toggle2", "Rectifier 1", {}),
    (["rect-2"], "toggle2", "Rectifier 2", {}),
    (["ext-power"], "toggle2", "External power", {}),
    (["inverter"], "toggle2", "Inverter", {}),
    (["ignition-1"], "toggle3", "Ignition 1 (NORM / OFF / TEST)", {}),
    (["ignition-2"], "toggle3", "Ignition 2 (NORM / OFF / TEST)", {}),
    (["eps"], "toggle2", "EAPS / anti-ice 1", {}),
    (["antiice"], "toggle2", "EAPS / anti-ice 2", {}),
    (["pitot"], "toggle2", "Pitot heat", {}),
    (["cabin-vent"], "knob", "Cabin temperature (OFF .. AUTO)", {}),
    (["pod-power"], "toggle2", "Pod power", {}),
    (["tailskid"], "toggle2", "Tail skid (UP / DOWN)", {}),
    (["lvjack-l"], "toggle3", "Landing gear jack left (KNEEL)", {}),
    (["lvjack-r"], "toggle3", "Landing gear jack right (KNEEL)", {}),
    # centre console: fuel
    (["fuelpump1eng1"], "toggle2", "Forward tank pump 1", {}),
    (["fuelpump2eng1"], "toggle2", "Forward tank pump 2", {}),
    (["fuelpump1eng2"], "toggle2", "Aft tank pump 1", {}),
    (["fuelpump2eng2"], "toggle2", "Aft tank pump 2", {}),
    (["fuelxfeed"], "toggle3", "Fuel crossfeed (1 ENG / CLOSE / 2 ENG)", {"sideways": True}),
    (["fuelheatereng1"], "toggle2", "Fuel heater 1 (OFF / ON)", {}),
    (["fuelheatereng2"], "toggle2", "Fuel heater 2 (OFF / ON)", {}),
    (["fuelpumptest"], "toggle3", "Fuel indicator test (TEST IND / NORM / CONT)", {}),
    # centre console: AFCS
    (["afcs"], "button", "AFCS", {}),
    (["baralt"], "button", "Barometric altitude hold", {}),
    (["rolltrim"], "trim", "Roll trim", {}),
    (["yawtrim"], "trim", "Yaw trim", {}),
    (["cgtrim"], "trim", "C.G. trim (FWD / AFT)", {}),
    (["afcsservo"], "toggle2", "AFCS servo", {}),
    (["sticktrimcover"], "cover", "Stick trim guard", {}),
    (["sticktrim"], "toggle2", "Stick trim", {}),
    # centre console: hoist, rotor brake, pedals
    (["knobhoistcntrl"], "detent", "Hoist control (OFF / LEFT PILOT / RIGHT PILOT / AFT)", {"n": 4, "step": 60}),
    (["emgshearcover"], "cover", "Cable shear guard", {}),
    (["emgshear"], "toggle2", "Cable shear", {}),
    (["switchrotorbrake"], "toggle2", "Rotor brake (ON / REL)", {}),
    (["pedaladjustleft"], "toggle3m", "Pedal adjust left (FWD / AFT)", {}),
    (["pedaladjustright"], "toggle3m", "Pedal adjust right (FWD / AFT)", {}),
    # centre console: tank (fire fighting)
    (["knob-quantity"], "detent", "Tank quantity (SAFE .. 100 %)", {"n": 5, "step": 45}),
    (["knob-coverage"], "detent", "Coverage level (1 .. 8, SALVO)", {"n": 9, "step": 30}),
    (["knob-foam"], "knob", "Foam concentrate", {}),
    (["indicator-test", "indicator-teston"], "button", "Tank test", {}),
    (["toggle-arm"], "toggle2", "Tank arm", {}),
    (["toggle-hyd-snorkel"], "toggle2", "Hydraulic snorkel (RELEASE)", {}),
    (["toggle-foam"], "toggle2", "Foam", {}),
    (["toggle-sea-snorkel"], "toggle3", "Sea snorkel (EXTEND / RETRACT)", {}),
    # overhead: lights
    (["knob-pilot-flight"], "knob", "Pilot flight instrument lights", {}),
    (["knob-non-flight"], "knob", "Non-flight instrument lights", {}),
    (["knob-inst-scndry"], "knob", "Secondary instrument lights", {}),
    (["knob-consol"], "knob", "Console lights", {}),
    (["knob-left-pilot-inst"], "knob", "Left pilot instrument lights", {}),
    (["switchnav"], "toggle2", "Navigation lights", {}),
    (["switchstrobe"], "toggle2", "White aft light", {}),
    (["switchacolfwd"], "toggle2", "Anti-collision light forward", {}),
    (["switchacolaft"], "toggle2", "Anti-collision light aft", {}),
    (["switchspot"], "toggle2", "Searchlight", {}),
    (["switchlanding"], "toggle2", "Landing light", {}),
    (["switch"], "toggle2", "Dome light", {}),
    # overhead: misc
    (["switchpilotfan"], "toggle2", "Pilot fan", {}),
    (["knob-wiper"], "detent", "Wiper (PARK / OFF / LOW / HIGH)", {"n": 4, "step": 45, "start": 1}),
    (["switchwasher"], "toggle2m", "Washer", {}),
    (["switchyaw"], "toggle2", "AFCS yaw", {}),
    (["switchalt"], "toggle2", "AFCS altitude", {}),
    (["switchroll"], "toggle2", "AFCS roll", {}),
    (["switchpitch"], "toggle2", "AFCS pitch", {}),
    (["switchoverspdeng1"], "toggle3m", "Engine 1 overspeed test (TEST / NORM / TEST)", {}),
    (["switchoverspdeng2"], "toggle3m", "Engine 2 overspeed test (TEST / NORM / TEST)", {}),
    (["knob-ir-surveillance"], "detent", "Fire warning test (NORM, 1 .. 5, APP, ...)", {"n": 8, "step": 30}),
    (["switchfiretest"], "toggle2m", "Fire warning test", {}),
    (["switchtest"], "toggle3", "Hoist shear test (TEST 1 / OFF / TEST 2)", {}),
    (["togglecannonpitch"], "toggle3m", "Foam cannon pitch (UP / DOWN)", {}),
    (["knob-aux-heat-bac"], "knob", "Heat bleed air (COLD .. HOT)", {}),
    (["switchauxheatbac"], "toggle2", "Heat bleed air valve", {}),
    (["eltswitch"], "toggle2", "ELT", {}),
    # overhead: APP (auxiliary power plant)
    (["appmaster"], "toggle2", "APP master", {}),
    (["appstart20"], "toggle2", "APP start", {}),
    (["appfuel"], "toggle2", "APP fuel", {}),
    (["engchip"], "toggle2m", "Engine chip test", {}),
    (["toggleswitch"], "toggle2", "APP misc", {}),
    (["appstart"], "button", "APP start", {}),
    (["appstop"], "button", "APP stop", {}),
    # overhead quadrant and rotor brake
    (["n1leverl", "n1leverlstart"], "slide", "Engine 1 speed lever (SHUT OFF / GRD IDLE / FULL OPEN)", {"deg": -24}),
    (["n1leverr", "n1leverrstart"], "slide", "Engine 2 speed lever (SHUT OFF / GRD IDLE / FULL OPEN)", {"deg": -24}),
    (["fuelshutoffl"], "lever2", "Engine 1 fuel shut-off (CLOSED / OPEN)", {"deg": -20, "quadrant": True}),
    (["fuelshutoffr"], "lever2", "Engine 2 fuel shut-off (CLOSED / OPEN)", {"deg": -20, "quadrant": True}),
    (["fire.001"], "pull", "Fire handles", {}),
    (["rotorbrakehandle"], "lever2", "Rotor brake handle", {"deg": 30, "pivot": "pivot"}),
    # instrument panel
    (["PitchKnob"], "trim", "Attitude indicator pitch trim", {}),
    (["RollKnob"], "trim", "Attitude indicator roll trim", {}),
    (["bouton"], "trim", "Attitude indicator knob (copilot)", {}),
    (["disk"], "trim", "Altimeter setting (pilot)", {}),
    (["disk.001"], "trim", "Altimeter setting (copilot)", {}),
    (["disk.002", "disk.003"], "trim", "Course knob", {}),
    (["knob"], "trim", "Fuel gauge knob (pilot)", {}),
    (["knob.001"], "trim", "Fuel gauge knob (copilot)", {}),
    (["KnobLeft"], "button", "Clock (copilot) left button", {}),
    (["KnobCenter"], "button", "Clock (copilot) centre button", {}),
    (["KnobRight"], "button", "Clock (copilot) right button", {}),
    (["KnobLeft.001"], "button", "Clock (pilot) left button", {}),
    (["KnobCenter.001"], "button", "Clock (pilot) centre button", {}),
    (["KnobRight.001"], "button", "Clock (pilot) right button", {}),
]


def panel_normal(lo, hi):
    """Unit vector out of the panel toward the crew: overhead down, centre console up, instrument panel aft."""
    c = (lo + hi) / 2
    if c.z > -0.75:
        return Vector((0, 0, -1))
    if c.z < -1.7 and c.x < 9.37:
        return Vector((0, 0, 1))
    return Vector((-1, 0, 0))


def clean(key):
    return key.replace("-", "_").replace(".", "_")


def panel_controls(rig):
    """Rigs PANEL_CONTROLS; returns the control records for cockpit_controls.lua."""
    records = []
    lateral = Vector((0, 1, 0))
    skip = {k for parts, *_ in PANEL_CONTROLS for k in parts} | rig.used
    report = {}
    for index, (parts, kind, label, opt) in enumerate(PANEL_CONTROLS):
        argument, command = FIRST_ARG + index, FIRST_COMMAND + index
        p = verts([rig.objs[parts[0]]])
        lo, hi = Vector(p.min(0)), Vector(p.max(0))
        n0 = panel_normal(lo, hi)
        # ray hits around instrument-panel controls land on the raised gauge bezels: use the panel normal there
        n = n0 if n0.x < -0.5 else rig.surface_normal(p, n0, skip)
        if kind in ("knob", "trim", "detent", "button"):
            n = base_normal(p, n)
        forward, side = panel_frame(n)
        depth_of = p @ np.array(tuple(n))                       # distance out of the panel
        base = Vector(p[depth_of < depth_of.min() + 0.003].mean(0))
        tip = Vector(p[depth_of > depth_of.max() - 0.003].mean(0))
        centre = (lo + hi) / 2
        name = clean(parts[0])
        report[name] = round(math.degrees(n.angle(panel_normal(lo, hi))), 1)
        rest = 0.0
        if kind in ("toggle2", "toggle3", "toggle3m", "toggle2m"):
            # Lever angle from the panel normal, + = tip forward; a turn about `side` by + moves the tip forward.
            # options["sideways"]: the lever moves left / right instead, + = tip right (a turn about `forward`).
            axis, toward = (forward, -side) if opt.get("sideways") else (side, forward)
            off = tip - base
            a0 = math.atan2(off.dot(toward), off.dot(n))
            amp = max(abs(a0), math.radians(TOGGLE_MIN_DEG))

            def turn(absolute):
                return {"rotation_quaternion": Quaternion(axis, absolute - a0)}

            if kind == "toggle2m":
                samples = {0.0: turn(a0), 1.0: turn(-a0 if abs(a0) > 0.05 else amp)}
            else:
                samples = {-1.0: turn(-amp), 0.0: turn(0.0), 1.0: turn(amp)}
                if kind == "toggle3m":
                    rest = 0.0
                elif kind == "toggle3" and abs(a0) < math.radians(5):
                    rest = 0.0
                else:
                    rest = 1.0 if a0 > 0 else -1.0
            pivot = base
        elif kind in ("knob", "trim", "detent"):
            pivot = axis_centre(p, n)
            if kind == "knob":
                samples = {v: {"rotation_quaternion": Quaternion(n, -math.radians(135 * (v + 1)))}
                           for v in (-1.0, -0.5, 0.0, 0.5, 1.0)}
                rest = -1.0
            elif kind == "trim":
                samples = {v: {"rotation_quaternion": Quaternion(n, -math.radians(135 * v))}
                           for v in (-1.0, -0.5, 0.0, 0.5, 1.0)}
            else:
                count, step, start = opt["n"], opt["step"], opt.get("start", 0)
                samples = {-1 + 2 * i / (count - 1):
                           {"rotation_quaternion": Quaternion(n, -math.radians(step * (i - start)))}
                           for i in range(count)}
                rest = -1 + 2 * start / (count - 1)
        elif kind in ("button", "pull"):
            pivot = centre
            travel = 0.003 if kind == "button" else 0.03
            samples = {0.0: {"location": pivot.copy()}, 1.0: {"location": pivot - n * travel}}
        elif kind == "cover":
            # hinge across the front edge, on the panel surface; a turn about `side` by + lifts the aft part
            q = p - np.array(tuple(centre))
            pivot = centre + forward * float((q @ np.array(tuple(forward))).max()) \
                + n * float((q @ np.array(tuple(n))).min())
            samples = {0.0: {"rotation_quaternion": Quaternion()},
                       1.0: {"rotation_quaternion": Quaternion(side, math.radians(90))}}
        elif kind in ("slide", "lever2"):
            pivot = base
            if "pivot" in opt:
                plo, phi = bounds([rig.objs[opt["pivot"]]])
                pivot = (plo + phi) / 2
            if kind == "slide" or opt.get("quadrant"):
                pivot = Vector((QUADRANT_AXIS[0], centre.y, QUADRANT_AXIS[1]))
            deg = math.radians(opt["deg"])
            if kind == "slide":
                samples = {v: {"rotation_quaternion": Quaternion(lateral, deg * v)} for v in (0.0, 0.5, 1.0)}
            else:
                samples = {0.0: {"rotation_quaternion": Quaternion()},
                           1.0: {"rotation_quaternion": Quaternion(lateral, deg)}}
        else:
            raise ValueError(kind)
        ctl = rig.ctl(f"Panel_{name}", pivot)
        if kind in ("button", "pull"):
            # location keys are in the parent's space; this control has no parent until the cockpit root
            pass
        rig.pending.append((ctl, argument, f"Panel_{name}", samples))
        rig.hang(parts, ctl)
        # clickable point: connector box over the part at rest
        con = rig.connector(f"PNT_{name}", centre, (hi - lo) / 2 + Vector((0.003, 0.003, 0.003)))
        if kind == "cover":       # the click box swings up with the guard and frees the switch below
            rig.tops.remove(con)
            rig.attach(con, ctl)
        records.append({"name": f"PNT_{name}", "kind": kind, "arg": argument, "command": command, "rest": rest,
                        "hint": label, "steps": (opt.get("n") if kind == "detent" else None)})
    tilted = {k: v for k, v in report.items() if v > 2}
    print(f"panel controls: {len(report)}, tilted from the default panel normal (deg): {tilted}")
    return records


def write_controls_lua(path, records):
    """Cockpit/Scripts/cockpit_controls.lua: the controls for clickabledata.lua and Systems/Cockpit_Panel.lua."""
    lines = ["-- Generated by Shapes/Sources/build_s64.py (s64_cockpit.py PANEL_CONTROLS); do not edit.",
             "-- Cockpit controls: clickable point, kind (see s64_cockpit.py), cockpit argument, device command,",
             "-- argument at mission start (rest), hint, detent positions.",
             "--   dofile(LockOn_Options.script_path .. \"cockpit_controls.lua\")",
             "cockpit_controls = {"]
    for r in records:
        steps = f", steps = {r['steps']}" if r["steps"] else ""
        hint = r["hint"].replace('"', "'")
        lines.append(f'    {{ name = "{r["name"]}", kind = "{r["kind"]}", arg = {r["arg"]}, command = {r["command"]}, '
                     f'rest = {r["rest"]:g}, hint = "{hint}"{steps} }},')
    lines.append("}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


# ----------------------------------------------------------------------------------------- instruments
# Needles: every OBJ part named needle* turns about the centre of its dial (the nearest face/fond part with the same
# texture), about the dial normal. Argument -1..1 = 360 deg counterclockwise .. 360 deg clockwise as the crew sees it,
# 0 = the pose in the source model; cockpit_gauges.lua lists each needle with that pose as a clock angle (deg
# clockwise from 12 o'clock), and Systems/Instruments.lua turns values into arguments.
# Other moving instrument parts: (parts, kind, dial part, argument, range deg); kinds:
#   card   turns about the dial normal like a needle (compass and RMI cards), -1..1 = +-range
#   roll   attitude ball about the dial normal, -1..1 = +-range;  pitch: about the dial's horizontal axis
#   slip   slip ball swinging about the dial centre, -1..1 = +-range
FIRST_NEEDLE_ARG = 500
INSTRUMENT_PARTS = [
    (["Ball"], "roll", "fond.002", 470, 180),          # pilot attitude indicator: roll, then pitch inside
    (["Ball"], "pitch", "fond.002", 471, 90),
    (["AttitudeBall"], "roll", "face.003", 472, 180),  # copilot attitude indicator
    (["AttitudeBall"], "pitch", "face.003", 473, 90),
    (["face.002"], "card", "face.002", 474, 360),      # standby compass card
    (["face.011"], "card", "face.011", 475, 360),      # pilot RMI card
    (["face.012"], "card", "face.012", 476, 360),      # copilot RMI card
    (["ball"], "slip", "face.033", 477, 30),           # pilot turn indicator ball
    (["ball.001"], "slip", "face.034", 478, 30),       # copilot turn indicator ball
]


def dial_frame(part):
    """(centre, normal toward the crew, up, right) of a dial part: normal = its thinnest axis."""
    p = verts([part])
    centre = Vector((p.min(0) + p.max(0)) / 2)
    _, vecs = np.linalg.eigh(np.cov((p - p.mean(0)).T))
    n = Vector(vecs[:, 0]).normalized()
    toward = Vector((-1, 0, 0)) if abs(n.x) >= max(abs(n.y), abs(n.z)) else Vector((0, 0, 1 if centre.z < -1.7 else -1))
    if n.dot(toward) < 0:
        n = -n
    up = Vector((0, 0, 1)) if abs(n.z) < 0.7 else Vector((1, 0, 0))   # overhead dials: top = forward
    up = (up - n * up.dot(n)).normalized()
    right = up.cross(n)
    return centre, n, up, right


def clockwise(n, deg):
    return Quaternion(n, -math.radians(deg))


def instruments(rig):
    """Needles and other instrument parts; returns the records for cockpit_gauges.lua."""
    def alive(o):
        try:
            return o.name is not None
        except ReferenceError:    # joined into another object by build_s64.py
            return False

    objs = {k: o for k, o in rig.objs.items() if alive(o)}
    faces = {k: o for k, o in objs.items() if k.startswith(("face", "fond", "fae"))}
    mat = {k: (o.material_slots[0].material.name if o.material_slots and o.material_slots[0].material else "")
           for k, o in objs.items()}
    records = []
    needles = sorted(k for k in objs if k.startswith("needle"))
    for index, key in enumerate(needles):
        lo, hi = bounds([rig.objs[key]])
        c = (lo + hi) / 2
        same = [f for f in faces if mat[f] == mat[key]] or list(faces)
        dial = min(same, key=lambda f: ((sum(bounds([faces[f]]), Vector()) / 2) - c).length)
        centre, n, up, right = dial_frame(faces[dial])
        # rest angle: the needle point farthest from the pivot, in the dial plane
        p = verts([rig.objs[key]])
        d = p - np.array(tuple(centre))
        d -= np.outer(d @ np.array(tuple(n)), np.array(tuple(n)))
        tip = Vector(d[np.argmax(np.linalg.norm(d, axis=1))])
        rest = math.degrees(math.atan2(tip.dot(right), tip.dot(up))) % 360
        argument = FIRST_NEEDLE_ARG + index
        ctl = rig.ctl(f"Needle_{clean(key)}", centre)
        rig.pending.append((ctl, argument, f"Needle_{clean(key)}",
                            {v / 4: {"rotation_quaternion": clockwise(n, 90 * v)} for v in range(-4, 5)}))
        rig.hang([key], ctl)
        texture = mat[key].replace("S64_", "").replace("DefaultWhite_", "").replace(".png", "")
        records.append({"name": key, "arg": argument, "rest": round(rest, 1), "dial": texture,
                        "side": "copilot" if centre.y > 0.05 else ("pilot" if centre.y < -0.05 else "centre")})
    parents = {}
    for parts, kind, dial, argument, rng in INSTRUMENT_PARTS:
        centre, n, up, right = dial_frame(rig.objs[dial])
        if kind == "pitch":
            pivot = sum(bounds([rig.objs[parts[0]]]), Vector()) / 2
            axis = right
        elif kind == "roll":
            pivot = sum(bounds([rig.objs[parts[0]]]), Vector()) / 2
            axis = n
            off = pivot - centre
            print(f"{parts[0]} roll pivot - dial centre in the dial plane: right {off.dot(right) * 1000:.1f} mm, "
                  f"up {off.dot(up) * 1000:.1f} mm")
        else:
            pivot, axis = centre, n
        steps = 8 if rng > 90 else 2
        samples = {v / steps: {"rotation_quaternion": clockwise(axis, rng * v / steps)} for v in range(-steps, steps + 1)}
        ctl = rig.ctl(f"Inst_{clean(parts[0])}_{kind}", pivot, parent=parents.get(parts[0]))
        rig.pending.append((ctl, argument, f"Inst_{clean(parts[0])}_{kind}", samples))
        if kind == "roll":
            parents[parts[0]] = ctl          # pitch turns inside roll
        else:
            rig.hang(parts, ctl)
        records.append({"name": parts[0], "arg": argument, "rest": 0, "dial": kind, "side": "", "range": rng})
    return records


def write_gauges_lua(path, records):
    """Cockpit/Scripts/cockpit_gauges.lua: needles and instrument parts for Systems/Instruments.lua."""
    lines = ["-- Generated by Shapes/Sources/build_s64.py (s64_cockpit.py instruments); do not edit.",
             "-- name: OBJ part, arg: cockpit argument, rest: modelled pose as a clock angle (deg clockwise from 12),",
             "-- dial: texture (needles) or kind (card, roll, pitch, slip; range = deg at argument 1), side: seat.",
             "--   dofile(LockOn_Options.script_path .. \"cockpit_gauges.lua\")",
             "cockpit_gauges = {"]
    for r in records:
        extra = f", range = {r['range']}" if "range" in r else ""
        lines.append(f'    ["{r["name"]}{"_" + r["dial"] if r["dial"] in ("roll", "pitch") else ""}"] = '
                     f'{{ arg = {r["arg"]}, rest = {r["rest"]:g}, dial = "{r["dial"]}", side = "{r["side"]}"{extra} }},')
    lines.append("}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def rig_cockpit(collection, objs, control, attach):
    """All cockpit animations. Returns (pending keys, top controls, OBJ keys moved out of the shell, report,
    control records for cockpit_controls.lua)."""
    rig = Rig(collection, objs, control, attach)
    report = {"flight_controls": flight_controls(rig)}
    records = panel_controls(rig)
    report["panel_controls"] = len(records)
    gauges = instruments(rig)
    report["instruments"] = len(gauges)
    return rig.pending, rig.tops, rig.used, report, (records, gauges)
