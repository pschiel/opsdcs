"""Dorsey ramp: a hinged deck with two telescoping wheel boards (reference r057).

Argument 600: 0 = upright and latched; 0.65 = lowered with the boards
retracted; 1 = lowered and extended. Closed geometry is authored in the same
side-elevation coordinates as the trailer. The EDM controls use metres.
"""

import math
import bpy
from mathutils import Vector, Quaternion

ARG = 600
HINGE_P, FLOOR_H, TOP_H = 96, 407, 105
TRAVEL = 140
FLOOR_END = 1128
CABIN_START = 708  # Middle lower amber side marker and start of the carpet.


def map_tread_plate(obj, material, drive_face_only=False):
    mats = obj.data.materials
    if material.name not in mats:
        mats.append(material)
    uv = obj.data.uv_layers.new(name="UVMap")
    inner_x = min(vertex.co.x for vertex in obj.data.vertices)
    for face in obj.data.polygons:
        if not drive_face_only or (face.normal.x < -0.99 and abs(face.center.x - inner_x) < 1e-5):
            face.material_index = mats.find(material.name)
        # A scan tile is one metre square. Box-project the thin ends and
        # edges at the same scale as the broad running surfaces.
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        u, v = (axis + 1) % 3, (axis + 2) % 3
        sign = 1 if face.normal[axis] > 0 else -1
        for i in face.loop_indices:
            co = obj.data.vertices[obj.data.loops[i].vertex_index].co
            uv.data[i].uv = (sign * co[u], co[v])


def build_furniture(g):
    maple = g.mat("FLAG cabin maple", (.56, .39, .255), 0, .56)
    for station in (848, 988):
        g.box("Cabin right wall upright", station-1.5, station+1.5, 123.8, 126,
              106, FLOOR_H, g.dark, .2)

    # D-shaped end cupboards: a flat back against the wall and a rounded
    # face toward the aisle. The trim follows the same curve as the doors.
    for station in (737, 1032):
        arc = [(station + 28*math.cos(i*math.pi/24), -96 + 28*math.sin(i*math.pi/24))
               for i in range(25)]
        outline = [(station-28, -125), (station+28, -125)] + arc
        n = len(outline)
        for name, top, bottom, mat in (
            ("Crown trim", 108, 111, g.dark), ("Tall cupboard", 111, 330, maple),
            ("Cupboard waist trim", 330, 333, g.dark), ("Cupboard base", 333, 403, maple),
            ("Cupboard plinth", 403, FLOOR_H, g.dark)):
            verts = [(p, y, h) for h in (top, bottom) for p, y in outline]
            faces = [list(range(n)), list(range(n, 2*n))]
            faces.extend((i, (i+1)%n, (i+1)%n+n, i+n) for i in range(n))
            g.mesh(name, verts, faces, mat, .18)

    g.box("Workstation base", 765, 1004, -125, -83, 333, 404, maple, .6)
    g.box("Workstation waist trim", 765, 1004, -125, -82.8, 330, 333, g.dark, .2)
    for start, end, top, bottom in ((765, 866, 163, 208), (866, 944, 210, 330),
                                    (944, 1004, 259, 330)):
        g.box("Desk cabinet", start, end, -125, -83, top, bottom, maple, .6)
        g.box("Desk cabinet black cap", start, end, -125, -82.8, top-2, top+.2, g.dark, .25)
    for p, top, bottom in ((814, 166, 207), (905, 216, 328)):
        g.box("Cabinet door joint", p-.22, p+.22, -83.1, -82.85, top, bottom, g.steel)
    g.box("Fold-down desk", 769, 863, -125, -57, 284, 286, maple, .5)
    for p in (771, 861):
        g.rod("Desk stay", (p,-115,251), (p,-59,284), .42, g.alloy)
    g.box("Desktop CRT", 792, 831, -119, -88, 247, 283.8, g.alloy, 2)
    g.box("CRT screen", 795, 828, -88.3, -87.6, 250, 277, g.dark, 1.5)
    g.box("Desktop keyboard", 789, 834, -82, -62, 282, 284, g.alloy, .6)
    for y in (-78, -74, -70):
        g.box("Keyboard key row", 792, 831, y, y+1.5, 281.6, 282.1, g.steel, .15)

    g.box("Instrument cupboard", 1097, 1126, -92, 12, 144, 403, maple, .8)
    panel = g.textured(g.dark, "flag_cabin_panel")
    rack = g.box("Instrument rack", 1095.7, 1097.2, -89, 9, 185, 332, g.dark, .18)
    g.assign(rack, panel, (-89, 9, 185, 332), lambda f, *_: f.normal.x > .99,
             lambda p, y, h: (y, h))
    g.box("Cabin door surround", 1124, 1126, 19, 108, 132, 379, g.dark, 1)
    g.box("Cabin end door", 1123, 1124.2, 20.5, 106.5, 133.5, 377.5, maple, 1)
    g.box("Cabin door window", 1122.3, 1123.2, 49, 78, 162, 194, g.dark, 1)
    g.box("Cabin door handle", 1121, 1123, 28, 40, 260, 262.5, g.alloy, .55)
    for p, h in ((1096, 394), (1110, 381)):
        g.box("Door step", p, 1125, 20, 107, h, h+2, g.steel, .4)


def build_paneling(g, header_inner):
    white = g.mat("FLAG interior ivory", (.79, .77, .72), 0, .66)
    wood = g.mat("FLAG cabin honey wood", (.49, .275, .115), 0, .63)
    trim = g.dark
    g.box("Interior headliner", header_inner, FLOOR_END, -127, 127, 102, 104, white)
    g.box("Forward bulkhead", 1126, FLOOR_END, -127, 127, 104, FLOOR_H, wood)

    # Continue the ceiling rhythm through the cabin, but keep the X frames
    # only in the metal-floored loading bay, as in interior reference r044.
    stations = [99 + i*(CABIN_START-99)/4 for i in range(5)]
    for p in stations + [848, 988, 1124]:
        g.box("Ceiling crossbar", p-1.6, p+1.6, -126, 126, 104, 106.3, trim, .24)
    for side in (-1, 1):
        inner, outer = side*126, side*127
        g.box("Loading bay wall", 93, CABIN_START, inner, outer, 104, FLOOR_H, white)
        g.box("Cabin wall", CABIN_START, FLOOR_END, inner, outer, 104, FLOOR_H, wood)
        g.box("Ceiling edge rail", 98, 1126, side*123.7, inner, 104, 107, trim, .2)
        g.box("Loading bay lower rail", 98, CABIN_START, side*124, inner,
              FLOOR_H-3, FLOOR_H, trim, .2)
        for p in stations:
            g.box("Loading bay upright", p-1.5, p+1.5, side*123.8, inner, 106, FLOOR_H, trim, .2)
        for left, right in zip(stations, stations[1:]):
            for index, (h1, h2) in enumerate(((106, FLOOR_H-2), (FLOOR_H-2, 106))):
                # Constant-width flat straps. Offset their faces at the crossing.
                half = 1.15 * math.hypot(right-left, h2-h1) / abs(h2-h1)
                shape = [(left-half, h1), (left+half, h1), (right+half, h2), (right-half, h2)]
                depth = 125.4 - index*.65
                g.slab("Loading bay diagonal", shape, side*depth, side*(depth+.65), trim, .12)


def build_interior(g):
    body = g.named("Van shell")
    # Cut through the back sheet up to the step in the trailer floor.
    # Leave the outer black sheet down to the closed ramp. Behind the
    # doorway, step up to the ceiling so the cargo bay keeps its headroom.
    header_bottom = TOP_H - 0.15
    # Match the inside return depth to the visible fascia height (100 to
    # header_bottom), measured inward from the rear skin at station 91.
    header_inner = 91 + (header_bottom - 100)
    # Keep only the outer edge low. The black underside inboard of the
    # jamb meets the visible face of the headliner at the same height.
    opening = [(61, header_bottom), (93, header_bottom), (93, 104),
               (header_inner, 104), (header_inner, 102),
               (1128, 102), (1128, 409), (61, 409)]
    g.bool_cut(body, g.slab("Interior opening", opening, -127, 127, g.paint))
    # One open-bottom pocket per side spans both tandem axles. Leave the
    # outer skin intact and stop just below the underside of the cargo floor.
    for side in (-1, 1):
        pocket = g.box("Tandem wheel well cutter", 291, 509, side * 63, side * 129,
                       410.5, 445, g.steel)
        g.bool_cut(body, pocket)
    build_paneling(g, header_inner)
    build_furniture(g)
    hardware = (
        "Rear • closed",
        "Ramp • lock",
        "Lock bar saddle",
        "Rear strap hinge",
        "Ramp lock lever",
        "Ramp lever keeper",
    )
    for part in g.col.objects:
        if part.name.startswith(hardware):
            part["ramp_control"] = "hinge"
    deck = g.box("Ramp drive face", 92, HINGE_P, -126, 126, TOP_H, FLOOR_H, g.steel)
    deck["ramp_control"] = "hinge"
    plate = g.tread_plate()
    # Transition at the middle lower amber side marker, measured from the ramp.
    transition = CABIN_START
    loading_floor = g.box("Cargo floor", HINGE_P, transition, -127, 127, FLOOR_H, 410, plate)
    map_tread_plate(loading_floor, plate)
    carpet = g.textured(g.dark, "flag_cabin_carpet")
    fabric = next(n for n in carpet.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    fabric.inputs["Roughness"].default_value = .95
    fabric.inputs["Metallic"].default_value = 0
    cabin = g.box("Carpeted cabin floor", transition, FLOOR_END, -127, 127, FLOOR_H, 410, g.steel)
    g.assign(cabin, carpet, (0, .45, 0, .45), lambda f, *_: f.normal.z > .99,
             lambda p, y, h: (p*g.k, y*g.k))
    for side, label in ((-1, "L"), (1, "R")):
        # Open the end of the visible deck into a blind pocket. Leave a skin
        # on each face and clearance all around the centered sliding board.
        slot = g.box("Extension pocket cutter " + label, 92.65, 95.35,
                     side * 47.6, side * 116.4, TOP_H - 1, TOP_H + TRAVEL + 6, g.steel)
        g.bool_cut(deck, slot)
        board = g.box(
            "Extension board " + label, 93.24, 94.76, side * 48, side * 116,
            TOP_H + 0.6, TOP_H + TRAVEL + 4, plate
        )
        board["ramp_control"] = "slide"
        map_tread_plate(board, plate)
    map_tread_plate(deck, plate, drive_face_only=True)


def driving_face(group, name, vertices, parent=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], [(0, 2, 3, 1)])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    group.objects.link(obj)
    obj.parent = parent
    obj.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"


def ramp_controls(group, scale, empty):
    pivot = Vector(((HINGE_P - 1323) * scale, 0, (500 - FLOOR_H) * scale))
    hinge = empty("Ramp_hinge")
    hinge.location = pivot
    hinge.rotation_mode = "QUATERNION"
    slide = empty("Board_slide")
    slide.parent = hinge
    # The tips, 1 elevation unit below the driving face, meet ground at zero.
    reach = (FLOOR_H - TOP_H + TRAVEL) * scale
    angle = math.atan2(scale, reach) - math.acos(-pivot.z / math.hypot(reach, scale))
    # Continue the driving plane below ground: the tire meets a slope rather
    # than a solid leading edge. At the hinge the two top faces share a height;
    # a cargo-floor box would put a vertical collision face across the doorway.
    deployed_rotation = Quaternion((0, 1, 0), angle)
    tip_x = (deployed_rotation @ Vector((-scale, 0, reach))).x
    depth = pivot.z + 0.40
    toe_x = tip_x * depth / pivot.z
    contact_length = empty("Ramp_contact_length")
    contact_length.parent = hinge
    driving_face(group, "Ramp_surface", [
        deployed_rotation.inverted() @ Vector((x, side * 126 * scale, z))
        for x, z in ((toe_x, -depth), (0, 0)) for side in (-1, 1)
    ], contact_length)
    driving_face(group, "Cargo_floor", [
        (x, side * 127 * scale, pivot.z)
        for x in (pivot.x, (FLOOR_END - 1323) * scale) for side in (-1, 1)
    ])
    # Separate skins: the liner faces into the bay; the outside skin faces
    # away from it. Leave the doorway and the entire ramp unobstructed.
    for side, label in ((1, "L"), (-1, "R")):
        for width, skin in ((126, "inner"), (131, "outer")):
            heights = (FLOOR_H, 104)
            if (side < 0) != (skin == "outer"):
                heights = heights[::-1]
            driving_face(group, f"Cargo_wall_{label}_{skin}", [
                (x, side * width * scale, (500 - height) * scale)
                for x in (pivot.x, (FLOOR_END - 1323) * scale) for height in heights
            ])
    # With the boards stowed, end the shell at the deck's edge.
    stowed_scale = (FLOOR_H - TOP_H) * scale / math.hypot(toe_x, depth)
    for frame, deployed, displacement in ((100, False, 0), (165, True, 0), (200, True, TRAVEL)):
        hinge.rotation_quaternion = Quaternion((0, 1, 0), angle if deployed else 0)
        hinge.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        slide.location.z = displacement * scale
        slide.keyframe_insert(data_path="location", frame=frame)
        length = 1 if displacement else stowed_scale
        contact_length.scale = (length, 1, length)
        contact_length.keyframe_insert(data_path="scale", frame=frame)
    for obj in (hinge, slide, contact_length):
        action = obj.animation_data.action
        action.name = f"{ARG}_{obj.name}"
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"
    return {"hinge": (hinge, pivot), "slide": (slide, pivot)}


def controls(group, scale, tractor=False):
    def empty(name):
        obj = bpy.data.objects.new(name, None)
        group.objects.link(obj)
        return obj

    parents = {} if tractor else ramp_controls(group, scale, empty)
    # Body pitch and roll share a pivot at the fifth wheel. Cancel the rest
    # offset below these controls so the body and its shells keep model coordinates.
    origin = 1841 if tractor else 1323
    hitch = Vector(((1323-origin)*scale, 0, (500-359)*scale))
    heave, pitch, roll, body = [empty(n) for n in ("Body_heave", "Body_pitch", "Body_roll", "Sprung_body")]
    pitch.parent, roll.parent, body.parent = heave, pitch, roll
    pitch.location, body.location = hitch, -hitch
    for obj in list(group.objects):
        if obj != heave and obj.parent is None:
            obj.parent = body

    def animate(obj, argument, channel, keys):
        for frame, value in keys:
            setattr(obj, channel, value)
            obj.keyframe_insert(data_path=channel, frame=frame)
        action = obj.animation_data.action
        action.name = f"{argument}_{obj.name}"
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"

    # The stowed sole is at elevation 475; deploy to the tire contact plane (500).
    if not tractor:
        legs = empty("Parking_legs")
        legs.parent = body
        parents["legs"] = (legs, Vector())
        animate(legs, 3, "location", [(100, (0, 0, 0)), (200, (0, 0, -25*scale))])
    travel = [(0, -1), (100, 0), (200, 1)]
    animate(heave, 21, "location", [(f, (0, 0, v*0.025)) for f,v in travel])
    animate(pitch, 20, "rotation_euler", [(f, (0, math.radians(v*0.35), 0)) for f,v in travel])
    animate(roll, 22, "rotation_euler", [(f, (math.radians(-v*1.0), 0, 0)) for f,v in travel])
    parents["body"] = (body, Vector())
    parents["unsprung"] = (empty("Running_gear"), Vector())
    radius = (57 if tractor else 39)*scale
    for axle in ((1261, 1385, 1841) if tractor else (340, 460)):
        steering = tractor and axle == 1841
        for side in ((-1, 1) if steering else (0,)):
            key = f"wheel_{axle}_{side}"
            center = Vector(((axle-origin)*scale, side*110*scale, radius))
            wheel = empty(key)
            if steering:
                knuckle = empty(f"Steer_{side}")
                knuckle.location = center
                animate(knuckle, 9, "rotation_euler", [(f, (0, 0, math.radians(v*32))) for f,v in travel])
                wheel.parent = knuckle
            else:
                wheel.location = center
            wheel.rotation_mode = "QUATERNION"
            animate(wheel, 8, "rotation_quaternion", [
                (100+25*i, Quaternion((0, 1, 0), i*math.pi/2)) for i in range(5)
            ])
            parents[key] = (wheel, center)
    if tractor:
        # Sweep in the tilted windshield plane, around each arm's mounting point.
        axis = Vector((55, 0, 19.6)).normalized()
        for side in (-1, 1):
            key = f"wiper_{side}"
            wiper = empty(key)
            center = Vector(((1763-origin)*scale, side*13*scale, (500-292)*scale))
            wiper.parent, wiper.location = body, center
            wiper.rotation_mode = "QUATERNION"
            animate(wiper, 40, "rotation_quaternion", [
                (f, Quaternion(axis, math.radians(side*angle))) for f,angle in ((100, 0), (150, 73), (200, 0))
            ])
            parents[key] = (wiper, center)
    return parents
