"""Procedural GMC and Dorsey geometry. Profile coordinates are measured on the reference elevation;
12.192 metres corresponds to 1321 image units. Each vehicle has its own local origin.
"""

import math
from math import cos, sin, pi
import bpy, bmesh
from mathutils import Vector, Matrix

k = 12.192 / 1321


def xyz(p, y, h):
    return Vector(((1909 - p) * k, y * k, (500 - h) * k))


def mat(name, rgb, m, r):
    a = bpy.data.materials.new(name)
    a.diffuse_color = (*rgb, 1)
    a.use_nodes = True
    bs = next(n for n in a.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for key, v in [("Base Color", (*rgb, 1)), ("Roughness", r), ("Metallic", m)]:
        bs.inputs[key].default_value = v
    return a


def materials():
    global paint, gold, chrome, alloy, tire, steel, dark, glass, lens, amber, red
    paint = mat("01 | Onyx • coach enamel", (0.014, 0.017, 0.021), 0.44, 0.24)
    gold = mat("02 | Champagne • coach line", (0.68, 0.46, 0.19), 0.54, 0.33)
    chrome = mat("03 | Brightwork • polished nickel", (0.73, 0.77, 0.8), 0.9, 0.2)
    alloy = mat("04 | Brushed aluminum", (0.39, 0.425, 0.45), 0.8, 0.34)
    tire = mat("05 | Graphite rubber", (0.024, 0.024, 0.026), 0, 0.76)
    steel = mat("06 | Chassis • satin graphite", (0.045, 0.048, 0.052), 0.65, 0.43)
    dark = mat("07 | Gasket & grille shadow", (0.008, 0.009, 0.012), 0.12, 0.54)
    glass = mat("08 | Smoked blue glazing", (0.035, 0.068, 0.096), 0.42, 0.12)
    lens = mat("09 | Headlamp glass", (0.68, 0.77, 0.82), 0.24, 0.16)
    amber = mat("10 | Amber lens", (0.8, 0.19, 0.018), 0.18, 0.23)
    red = mat("11 | Ruby lens", (0.50, 0.012, 0.014), 0.16, 0.22)
    global amber_marker, red_marker
    amber_marker = textured(amber, "flag_amber_lens")
    red_marker = textured(red, "flag_stop_lens")
    global wheel_enamel
    wheel_enamel = mat("12 | Black wheel enamel", (0.008, 0.008, 0.009), 0.14, 0.39)
    global road_rubber
    road_rubber = tire.copy()
    road_rubber.name = "flag_road_tire"
    nodes = road_rubber.node_tree.nodes
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(folder / "Shapes/Textures/flag_road_tire.dds"))
    road_rubber.node_tree.links.new(image.outputs["Color"],
                                    next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    nodes = tire.node_tree.nodes
    links = tire.node_tree.links
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 180
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.16
    bump.inputs["Distance"].default_value = 0.0009
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs[0], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Normal"])


def mesh(name, verts, faces, m, bev=0, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([xyz(*v) - origin for v in verts], [], faces)
    data.update()
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    col.objects.link(obj)
    obj.parent = root
    data.materials.append(m)
    if smooth:
        for f in data.polygons:
            f.use_smooth = True
    if bev:
        mod = obj.modifiers.new("Radiused edges", "BEVEL")
        mod.width = bev * k
        mod.segments = 3
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def slab(n, poly, y1, y2, m, b=0):
    l = len(poly)
    return mesh(
        n,
        [(p, y, h) for y in (y1, y2) for p, h in poly],
        [list(range(l)), list(range(l, l * 2))]
        + [(i, (i + 1) % l, (i + 1) % l + l, i + l) for i in range(l)],
        m,
        b,
    )


def box(n, p1, p2, y1, y2, h1, h2, m, b=0):
    return slab(n, [(p1, h1), (p2, h1), (p2, h2), (p1, h2)], y1, y2, m, b)


def rod(n, a, b, r, m, N=16, r2=None):
    a = Vector(a)
    b = Vector(b)
    v = (b - a).normalized()
    u = v.cross(Vector((0, 0, 1)) if abs(v.z) < 0.9 else Vector((1, 0, 0))).normalized()
    w = v.cross(u)
    vs = [
        c + (u * cos(i * 2 * pi / N) + w * sin(i * 2 * pi / N)) * rad
        for c, rad in [(a, r), (b, r if r2 is None else r2)]
        for i in range(N)
    ]
    return mesh(
        n,
        vs,
        [list(range(N)), list(range(N, 2 * N))]
        + [(i, (i + 1) % N, (i + 1) % N + N, i + N) for i in range(N)],
        m,
    )


def marker_lens(name, mount, across, up, outward, width, height, depth, material, circular=False):
    """Flat mounting plane and a shallow rounded lens, in elevation coordinates."""
    origin_point = Vector(mount)
    across, up, outward = map(Vector, (across, up, outward))
    verts, uvs, faces = [], [], []
    for angle in (0, pi/8, pi/4, 3*pi/8, pi/2):
        inset = depth*.55*(1-cos(angle))
        w, h = width/2-inset, height/2-inset
        outline = []
        if circular:
            outline = [(w*cos(i*pi/16), h*sin(i*pi/16)) for i in range(32)]
        else:
            radius = .32*min(width, height)-inset
            for corner, (sx, sy) in enumerate(((1,1), (-1,1), (-1,-1), (1,-1))):
                for j in range(6):
                    a = (corner+j/5)*pi/2
                    outline.append((sx*(w-radius)+radius*cos(a), sy*(h-radius)+radius*sin(a)))
        start = len(verts)
        count = len(outline)
        for x, y in outline:
            verts.append(origin_point + across*x + up*y + outward*(.8*depth*sin(angle)))
            uvs.append((.5+x/width, .5+y/height))
        if start:
            for i in range(count):
                j = (i+1)%count
                faces.append((start-count+i, start-count+j, start+j, start+i))
    # Crown the exposed face without rounding the mounting face away from the panel.
    for fraction, rise in ((.67, .93), (.30, 1.0)):
        start = len(verts)
        for i, (x, y) in enumerate(outline):
            x, y = fraction*x, fraction*y
            verts.append(origin_point + across*x + up*y + outward*(rise*depth))
            uvs.append((.5+x/width, .5+y/height))
            j = (i+1)%count
            faces.append((start-count+i, start-count+j, start+j, start+i))
    faces.extend((tuple(reversed(range(count))), tuple(range(start, start+count))))
    obj = mesh(name, verts, faces, material, smooth=True)
    uv = obj.data.uv_layers.new(name="UVMap")
    for polygon in obj.data.polygons:
        if len(polygon.vertices) == count:
            polygon.use_smooth = False
        for i in polygon.loop_indices:
            uv.data[i].uv = uvs[obj.data.loops[i].vertex_index]


def pipe(n, pts, r, m):
    for a, b in zip(pts, pts[1:]):
        rod(n, a, b, r, m)


def spin(n, p, h, s, profile, m, N=64):
    vs = [
        (p + r * cos(i * 2 * pi / N), s * y, h + r * sin(i * 2 * pi / N))
        for y, r in profile
        for i in range(N)
    ]
    return mesh(
        n,
        vs,
        [
            (
                j * N + i,
                j * N + (i + 1) % N,
                ((j + 1) % len(profile)) * N + (i + 1) % N,
                ((j + 1) % len(profile)) * N + i,
            )
            for j in range(len(profile))
            for i in range(N)
        ],
        m,
        0,
        True,
    )


def road_tire(p, h, side, radius, out):
    repeats = 41
    verts, faces, smooth_faces = [], [], []

    profile = []
    def ring(axial, measured_radius, phase, fine=True):
        indices = []
        # Fit the measured rubber section between the existing bead seat and crown.
        radial = radius * (.565 + .435 * (measured_radius - 27.25) / (52.13 - 27.25))
        y = side * (out - 13.5 + axial * 13.5 / 17.73)
        for i in range(repeats):
            for offset in ((0, .736) if fine else (0,)):
                angle = 2*pi*(i + phase + offset)/repeats
                indices.append(len(verts))
                profile.append((angle, axial, measured_radius))
                verts.append((p + radial*cos(angle), y, h + radial*sin(angle)))
        return indices

    def face(indices, smooth=False):
        if smooth:
            smooth_faces.append(len(faces))
        faces.append(indices)

    # Axial position, groove floor radius, block radius and pitch offset.
    rows = [(-14.9,45.55,45.72,.52), (-12,48.45,50.23,.50), (-6.1,50.22,51.69,.43),
            (-4.2,50.7,51.99,.53), (0,50.9,52.13,.36), (4.2,50.7,51.99,.53),
            (6.1,50.22,51.69,.43), (12,48.45,50.23,.50), (14.9,45.55,45.72,.52)]
    base = [ring(z, b, q) for z, b, t, q in rows]
    top = [ring(z, t, q) for z, b, t, q in rows]
    for j in range(len(rows)-1):
        for i in range(2*repeats):
            k = (i+1) % (2*repeats)
            raised = j not in (2, 5) and i % 2 == 0
            surface = top if raised else base
            face((surface[j][i], surface[j][k], surface[j+1][k], surface[j+1][i]), raised)
            if raised:
                for n in (i, k):
                    face((base[j][n], top[j][n], top[j+1][n], base[j+1][n]))
                for m in (j, j+1):
                    if m in (0, 2, 3, 5, 6, 8):
                        face((base[m][i], base[m][k], top[m][k], top[m][i]))

    first_sidewall = len(faces)
    beads = []
    for sign, shoulder in ((-1, base[0]), (1, base[-1])):
        prev = shoulder
        for z, radial in [(16.6,42.88), (17.73,38.22), (17,33.14),
                          (15.6,29.17), (14.9,27.47), (14.8,27.25)]:
            row = ring(sign*z, radial, .52, fine=False)
            for i in range(repeats):
                k = (i+1) % repeats
                if prev is shoulder:
                    face((prev[2*i], prev[2*i+1], row[i]), True)
                    face((prev[2*i+1], prev[2*k], row[k], row[i]), True)
                else:
                    face((prev[i], prev[k], row[k], row[i]), True)
            prev = row
        beads.append(prev)
    for i in range(repeats):
        k = (i+1) % repeats
        face((beads[0][i], beads[0][k], beads[1][k], beads[1][i]))
    first_bead = len(faces) - repeats
    obj = mesh("Road tire", verts, faces, road_rubber)
    uv = obj.data.uv_layers.new(name="UVMap")
    for poly in obj.data.polygons:
        corners = [(i, *profile[obj.data.loops[i].vertex_index]) for i in poly.loop_indices]
        if first_sidewall <= poly.index < first_bead:
            for i, angle, axial, radial in corners:
                # The lower-left circular atlas island is the outside sidewall.
                theta = angle if axial > 0 else -angle
                uv.data[i].uv = (.1655 + .00346*radial*cos(theta), .166 + .00346*radial*sin(theta))
            continue
        # Map each tread face into a rubber block island. Project along its
        # dominant normal so even the groove walls have a tangent basis.
        local = [Vector((math.remainder(a-corners[0][1], 2*pi)*52.13, z, rad))
                 for _, a, z, rad in corners]
        normal = (local[1]-local[0]).cross(local[2]-local[0])
        axes = sorted(range(3), key=lambda axis: abs(normal[axis]))[:2]
        u_axis, v_axis = sorted(axes)
        center = sum(local, Vector()) / len(local)
        # The center block spans about .017 x .026 UV. Avoid its gutter.
        scale = .00055 if poly.index >= first_bead else .0018
        for (i, *_), point in zip(corners, local):
            delta = point-center
            uv.data[i].uv = (.402 + scale*delta[u_axis], .743 + scale*delta[v_axis])
    for index in smooth_faces:
        obj.data.polygons[index].use_smooth = True


def steer_rim(p, h, s, r, width):
    # The silver steer disc crowns outward to a flat lug circle. Leave a
    # return on the back of the disc so the pierced vents have visible walls.
    section = [(-24, .575), (-2.5, .575), (-1.9, .569), (-1.8, .557),
               (-2.2, .548), (-3.4, .54), (-3.9, .529), (-4, .514),
               (-3.6, .491), (-2.6, .46), (-1, .419), (1.3, .366),
               (2.1, .338), (2.4, .314), (2.4, .213), (2.2, .202),
               (1.7, .199), (.9, .199), (.9, .315), (.3, .348),
               (-2.4, .413), (-4.2, .465), (-5.3, .505), (-6, .54), (-24, .54)]
    disc = spin("Rolled rim • steer", p, h, s, [(width+d, r*f) for d, f in section], alloy, 100)
    for i in range(10):
        angle = 2*pi*i/10
        x, z = p + r*.465*cos(angle), h + r*.465*sin(angle)
        cutter = rod("Steer vent cutter", (x, s*(width-8), z), (x, s*(width+2), z),
                     r*.049, alloy, 32)
        bool_cut(disc, cutter)

        angle += pi/10
        x, z = p + r*.266*cos(angle), h + r*.266*sin(angle)
        rod("Lug nut • steer seat", (x, s*(width+2.35), z), (x, s*(width+2.85), z),
            r*.039, alloy, 24)
        nut = rod("Lug nut • steer", (x, s*(width+2.8), z), (x, s*(width+4.4), z),
                  r*.031, chrome, 6)
        bevel(nut, .21)
    flange = rod("Bearing cap • steer flange", (p, s*(width-15.5), h),
                 (p, s*(width+1.6), h), r*.207, steel, 64)
    bevel(flange, .45)
    cap = rod("Bearing cap • steer", (p, s*(width+1.5), h), (p, s*(width+5), h),
              r*.144, wheel_enamel, 64, r*.114)
    bevel(cap, 1)


def wheel(p, h, s, r, width, dual, enamel):
    for out in ((width, width - 29) if dual else (width,)):
        road_tire(p, h, s, r, out)
    if not dual:
        steer_rim(p, h, s, r, width)
        return

    # Rolled lip and barrel, then a short shoulder onto the stamped disc.
    # The long wall runs nearly parallel to the axle.
    rim = [(25, .575), (2.5, .575), (1.9, .57), (1.9, .557),
           (2.3, .547), (3.2, .543), (3.8, .53), (4.4, .525),
           (10.8, .522), (11.4, .519), (12, .502), (12.2, .481),
           (12.2, .471), (12.5, .459), (13.8, .435), (14, .425),
           (14, .09), (15.5, .09), (15.5, .44), (16, .51), (25, .52)]
    disc = spin("Rolled rim", p, h, s, [(width-d, r*f) for d, f in rim], enamel)
    for i in range(5):
        angle = 2*pi*(i + .5)/5
        x, z = p + r*.365*cos(angle), h + r*.365*sin(angle)
        cutter = rod("Wheel hand hole cutter", (x, s*(width-17), z),
                     (x, s*(width-12), z), r*.063, enamel, 32)
        bool_cut(disc, cutter)

    hub = rod("Bearing cap", (p, s*(width-14.2), h),
              (p, s*(width-9), h), r*.165, enamel, 64, r*.135)
    bevel(hub, 1.6)
    for i in range(10):
        angle = 2*pi*i/10
        x, z = p + r*.23*cos(angle), h + r*.23*sin(angle)
        nut = rod("Lug nut", (x, s*(width-14.1), z),
                  (x, s*(width-12.65), z), r*.032, enamel, 6)
        bevel(nut, .19)


def mud_flap(name, p, side, mount, inner, outer, top, bottom):
    # A thin rubber sheet hangs just below the rail, with daylight between tabs.
    box(name + " rubber", p, p + 1, side*inner, side*outer, top, bottom, tire, .23)
    box(name + " hanger", p, p + 2.2, side*mount, side*(outer + .6),
        top - 3.2, top - 1.2, dark, .35)
    for i in range(4):
        y = inner + 2.3 + i*(outer-inner-4.6)/3
        box(name + " clamp tab", p - .5, p + .2, side*(y-1), side*(y+1),
            top - 2.9, top + 2.8, dark, .25)
        rod(name + " fastener", (p-.78, side*y, top+1.6), (p-.48, side*y, top+1.6),
            .6, steel, 12)


def axle(p, r, dual, width):
    h = 500 - r
    end = width - 15
    rod("Axle tube", (p, -end, h), (p, end, h), r * 0.18, steel)
    for s in (-1, 1):
        box("Leaf spring pack", p - 40, p + 40, s * 44, s * 52, h - 14, h - 8, steel, 2)
        box("Suspension hanger", p - 12, p + 12, s * 44, s * 52, h - 30, h - 11, steel, 1)
        wheel(p, h, s, r, width, dual, wheel_enamel)


def label(n, text, pos, right, up, size, m):
    cu = bpy.data.curves.new(n, "FONT")
    cu.body = text
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.size = size * k
    cu.extrude = 0.00045
    cu.materials.append(m)
    ob = bpy.data.objects.new(n, cu)
    col.objects.link(ob)
    ob.parent = root
    ob.location = xyz(*pos) - origin
    a, b = Vector(right), Vector(up)
    ob.rotation_euler = Matrix((a, b, a.cross(b))).transposed().to_euler()


def coords(o, v):
    a = o.matrix_world @ v + shift
    return (1909 - a.x / k, a.y / k, 500 - a.z / k)


def remove(prefix, side=0):
    for o in list(col.objects):
        if o.name.startswith(prefix) and (not side or coords(o, Vector((0, 0, 0)))[1] * side > 0):
            bpy.data.objects.remove(o, do_unlink=True)


def named(prefix):
    return next(o for o in col.objects if o.name.startswith(prefix))


def textured(m, name):
    m = m.copy()
    m.name = name
    stem = {"flag_tractor_livery": "flag_cab_coachwork", "flag_van_livery": "flag_van_coachwork",
            "flag_dorsey_front_livery": "flag_dorsey_front"}.get(
        name, name
    )
    directory = folder / ("Livery" if stem != name else "Shapes/Textures")
    img = bpy.data.images.load(str(directory / (stem + ".png")), check_existing=True)
    nd = m.node_tree.nodes
    im = nd.new("ShaderNodeTexImage")
    im.image = img
    m.node_tree.links.new(
        im.outputs["Color"], next(n for n in nd if n.type == "BSDF_PRINCIPLED").inputs["Base Color"]
    )
    nd.active = im
    return m


def assign(o, mat, bounds, test, mapper=None):
    bpy.context.view_layer.update()
    uv = o.data.uv_layers.active or o.data.uv_layers.new(name="UVMap")
    mats = o.data.materials
    if mat.name not in mats:
        mats.append(mat)
    a, b, c, d = bounds
    for f in o.data.polygons:
        p, y, h = coords(o, f.center)
        if not test(f, p, y, h):
            continue
        f.material_index = mats.find(mat.name)
        for i in f.loop_indices:
            p, y, h = coords(o, o.data.vertices[o.data.loops[i].vertex_index].co)
            if mapper:
                p, h = mapper(p, y, h)
            uv.data[i].uv = ((p - a) / (b - a), 1 - (h - c) / (d - c))


def cut_at(o, axis, value):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    point = o.matrix_world.inverted() @ (xyz(value, 0, 0) - shift if axis == 0 else xyz(0, 0, value) - shift)
    norm = Vector((1, 0, 0) if axis == 0 else (0, 0, 1))
    bmesh.ops.bisect_plane(
        bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), dist=1e-7, plane_co=point, plane_no=norm
    )
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()


def rings(name, sections, mat, b=0):
    n = len(sections[0])
    v = sum(sections, [])
    f = [tuple(range(n)), tuple(range(len(v) - n, len(v)))]
    for start in range(0, len(v) - n, n):
        f += [(start + i, start + (i + 1) % n, start + n + (i + 1) % n, start + n + i) for i in range(n)]
    return mesh(name, v, f, mat, b)


def bool_cut(o, cutter):
    bpy.context.view_layer.update()
    m = o.modifiers.new("Socket cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cutter
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def bevel(o, b):
    m = o.modifiers.new("Rolled edge", "BEVEL")
    m.width = b * k
    m.segments = 4
    o.modifiers.new("Face normals", "WEIGHTED_NORMAL")


def top_profile(p, w, top, bottom, r):
    path = [(p, -w, bottom)]
    for j in range(13):
        a = pi + pi / 2 * j / 12
        path.append((p, -w + r + r * cos(a), top + r + r * sin(a)))
    for j in range(13):
        a = 1.5 * pi + pi / 2 * j / 12
        path.append((p, w - r + r * cos(a), top + r + r * sin(a)))
    return path + [(p, w, bottom)]


def width(p):
    return 121 - max(0, p - 1555) * 19 / 65


def smooth_barrel(obj):
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return obj


def tank_ends(side):
    # Driver's side in r046: the rear end extends under the sleeper.
    return (1615, 1740) if side < 0 else (1646, 1753)


def exhaust_guard():
    # r038: four unpierced half-bands separate three fields of horizontal slots.
    bands = [(248,256), (286,292), (367,373), (382,390)]
    for top, bottom, rows in ((256,286,11), (292,367,28), (373,382,3)):
        for i in range(1, rows):
            h = top + (bottom-top)*i/rows
            bands.append((h-.24, h+.24))
    heights = sorted({h for band in bands for h in band})
    verts, faces = [], []
    columns = 48
    for h in heights:
        for i in range(columns+1):
            a = pi*i/columns
            verts.append((1629+12.6*cos(a), 109+12.6*sin(a), h))
    for row, (top, bottom) in enumerate(zip(heights, heights[1:])):
        solid = any(a <= top and bottom <= b for a,b in bands)
        for i in range(columns):
            if solid or i in (0, 9, 19, 28, 38, 47):
                j = row*(columns+1)+i
                faces.append((j,j+1,j+columns+2,j+columns+1))
    guard = mesh("Outboard exhaust grille", verts, faces, bright, smooth=True)
    sheet = guard.modifiers.new("Pressed sheet thickness", "SOLIDIFY")
    sheet.thickness = .28*k
    for h in (252,289,370,386):
        rod("Shield stand-off", (1629,115,h), (1629,121.6,h), 1.15, steel)


def tractor_chassis():
    global bright, window
    bright = mat("GMC plated chrome", (.83, .85, .87), .99, .105)
    tread = tread_plate()
    window = glass.copy()
    window.name = "GMC cab glazing"
    for s in (-1, 1):
        box("Chassis rail", 1195, 1904, s * 40, s * 51, 388, 416, steel, 1)
    for p in (1230, 1350, 1460, 1580, 1740, 1870):
        box("Frame crossmember", p, p + 7, -45, 45, 391, 411, steel)
    for p in (1261, 1385, 1841):
        axle(p, 57, p != 1841, 124)
    box("Fifth-wheel riser", 1274, 1374, -43, 43, 374, 391, steel, 2)
    for s in (-1, 1):
        box("Fifth-wheel pivot shoe", 1308, 1338, s*21, s*32, 365, 375, steel, 2)
    # One horseshoe plate, swept from the left entry horn around the pin
    # seat to the right horn. Dip the tips, retaining the hitch bearing height.
    sections = []
    for i in range(97):
        angle = math.radians(-152 + 304*i/96)
        c, t = cos(angle), sin(angle)
        dip = 6 * max(0, -c)**3
        outer = (1323 + 53*c, 52*t)
        inner = (1323 + 5.2*c, 5.2*t)
        sections.append([(outer[0], outer[1], 359+dip), (*inner,359),
                         (*inner,366), (outer[0], outer[1], 366+dip)])
    saddle = rings("Fifth-wheel slotted plate", sections, wheel_enamel, .85)
    for face in saddle.data.polygons:
        if abs(face.normal.z) < .3:
            face.use_smooth = True
    box("Radiator core", 1908, 1910, -70, 70, 308, 398, dark, 1)
    for j in range(30):
        box("Radiator horizontal fin", 1910, 1911, -70, 70, 309 + j * 3, 309.8 + j * 3, bright)
    for j in range(9):
        box("Grille upright", 1911, 1912, -68 + j * 17, -66.8 + j * 17, 308, 398, bright, 0.3)
    for s in (-1, 1):
        slab(
            "Swept front wing",
            [
                (1767, 405),
                (1775, 382),
                (1788, 367),
                (1804, 359),
                (1822, 355),
                (1873, 355),
                (1905, 357),
                (1905, 399),
                (1895, 393),
                (1881, 381),
                (1862, 370),
                (1842, 366),
                (1820, 367),
                (1800, 374),
                (1784, 389),
                (1768, 421),
                (1764, 421),
            ],
            s * 72,
            s * 132,
            paint,
            3,
        )
        box("Wing signal housing", 1888, 1895, s*99, s*111, 344, 357, bright, .8)
        marker_lens("Turn repeater", (1895,s*105,350), (0,s,0), (0,0,-1),
                    (1,0,0), 11.6, 11.5, 1.4, amber_marker)
        marker_lens("Wing signal side lens", (1891.5,s*111,350), (1,0,0), (0,0,-1),
                    (0,s,0), 6.5, 11.5, .8, amber_marker)
        rear, front = tank_ends(s)
        tank = smooth_barrel(rod("Diesel tank • spun aluminum", (rear, s*92, 425),
                                (front, s*92, 425), 29, alloy, 80))
        bevel(tank, 1.4)
        for p in (rear+8, (rear+front)//2, front-8):
            smooth_barrel(rod("Tank strap", (p, s*92, 425), (p+2, s*92, 425), 29.45, chrome, 80))
        if s < 0:
            box("Cab entry lower box step", front, 1766, s*69, s*125, 434, 452, wheel_enamel, 1)
            box("Cab entry upper box step", front, 1764, s*69, s*111, 396, 434, wheel_enamel, 1)
        # Narrow treads span the two end straps. Only their gussets reach
        # into the cylinder; the lower tread sits outside the tank shoulder.
        box("Upper tank step • alloy tread", rear+5, front-3, s*105, s*122, 395, 398, tread, .65)
        box("Running board", rear+5, front-3, s*117, s*133, 443, 446, tread, .65)
        for p in (rear+9, front-7):
            for name, profile in (
                ("Upper step gusset", [(103,397.8), (121,397.8), (110,407)]),
                ("Lower step gusset", [(115,443.2), (132,443.2), (117,435)]),
            ):
                rings(name, [[(q,s*y,h) for y,h in profile] for q in (p-1,p+1)], alloy, .18)
    slab(
        "Cab • raked front",
        [(1644, 392), (1644, 235), (1651, 226), (1729, 226), (1740, 233), (1762, 295), (1762, 392)],
        -100,
        100,
        paint,
        4,
    )
    box("Sleeper vestibule", 1616, 1648, -88, 88, 260, 391, paint, 2)
    for s in (-1, 1):
        slab(
            "Door • pressed perimeter",
            [(1651, 385), (1651, 244), (1659, 235), (1726, 235), (1752, 299), (1752, 382)],
            s * 99,
            s * 101,
            steel,
            1.4,
        )
        slab(
            "Door • enamel skin",
            [(1653, 382), (1653, 245), (1660, 237), (1725, 237), (1750, 299), (1750, 380)],
            s * 101,
            s * 102,
            paint,
            1,
        )
        slab(
            "Side window",
            [(1658, 298), (1658, 249), (1663, 241), (1721, 241), (1742, 298)],
            s * 102,
            s * 103,
            window,
            1,
        )
        pipe("Vent window divider", [(1711, s * 104, 241), (1728, s * 104, 298)], 1, chrome)
        box("Door latch", 1659, 1670, s * 102, s * 104, 313, 317, chrome, 0.6)
        smooth_barrel(rod("Stack • muffler", (1629, s*109, 390), (1629, s*109, 248), 7.6, alloy, 64))
        smooth_barrel(rod("Exhaust • chrome riser", (1629, s * 109, 250), (1629, s * 109, 141), 6, bright, 64))
        smooth_barrel(rod("Exhaust outlet", (1629, s * 109, 140.8), (1629, s * 109, 140.6), 4.8, dark, 64))
        # Sweep one tube from the muffler into the frame. The straight runs
        # share their end rings and tangents with the quarter-circle bend.
        path = [(109, 387, 0)]
        for j in range(25):
            angle = j*pi/48
            path.append((97 + 12*cos(angle), 396 + 12*sin(angle), angle))
        path.append((45, 408, pi/2))
        sections = []
        for y, h, angle in path:
            section = []
            for i in range(64):
                phase = i*2*pi/64
                radial = 6*sin(phase)
                section.append((1629 + 6*cos(phase), s*(y + radial*cos(angle)),
                                h + radial*sin(angle)))
            sections.append(section)
        smooth_barrel(rings("Stack lower elbow", sections, bright))
        for h in (249, 299):
            pipe(
                "West Coast mirror stay",
                [(1715, s * 101, h), (1714, s * 127, h), (1707, s * 141, h)],
                1.4,
                chrome,
            )
        box("Mirror • chrome housing", 1703, 1710, s * 138, s * 149, 247, 299, bright, 2)
        box("Mirror glass", 1702.8, 1703.4, s * 139, s * 148, 249, 297, bright, 1)
        box("Sleeper lower locker", 1483, 1550, s * 121, s * 122, 313, 386, steel, 1.4)
        box("Locker enamel panel", 1485, 1548, s * 122, s * 122.4, 315, 384, paint)
        box("Locker catch", 1489, 1493, s * 122, s * 124, 347, 357, chrome, 0.6)
        # Windshield follows slope between hood cowl and cab roof.
        ys = [s * 2, s * 94]
        mesh(
            "Windshield • split laminated glass",
            [
                (p, y, h)
                for p, h, y in [
                    (1741, 237, ys[0]),
                    (1741, 237, ys[1]),
                    (1760.6, 292, ys[1]),
                    (1760.6, 292, ys[0]),
                ]
            ],
            [(0, 1, 2, 3) if s == 1 else (3, 2, 1, 0)],
            window,
        )
        pipe("Windshield wiper", [(1761, s * 13, 292), (1753, s * 39, 269), (1750, s * 47, 260)], 0.95, dark)
    for y in (-83, -14, 0, 14, 83):
        marker_lens("Cab clearance bezel", (1724, y, 226.1), (1,0,0), (0,1,0),
                    (0,0,-1), 10, 10, 1.65, bright, circular=True)
        marker_lens("Cab clearance lamp", (1724, y, 224.85), (1,0,0), (0,1,0),
                    (0,0,-1), 8.6, 8.6, 3.2, amber_marker, circular=True)
    for ob in root.children:
        if ob.name.startswith("Windshield • split"):
            ob.location.x -= k * 1.25
        if ob.name.startswith("Windshield wiper"):
            ob.location.x -= k * 2
    # Passenger-side air cleaner in r031/r038, above the forward tank step.
    cleaner_p = 1784
    def cleaner_section(name, bottom, top, radius, top_radius, material):
        return smooth_barrel(rod(name, (cleaner_p,96,bottom), (cleaner_p,96,top),
                                 radius, material, 64, top_radius))

    cleaner_section("Air cleaner bowl", 349, 346, 13.4, 16, bright)
    cleaner_section("Air cleaner canister", 346, 302, 16, 16, bright)
    for h in (344, 339, 307):
        cleaner_section("Air cleaner clamp band", h, h-1.6, 16.4, 16.4, bright)
    cleaner_section("Air cleaner shoulder", 302, 300, 16, 11, bright)
    cleaner_section("Air cleaner neck", 300, 296, 10.6, 10.6, bright)
    cleaner_section("Air cleaner cap underside", 296, 294, 12, 16.2, dark)
    cleaner_section("Air cleaner cap", 294, 291, 16.2, 16, dark)
    cleaner_section("Air cleaner cap crown", 291, 288.8, 16, 10.8, dark)
    # In plan view the neck, ferrule and boot share one straight diagonal.
    angle = math.radians(45)
    profile = [(10, 7), (23, 7), (23.4, 7.55), (24.6, 7.55), (25, 7.35), (50, 7.35)]
    boot_start = len(profile)-2
    sections = []
    for distance, radius in profile:
        p = cleaner_p + distance*cos(angle)
        y = 96 - distance*sin(angle)
        section = []
        for i in range(64):
            phase = i*2*pi/64
            offset = radius*cos(phase)
            section.append((p + offset*sin(angle), y + offset*cos(angle),
                            320 + radius*sin(phase)))
        sections.append(section)
    outlet = smooth_barrel(rings("Air intake outlet and boot", sections, bright))
    outlet.data.materials.append(dark)
    for face in outlet.data.polygons:
        if min(face.vertices) >= 64*boot_start:
            face.material_index = 1
    for h in (306, 340):
        box("Air cleaner mounting lug", cleaner_p-3, cleaner_p+3, 73, 82, h, h+2, steel, .4)
    for s in (-1, 1):
        label(
            "Hood series emblem", "G E N E R A L", (1813, s * 74.5, 315), (-s, 0, 0), (0, 0, 1), 4.6, chrome
        )
        pipe(
            "Windshield weatherstrip",
            [
                (1742.1, s * 2, 237),
                (1742.1, s * 94, 237),
                (1761.7, s * 94, 292),
                (1761.7, s * 2, 292),
                (1742.1, s * 2, 237),
            ],
            1.35,
            dark,
        )
        rear, front = tank_ends(s)
        for p in (rear+6, front-4):
            box("Tank hanger", p, p+10, s * 43, s * 98, 403, 413, steel, 1)
        for p in (1261, 1385, 1841):
            box("Axle seat", p - 8, p + 8, s * 42, s * 53, 415, 437, steel, 0.8)
        if s > 0:
            exhaust_guard()
        # Front fender crest, roof horns and air horns' bell openings.
        box("Horn pedestal", 1667, 1682, s * 77, s * 84, 221, 227, bright, 1)
        smooth_barrel(rod("Roof air horn", (1667, s * 80, 222), (1703, s * 80, 220),
                          1.9, bright, 64, 4.7))
        smooth_barrel(rod("Horn throat", (1703, s * 80, 220), (1703.2, s * 80, 220),
                          3.7, dark, 64))
        box("Catwalk support", 1422, 1480, s * 36, s * 46, 383, 390, steel)
    box("Catwalk • tread plate", 1420, 1480, -73, 73, 380, 384, tread, 1)
    # Open the body behind the transparent panes. The two cuts meet inside
    # the cab but leave its roof, pillars and dashboard sill in place.
    cabin = named("Cab • raked")
    side_opening = [(1659,297), (1659,250), (1664,242), (1720,242), (1741,297)]
    for obj in [cabin, *[o for o in col.objects if o.name.startswith(("Door • pressed", "Door • enamel"))]]:
        bool_cut(obj, slab("Side pane opening", side_opening, -104, 104, dark))
    bool_cut(cabin, box("Windshield opening", 1680, 1764, -93, 93, 238, 291, dark))
    # Hollow the passenger space to the floor. The front wall steps back
    # below the dash to clear the bonnet and form the footwell firewall.
    cavity = [(1649,382), (1649,237), (1655,231), (1727,231), (1736,236),
              (1755,289), (1735,292), (1735,382)]
    inner = slab("Cab interior volume", cavity, -96, 96, paint)
    cabin.data.materials.append(dark)
    inner.data.materials.append(dark)
    for face in inner.data.polygons:
        face.material_index = 1
    bool_cut(cabin, inner)
    box("Dash top", 1735, 1760, -92, 92, 292, 302, dark, 1)
    for s in (-1, 1):
        slab("Cab seat back", [(1667,289), (1674,289), (1680,325), (1672,325)],
             s*27, s*77, dark, 3)
        box("Cab seat cushion", 1672, 1708, s*27, s*77, 322, 331, dark, 3)
        box("Cab seat base", 1675, 1699, s*35, s*69, 330, 382, dark, 2)

    # Simple tilted truck wheel, centred on the driver's seat.
    hub = Vector((1715, -52, 303))
    across = Vector((0, 1, 0))
    up = Vector((.8, 0, -.6))
    axis = across.cross(up)
    verts, faces = [], []
    for i in range(48):
        angle = 2*pi*i/48
        radial = across*cos(angle) + up*sin(angle)
        for j in range(8):
            phase = 2*pi*j/8
            verts.append(hub + radial*(22 + 1.65*cos(phase)) + axis*(1.65*sin(phase)))
            k0, k1 = i*8, ((i+1)%48)*8
            faces.append((k0+j, k1+j, k1+(j+1)%8, k0+(j+1)%8))
    mesh("Cab steering rim", verts, faces, dark, smooth=True)
    smooth_barrel(rod("Cab steering column", hub, hub-axis*38, 2.4, steel, 24))
    smooth_barrel(rod("Cab steering hub", hub-axis*2, hub+axis*2, 4.5, dark, 32))
    for angle in (0, pi, 1.5*pi):
        tip = hub + 22*(across*cos(angle) + up*sin(angle))
        smooth_barrel(rod("Cab steering spoke", hub, tip, 1.3, dark, 12))


def tread_plate():
    plate = steel.copy()
    plate.name = "flag_ramp_plate"
    nodes = plate.node_tree.nodes
    image = nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(folder / "Shapes/Textures/flag_ramp_plate.dds"))
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    plate.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
    return plate


def trailer_chassis():
    stop_lens = red_marker
    # Rear skirt in elevation: short lower tab, relieved span, then the
    # angled drop to the lamp panel. The fixed panel starts below the hinge.
    body = [(91, 100), (1412, 100), (1412, 359), (1167, 359), (1130, 422),
            (155, 422), (155, 431), (133, 431), (133, 420), (113, 420),
            (105, 429), (96, 429), (96, 413), (91, 409)]
    shell = slab("Van shell • stepped drop deck", body, -131, 131, paint, 0.18)
    bpy.context.view_layer.update()
    cut_at(shell, 0, 1396)
    for vertex in shell.data.vertices:
        p, y, h = coords(shell, vertex.co)
        if p > 1411:
            vertex.co.y = math.copysign(115 * k, y)
    shell.data.update()
    # Roof lip, recessed lamp bed, and lower return share one folded perimeter.
    # Inset the diagonal corners by the same perpendicular distance as the flats.
    sections = []
    for h, inset in ((88, 0), (89.5, 0), (90, 2.7), (99, 2.7), (100, 0)):
        rear, front, w = 91 + inset, 1412 - inset, 131 - inset
        corner = 1396 - (math.sqrt(2) - 1) * inset
        nose = 115 - (math.sqrt(2) - 1) * inset
        sections.append([(p, y, h) for p, y in (
            (rear, -w), (corner, -w), (front, -nose),
            (front, nose), (corner, w), (rear, w))])
    rings("Recessed perimeter roof", sections, paint, 0.14)
    for y in (-30, 0, 30):
        marker_lens("Rear roof marker", (93.72,y,94.5), (0,1,0), (0,0,-1),
                    (-1,0,0), 10.6, 5, 1.2, red_marker)
    # Folded sill with radiused returns tangent to the front sheet. The
    # hidden back edge laps into the sheet so the joint has no open seam.
    top_return = []
    for i in range(7):
        t = i / 6
        top_return.append((1412 + 0.9*t*t, 349.4 + 1.8*t - 0.45*t*t))
    bottom_return = [(p, 2*354.2-h) for p, h in reversed(top_return)]
    profile = [(1411.8, 349.4), *top_return, (1417, 354.2),
               *bottom_return, (1411.8, 359)]
    slab("Front folded bumper", profile, -113.5, 113.5, paint, 0.12)
    for s in (-1, 1):
        marker_lens("Front upper clearance light", (1409.28,s*99,94.5), (0,1,0), (0,0,-1),
                    (1,0,0), 10, 5, 1.2, amber_marker)
        for p in (806, 916):
            box("Access door jamb", p, p + 1.6, s * 131, s * 132.5, 127, 405, alloy, 0.35)
        for h in (127, 404):
            box("Access door casing", 806, 918, s * 131, s * 132.5, h, h + 2, alloy, 0.4)
        for h in (149, 264, 380):
            box("Door strap hinge", 896, 920, s * 132, s * 134, h, h + 3, chrome, 0.6)
        box("Door latch", 801, 810, s * 131, s * 134, 261, 274, alloy, 1)
        box("Leg post", 1102, 1120, s * 84, s * 100, 419, 459, paint, 1)
        # The upper end remains inside the sleeve even at full extension.
        box("Telescopic leg", 1105, 1117, s * 86, s * 98, 419, 471, paint, 1)
        box("Landing foot • stowed", 1096, 1126, s * 78, s * 106, 469, 475, paint, 1)
        box("Frame rail", 210, 1127, s * 40, s * 52, 411, 435, steel, 1)
        box("Bogie subframe", 277, 529, s * 42, s * 59, 418, 440, steel, 1)
        mud_flap("Bogie flap", 277, s, 42, 66, 125, 430, 480)
        for p in (119, 708, 1369):
            marker_lens("Upper clearance light", (p+6,s*128.28,94.5), (1,0,0), (0,0,-1),
                        (0,s,0), 12, 5, 1.2, amber_marker if p > 150 else red_marker)
        # Rear red marker on the side sheet, aft of the short lower tab.
        for p, h, lens_mat in ((116, 413, red_marker), (708, 411, amber_marker), (1369, 354.8, amber_marker)):
            marker_lens("Lower side marker", (p+6,s*130.98,h+2), (1,0,0), (0,0,-1),
                        (0,s,0), 12, 4, 1.2, lens_mat)
    # Left-side locker: about two visible door heights deep, with the
    # outer faces just inside the side skin at y=-131.
    box("Underfloor equipment chest", 655, 1001, -129.2, -58, 421, 458, paint, 0.6)
    door_width = (1001 - 655) / 3
    for i in range(3):
        start = 655 + i * door_width
        center = start + door_width / 2
        box("Belly locker door", start + 0.25, start + door_width - 0.25,
            -130.8, -129.1, 422.4, 457.7, paint, 0.35)
        box("Locker pull recess", center-4, center+4, -131.05, -130.7, 451, 453.2, dark, 0.45)
        box("Locker pull lip", center-3.4, center+3.4, -131.3, -131, 452.2, 453, steel, 0.25)
    # On the access-door side only a shallow tapered latch panel hangs below the sill.
    slab("Access door lower latch panel", [(800, 421), (924, 421), (917, 433), (808, 433)],
         127, 130.6, paint, 0.45)
    box("Access door lower latch", 855, 865, 130.5, 131.5, 428, 430, paint, 0.4)
    for p in (340, 460):
        axle(p, 39, True, 125)
    for s in (-1, 1):
        box("Rear • closed ramp leaf", 89, 92, s * 1, s * 128, 105, 407, paint, 1.3)
        bar = rod("Ramp • lock bar", (87, s * 16, 110), (87, s * 16, 399), 1.6, chrome, 48)
        for face in bar.data.polygons:
            face.use_smooth = len(face.vertices) == 4
        for edge in bar.data.edges:
            a, b = edge.vertices
            edge.use_edge_sharp = abs(bar.data.vertices[a].co.z - bar.data.vertices[b].co.z) < 1e-6
        for h in (120, 210, 310, 391):
            box("Lock bar saddle", 85, 90, s * 12, s * 20, h, h + 4, alloy, 0.6)
        for h in (135, 250, 375):
            box("Rear strap hinge", 86, 90, s * 108, s * 131, h, h + 4, alloy, 0.6)
        # Narrow end returns leave the lamps visibly behind the rear corners.
        slab("Lamp recess end return", [(91, 409), (96, 413), (96, 429), (91, 429)],
             s * 128.5, s * 131, paint, 0.12)
        for y in (79, 94, 109):
            radius = 3.55 if y == 109 else 4.5
            profile = [(radius, 95.85)]
            if y != 109:
                # Shallow half-round lip, from the lens perimeter back into the fascia at p=96.
                for j in range(1, 9):
                    t = j / 8
                    profile.append((radius + 0.55*(1-cos(pi*t))/2, 95.85 + 0.16*t - 0.24*sin(pi*t)))
            verts = [(p, s*y + r*cos(i*pi/16), 420 - r*sin(i*pi/16))
                     for r, p in profile for i in range(32)]
            faces = [tuple(range(32))]
            for ring in range(len(profile)-1):
                a = ring*32
                for i in range(32):
                    b = (i+1) % 32
                    faces.append((a+b, a+i, a+32+i, a+32+b))
            lamp = mesh("Rear stop lamp", verts, faces, stop_lens)
            if lamp.data.polygons[0].normal.x < 0:
                lamp.data.flip_normals()
            assign(lamp, stop_lens, (-radius, radius, -radius, radius), lambda *args: True,
                   lambda p, ly, h: (ly - s*y, h - 420))
            if len(profile) > 1:
                lamp.data.materials.append(alloy)
                for face in list(lamp.data.polygons)[1:]:
                    face.material_index = 1
                    face.use_smooth = True
    for s in (-1, 1):
        pipe("Landing leg • stay", [(1108, s * 91, 453), (1064, s * 65, 421)], 2.2, paint)
        pipe("Landing leg • diagonal", [(1111, s * 90, 454), (1111, s * 46, 419)], 2.2, paint)
        box("Ramp lock lever", 83, 88, s * 16, s * 37, 367, 370, chrome, 0.7)
        box("Ramp lever keeper", 84, 89, s * 35, s * 40, 365, 373, alloy, 0.6)
        for p in (340, 460):
            box("Bogie • axle saddle", p - 8, p + 8, s * 42, s * 52, 434, 456, steel, 0.8)
        for p in (281, 525):
            box("Suspension cross tie", p, p + 6, -55, 55, 425, 443, steel, 1)
    box("California plate • blue", 95.35, 96.05, -16, 16, 425, 437, glass, 0.18)
    label("Rear fleet plate", "FLAG  01", (95.1, 0, 431), (0, 1, 0), (0, 0, 1), 7, gold)
    rod("Kingpin", (1323, 0, 356), (1323, 0, 373), 3.3, steel, 24)


def tractor_body():
    m = textured(paint, "flag_tractor_livery")
    opt = textured(lens, "flag_sealed_beam")
    sections = []
    for p, top in [(1477, 195), (1555, 192), (1587, 192), (1620, 239)]:
        w = width(p)
        sections.append([(p, -w, 394), (p, -w, top), (p, w, top), (p, w, 394)])
    sleeper = rings("Sleeper • flared fairing", sections, paint, 2)
    hood = rings(
        "Hood • rolled shoulders",
        [
            top_profile(p, w, h, 390, r)
            for p, w, h, r in [
                (1740, 75, 294, 12),
                (1763, 75, 292.5, 12),
                (1887, 75, 293, 12),
                (1904, 74, 295, 11),
            ]
        ],
        paint,
        2.1,
    )
    grille = rings(
        "Radiator surround • crowned header",
        [
            top_profile(p, w, h, 404, r)
            for p, w, h, r in [(1896, 75, 296, 11), (1904, 77, 294, 12), (1909, 75, 296, 10)]
        ],
        bright,
        1.3,
    )
    letters = textured(alloy, "flag_gmc_letters")
    emblem = mesh("Radiator • GMC emblem", [(1909.15,y,h) for y,h in
                  [(-24,297.5),(24,297.5),(24,308),(-24,308)]], [(0,1,2,3)], letters)
    assign(emblem, letters, (-24,24,297.5,308), lambda *_: True, lambda p,y,h: (-y,h))
    rod("General crest pedestal", (1902,0,295), (1902,0,290), 2.4, bright, 32, 1.1)
    box("General hood ornament", 1901.2, 1902.8, -5, 5, 280, 290.5, bright, .25)
    enamel = textured(paint, "flag_general_crest")
    face = mesh("General crest enamel insert",
                [(1902.86,y,h) for y,h in ((4.6,280.5), (4.6,290), (-4.6,290), (-4.6,280.5))],
                [(0,1,2,3)], enamel)
    assign(face, enamel, (-4.6,4.6,280.5,290), lambda *_: True, lambda p,y,h: (-y,h))
    parts = [sleeper, hood, named("Cab • raked")]
    for o in col.objects:
        if o.name.startswith(("Door • enamel", "Door • pressed", "Locker enamel")):
            parts.append(o)
    bumper = rings(
        "Bumper • swept chrome ends",
        [
            [(p - 11, y, ht), (p, y, ht), (p, y, hb), (p - 11, y, hb)]
            for y, p, ht, hb in [
                (-133, 1902, 407, 440),
                (-62, 1916, 407, 446),
                (62, 1916, 407, 446),
                (133, 1902, 407, 440),
            ]
        ],
        bright,
    )
    for s in (-1, 1):
        bool_cut(bumper, box("cut", 1899, 1920, s * 13, s * 46, 417, 428, dark, 1.5))
        box("Bumper • aperture backing", 1902, 1905, s * 13, s * 46, 417, 428, dark, 0.8)
        box("Fog lamp • drop bracket", 1897, 1906, s * 40, s * 44, 441, 452, steel, 1)
        rod("Fog lamp • chrome cup", (1895, s * 42, 455), (1906, s * 42, 455), 6.5, chrome, 40, 9.3)
        fog = rod("Fog lamp • recessed glass", (1905.9, s * 42, 455), (1906.1, s * 42, 455), 7.8, opt, 48)
        assign(fog, opt, (-8, 8, -8, 8), lambda *a: True, lambda p, y, h: (y - s * 42, h - 455))
        # Cut circular pockets in the headlight carrier; the glass sits behind its face.
        carrier = box("Headlamp • cast pod", 1872, 1904, s * 76, s * 129, 360, 387, bright)
        for y in (89, 115):
            bool_cut(carrier, rod("socket", (1899, s * y, 373.5), (1908, s * y, 373.5), 10.5, steel, 64))
            rod("Headlamp • rubber seat", (1899, s * y, 373.5), (1902.8, s * y, 373.5), 10.25, dark, 64)
            lamp = rod(
                "Headlamp • fluted glass",
                (1902.75, s * y, 373.5),
                (1903.2, s * y, 373.5),
                9.35,
                opt,
                64,
                9.15,
            )
            assign(
                lamp,
                opt,
                (-9.45, 9.45, -9.45, 9.45),
                lambda *a: True,
                lambda p, yy, h: (yy - s * y, h - 373.5),
            )
        bevel(carrier, 1.45)
        # Rear flat bay: upper access panel and the smaller locker below.
        # In line with the lower locker below (1483..1550); the latch sits above the locker catch.
        upper = box("Sleeper • upper cabinet", 1483, 1550, s * 121, s * 121.7, 226, 311, steel, 1.1)
        skin = box(
            "Sleeper • upper cabinet face", 1484.5, 1548.5, s * 121.65, s * 121.95, 227.5, 309.5, paint, 0.6
        )
        parts.append(skin)
        box("Upper cabinet • flush pull", 1513, 1520, s * 122, s * 122.9, 250, 265, steel, 1)
        box("Upper cabinet • latch", 1489, 1493, s * 121.9, s * 123.2, 294, 305, chrome, 0.6)
        # The sleeper's rivet heads are in the cab paint's normal map (build_semi_textures.py, sleeper_rivets).
        # Quarter fender and rolled edges ahead of the first drive axle.
        section = []
        # A shallow pressed sheet: retain the endpoints, halve the bow
        # between them. Place the brace feet on this same surface.
        def guard_point(t, r):
            low, high = map(math.radians, (15, 56))
            a = low + (high-low)*t
            x = (cos(a) + (1-t)*cos(low) + t*cos(high))/2
            z = (sin(a) + (1-t)*sin(low) + t*sin(high))/2
            return (1385+r*x, 443-r*z)

        for j in range(37):
            section.append(
                [
                    (p, s*y, h)
                    for y, r in [(64, 62), (64, 64), (127, 64), (127, 62)]
                    for p,h in [guard_point(j/36, r)]
                ]
            )
        rings("Drive axle • chrome quarter fender", section, chrome, 0.45)
        p,h = guard_point(.76, 67)
        spin("Quarter fender • support tube", p, h, s,
             [(72,2.4),(119,2.4),(119,1.8),(72,1.8)], alloy)
        smooth_barrel(rod("Quarter fender • chassis stay", (p,s*46,h), (p,s*76,h), 1.7, steel, 32))
        for y in (76, 96, 116):
            slab("Quarter fender • triangular brace",
                 [(p,h), guard_point(.82,63.8), guard_point(.24,63.8)],
                 s*(y-.55), s*(y+.55), alloy, .18)
        slab("Quarter fender • rubber upper lip",
             [guard_point(.98,63), guard_point(1,64), (1420,382), (1418.8,382)],
             s*65, s*126, tire, .25)
        mud_flap("Steer flap", 1769.5, s, 48, 84, 129, 402, 467)
    bevel(bumper, 1.25)
    cabin = named("Cab • raked")
    for o in parts:
        assign(o, m, (1470, 1910, 180, 405), lambda f, p, y, h: abs(f.normal.y) > 0.68
               and (o != cabin or f.normal.y*y > 0))


def trailer_body():
    remove(("Access door", "Door strap hinge", "Door latch"), -1)
    m = textured(paint, "flag_van_livery")
    body = named("Van shell")
    for axis, value in [(0, 395.5), (0, 512.5), (2, 203), (2, 343)]:
        cut_at(body, axis, value)
    assign(body, m, (89, 1413, 86, 442), lambda f, p, y, h: abs(f.normal.y) > 0.65)
    front = textured(paint, "flag_dorsey_front_livery")
    assign(body, front, (-115, 115, 88, 359), lambda f, p, y, h: p > 1411 and f.normal.x < -0.95,
           lambda p, y, h: (-y, h))
    # Keep seam rows continuous on the side where only the crest UVs flip.
    paint_uv = body.data.uv_layers.active
    body.data.uv_layers.new(name="PanelRivets", do_init=True)
    body.data.uv_layers.active = paint_uv
    assign(
        body,
        m,
        (89, 1413, 86, 442),
        lambda f, p, y, h: abs(f.normal.y) > 0.95 and 395.5 < p < 512.5 and 203 < h < 343,
        lambda p, y, h: (908 - p if y < 0 else p, h),
    )
    for o in col.objects:
        if o.name.startswith("Rear • closed"):
            assign(
                o,
                m,
                (89, 1413, 86, 442),
                lambda f, p, y, h: abs(f.normal.x) > 0.95,
                lambda p, y, h: (130 + y * 0.05, h),
            )
            # The ramp shares the paint material but not the side-panel seams.
            rivet_uv = o.data.uv_layers.new(name="PanelRivets", do_init=False)
            for corner in rivet_uv.data:
                corner.uv = (0, 0)
            o.data.uv_layers.active_index = 0


def tractor_fittings():
    for f in [o for o in col.objects if o.name.startswith("Swept front wing")]:
        s = 1 if f.location.y > 0 else -1
        c = box("Nacelle clearance", 1872, 1912, s * 75.5, s * 129.5, 358, 388, steel)
        bool_cut(f, c)

    # Front tag and its frame follow the angle of the bumper wing.
    def front(y):
        return 1916 - (abs(y) - 62) * 14 / 71

    def tag(n, y0, y1, h0, h1, offset, m):
        return rings(
            n,
            [
                [
                    (front(y) + q, y, h)
                    for q, h in [(offset - 0.5, h0), (offset, h0), (offset, h1), (offset - 0.5, h1)]
                ]
                for y in [y0, y1]
            ],
            m,
            0.4,
        )

    tag("Bumper • tag frame", 73, 111, 411, 432, 0.65, chrome)
    tag("Bumper • blue tag", 74, 110, 412, 431, 0.95, glass)
    tag = named("Bumper • blue tag")
    m = textured(next(m for m in bpy.data.materials if m.name.startswith("01 |")), "flag_front_tag")
    assign(tag, m, (74, 110, 412, 431), lambda f, *_: abs(f.normal.x) > 0.8, lambda p, y, h: (184 - y, h))
    for s in (-1, 1):
        mud_flap("Tandem flap", 1197.5, s, 44, 65, 126, 402, 478)
    old = named("Sleeper • flared fairing")
    paint, livery = list(old.data.materials)

    def newwidth(p):
        return 128 - 28 * max(0, p - 1583) / 37

    def roof(p):
        return 183 + 49 * max(0, p - 1583) / 37

    for o in col.objects:
        if not o.name.startswith(
            (
                "Sleeper lower locker",
                "Locker enamel",
                "Locker catch",
                "Sleeper • upper cabinet",
                "Upper cabinet",
            )
        ):
            continue
        local = o.matrix_world.inverted()
        for v in o.data.vertices:
            p, y, h = coords(o, v.co)
            y += math.copysign(newwidth(p) - width(p), y)
            v.co = local @ (xyz(p, y, h) - shift)
        o.data.update()
    remove("Sleeper • flared fairing")
    sections = []
    for p in (1477, 1583, 1620):
        w = newwidth(p)
        h = roof(p)
        sections.append([(p, -w, 394), (p, -w, h), (p, w, h), (p, w, 394)])
    shell = rings("Sleeper • single flare", sections, paint, 2)
    assign(shell, livery, (1470, 1910, 180, 405), lambda f, p, y, h: abs(f.normal.y) > 0.75)
    assert sum(f.material_index == 1 for f in shell.data.polygons) == 4


def roof_guard():
    shell = next(o for o in bpy.context.scene.objects if o.name.startswith("Sleeper • single flare"))
    col = shell.users_collection[0]
    roof = [shell.matrix_world @ v.co for v in shell.data.vertices]
    z = max(v.z for v in roof)
    flat = [v for v in roof if abs(v.z - z) < 0.001]
    front = min(v.x for v in flat) + 0.080
    rear = max(v.x for v in flat) - 0.085
    w = max(v.y for v in flat) - 0.080
    h = z + 0.084
    curve_radius = 0.033
    mat = bpy.data.materials.new("Sleeper rail satin stainless")
    mat.use_nodes = True
    bs = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bs.inputs["Base Color"].default_value = (0.24, 0.26, 0.27, 1)
    bs.inputs["Metallic"].default_value = 0.85
    bs.inputs["Roughness"].default_value = 0.28
    mat.diffuse_color = (0.24, 0.26, 0.27, 1)

    def tube(name, points, r):
        cu = bpy.data.curves.new(name, "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = r
        cu.bevel_resolution = 3
        cu.use_fill_caps = True
        spl = cu.splines.new("POLY")
        spl.points.add(len(points) - 1)
        for node, p in zip(spl.points, points):
            node.co = (*p, 1)
        ob = bpy.data.objects.new(name, cu)
        col.objects.link(ob)
        ob.parent = shell.parent
        ob.matrix_parent_inverse = shell.parent.matrix_world.inverted()
        cu.materials.append(mat)

    def bend(side, a):
        return (
            front + curve_radius * (1 - math.cos(a)),
            side * (w - curve_radius + curve_radius * math.sin(a)),
            h,
        )

    angles = [math.pi / 2 * i / 8 for i in range(9)]
    rail = (
        [(rear, -w, h)]
        + [bend(-1, a) for a in reversed(angles)]
        + [bend(1, a) for a in angles]
        + [(rear, w, h)]
    )
    tube("Sleeper roof guard • open rear", rail, 0.010)
    posts = [(front, y) for y in (-w / 2, 0, w / 2)]
    for side in (-1, 1):
        posts.extend([bend(side, math.pi / 4)[:2], ((front + rear) / 2, side * w), (rear - 0.006, side * w)])
    assert len(posts) == 9
    for i, (x, y) in enumerate(posts, 1):
        tube(f"Sleeper roof guard • post {i:02}", [(x, y, z + 0.001), (x, y, h)], 0.0072)
        tube(f"Sleeper roof guard • mounting foot {i:02}", [(x, y, z - 0.0005), (x, y, z + 0.0035)], 0.018)


def artwork(mat, name):
    img = bpy.data.images.load(str(folder / "Livery" / (name + ".png")), check_existing=True)
    tex = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE")
    tex.image = img
    tex.extension = "EXTEND"


def coord(o, v):
    w = o.matrix_world @ v
    return ref - w.x / k, w.y / k, 500 - w.z / k


def remap(o, index, predicate, project):
    uv = o.data.uv_layers.active or o.data.uv_layers.new(name="UVMap")
    for poly in o.data.polygons:
        if not predicate(poly):
            continue
        poly.material_index = index
        for i in poly.loop_indices:
            p, y, h = coord(o, o.data.vertices[o.data.loops[i].vertex_index].co)
            u, v = project(p, y, h)
            uv.data[i].uv = (u, 1 - v)


def coachwork():
    sc = bpy.context.scene
    if ref == 1841:
        cab = bpy.data.materials["flag_tractor_livery"]
        hoodmat = cab.copy()
        hoodmat.name = "FLAG Hood paint"
        artwork(hoodmat, "flag_hood_coachwork")
        artwork(cab, "flag_cab_coachwork")
        hood = next(o for o in sc.objects if o.name.startswith("Hood • rolled"))
        idx = hood.data.materials.find(cab.name)
        assert idx >= 0
        hood.data.materials[idx] = hoodmat
        remap(
            hood, idx, lambda f: abs(f.normal.y) > 0.62, lambda p, y, h: ((p - 1740) / 168, (h - 282) / 270)
        )
        remap(hood, idx, lambda f: f.normal.z > 0.75, lambda p, y, h: ((p - 1740) / 168, (195 + y) / 270))
        # The forward-facing cowl joins the narrower bonnet to the door sides.
        cabbody = next(o for o in sc.objects if o.name.startswith("Cab • raked"))
        idx = cabbody.data.materials.find(cab.name)
        remap(
            cabbody,
            idx,
            lambda f: f.normal.x < -0.98 and f.material_index != cabbody.data.materials.find(dark.name)
                      and coord(cabbody, f.center)[2] > 296,
            # A sliver of u along y: the cab paint's rivet normal map needs UV area for its tangent basis.
            lambda p, y, h: (0.8 + y * 1e-5, (h - 180) / 225),
        )
        for o in list(sc.objects):
            if o.name.startswith(
                (
                    "Stack •",
                    "Exhaust •",
                    "Exhaust outlet",
                    "Stack lower elbow",
                )
            ):
                center = sum((Vector(v) for v in o.bound_box), Vector()) / 8
                if (o.matrix_world @ center).y < 0:
                    bpy.data.objects.remove(o, do_unlink=True)
    else:
        mat = bpy.data.materials["flag_van_livery"]
        artwork(mat, "flag_van_coachwork")
        for o in sc.objects:
            if o.name.startswith(("Underfloor equipment chest", "Belly locker door", "Leg post",
                                  "Telescopic leg", "Landing foot", "Landing leg", "Access door",
                                  "Door strap hinge", "Door latch")):
                # Sample the same unmarked black sheet as the side panel,
                # including its neutral normal and RoughMet. Keep UV area
                # on each face so the normal map has a valid tangent basis.
                o.data.materials[0] = mat
                uv = o.data.uv_layers.new(name="UVMap")
                for face in o.data.polygons:
                    u, v = sorted(range(3), key=lambda axis: abs(face.normal[axis]))[:2]
                    for i in face.loop_indices:
                        co = o.data.vertices[o.data.loops[i].vertex_index].co
                        uv.data[i].uv = (0.52 + co[u]*0.001, 0.75 + co[v]*0.001)
                o.data.uv_layers.new(name="PanelRivets", do_init=True)
                o.data.uv_layers.active_index = 0
            if o.name.startswith(("Van shell", "Rear • closed")):
                # Only outward-facing sheet metal carries the livery. Prevent
                # Blender's bevel interpolation from stretching it over returns.
                for mod in o.modifiers:
                    if mod.type == "BEVEL":
                        mod.material = 0
            if o.name.startswith("Rear • closed"):
                idx = o.data.materials.find(mat.name)
                remap(
                    o,
                    idx,
                    lambda f: f.normal.x > 0.99,
                    lambda p, y, h: ((99 + (128 - abs(y)) * 0.65 - 89) / 1324, (h - 86) / 356),
                )
                for f in o.data.polygons:
                    if f.normal.x <= 0.99:
                        f.material_index = 0


def build(name, textures_root):
    global scene, root, col, origin, shift, ref, folder
    bpy.ops.wm.read_homefile(use_empty=True)
    folder = textures_root
    scene = bpy.context.scene
    col = scene.collection
    root = bpy.data.objects.new(name, None)
    col.objects.link(root)
    is_tractor = name == "GMC General"
    ref = 1841 if is_tractor else 1323
    origin = xyz(ref, 0, 500 if is_tractor else 359)
    shift = Vector((origin.x, 0, 0))
    root.location = origin - shift
    materials()
    if is_tractor:
        tractor_chassis()
    else:
        trailer_chassis()
    # Put mesh origins at part centres before the local-space shaping operations.
    for ob in root.children:
        if ob.type == "MESH":
            center = sum((Vector(v) for v in ob.bound_box), Vector()) / 8
            ob.data.transform(Matrix.Translation(-center))
            ob.location += center
    bpy.context.view_layer.update()
    if is_tractor:
        tractor_body()
        tractor_fittings()
        bpy.context.view_layer.update()
        roof_guard()
    else:
        trailer_body()
    bpy.context.view_layer.update()
    coachwork()
    bpy.context.view_layer.update()
