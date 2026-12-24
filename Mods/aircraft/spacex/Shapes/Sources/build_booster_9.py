"""Export the distinct Booster 9 mesh and its 13 inner-engine gimbals.

Run inside Blender 4.5 after prepare_b9_textures.py, with SUPERHEAVY_SOURCE set to the downloaded
"Starship S25 B9 V4.blend" (edm_convert.source_blend()). Never saves the source. It holds booster and
ship; this script takes the booster's 18 meshes by name, build_starship.py the ship's.
"""
from pathlib import Path
import os
import re
import struct
import sys
import zlib
from math import radians

import bpy
from mathutils import Matrix, Quaternion, Vector

MOD = Path(os.environ["OPSDCS_ROOT"]) / "Mods/aircraft/spacex"
TEXTURES = MOD / "Textures"
sys.path.insert(0, str(MOD.parents[2] / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

# World Z is the source's vertical axis. Source booster -0.60..12.67 maps
# to 0..70 m; its ~1.80-unit tank diameter maps to 9 m. Keep the same
# transform for the ship later: the stage boundary maps to ~69.94 m.
BASE = -0.60
HEIGHT = 70.0 / (12.67 - BASE)
RADIUS = 5.0
# EDM origin above the engine exits. DCS centres the external camera on the origin, so it sits as high as
# possible: at most ~19 m above the ground contacts: DCS finds no wheel-line contact farther below the origin.
# Everything below is built with Z=0 at the engine exits; edm_convert.move_origin() shifts the export.
ORIGIN_Z = 18.0
# Ship origin above the stage interface (build_starship.py SHIP_ORIGIN_Z): where Pylon1 holds the store.
SHIP_ORIGIN_Z = 18.0
GIMBAL_ANGLE = radians(15.0)  # Raptor gimbal range ~±15°; EFM gimbal_limit matches


def world_to_edm(point):
    return Vector((point.x * RADIUS, point.y * RADIUS, (point.z - BASE) * HEIGHT))


sys.path.insert(0, str(MOD / "Shapes/Sources"))
import importlib
import edm_convert
importlib.reload(edm_convert)


def image_input(material, shader, socket, path, color_space="sRGB"):
    image = edm_convert.load_image(path, color_space)
    image_node = material.node_tree.nodes.new("ShaderNodeTexImage")
    image_node.image = image
    material.node_tree.links.new(image_node.outputs["Color"], shader.inputs[socket])


def render_material(source):
    name = "B9_" + re.sub(r"[^A-Za-z0-9_]", "_", source.name)
    bsdf = next(n for n in source.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = tuple(bsdf.inputs["Base Color"].default_value)
    metal = float(bsdf.inputs["Metallic"].default_value)
    min_metal = 0.0
    base_links = bsdf.inputs["Base Color"].links
    steel_body = bool(base_links) and metal > 0.85 and base_links[0].from_node.type == "MIX"
    logo = any(n.type == "TEX_IMAGE" and n.image and n.image.name.startswith("RBXX Logo")
               for n in source.node_tree.nodes) and bool(base_links) and base_links[0].from_node.type == "TEX_IMAGE"
    if max(color[:3]) < 0.025:
        color = (0.035, 0.035, 0.035, 1.0)
    if color[1] > color[0] * 1.23 and color[1] > color[2] * 1.23:
        color = (0.30, 0.32, 0.34, 1.0)  # neutralize green source engine pipes
        min_metal = 0.75
    if steel_body:
        color = (0.52, 0.52, 0.52, 1.0)

    output = edm.create_constant_material(name, color)
    material = bpy.data.materials[output["name"]]
    shader = next(n for n in material.node_tree.nodes if n.bl_idname == "EdmDefaultShaderNodeType")
    if steel_body:
        image_input(material, shader, "Base Color", TEXTURES / "B9_Steel_Base.png")
    elif logo:
        image_input(material, shader, "Base Color", TEXTURES / "RBXX_Logo.png")
    image_input(material, shader, "RoughMet (Non-Color)",
                edm_convert.rmo_path(bsdf, TEXTURES, min_metal), "Non-Color")
    return material


def connected_parts(bm):
    remaining = set(bm.verts)
    while remaining:
        first = remaining.pop()
        vertices = [first]
        for vertex in vertices:
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in remaining:
                    remaining.remove(other)
                    vertices.append(other)
        yield vertices


def trim_engine_bay(mesh, fixed_body):
    """Slice the render copy at its heat shield. Pivots still come from the original."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(mesh)
    height = 1.69 if fixed_body else 1.25
    before = sum(len(f.verts) - 2 for f in bm.faces)
    if fixed_body:
        engine_materials = {f"Material.{i:03d}" for i in range(76, 86)} | {"Outer Raptor"}
        engine_verts, band_verts = [], []
        bands = bells = 0
        for part in connected_parts(bm):
            low = min(v.co.z for v in part)
            high = max(v.co.z for v in part)
            names = {mesh.materials[f.material_index].name for v in part for f in v.link_faces}
            if names == {"Material.002"} and low > 9 and high - low < 0.11:
                width = max(v.co.x for v in part) - min(v.co.x for v in part)
                if width > 8:
                    band_verts.extend(part)
                    bands += 1
            if high > 5.41:
                continue
            inside_mount = names == {"Material.021"} and low > 3.25 and all(
                (v.co.x - 0.21)**2 + (v.co.y + 0.15)**2 < 4.35**2 for v in part)
            if names & engine_materials or inside_mount:
                engine_verts.extend(part)
                bells += "Outer Raptor" in names
        assert (bands, bells) == (26, 20), (bands, bells)
        print("INTERIOR_BANDS", bands, "OUTER_BELLS", bells)
        bmesh.ops.delete(bm, geom=band_verts, context="VERTS")
    else:
        engine_verts = list(bm.verts)
    edges = {e for v in engine_verts for e in v.link_edges}
    faces = {f for v in engine_verts for f in v.link_faces}
    result = bmesh.ops.bisect_plane(
        bm, geom=[*engine_verts, *edges, *faces], plane_co=(0, 0, height),
        plane_no=(0, 0, 1), dist=0.00001, clear_outer=True)
    remaining_top = max(v.co.z for v in result["geom"] if isinstance(v, bmesh.types.BMVert))
    assert remaining_top <= height + 0.00002, remaining_top
    triangles = before - sum(len(f.verts) - 2 for f in bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    print("ENGINE_BAY_TRIANGLES_REMOVED", mesh.name, triangles)


def snapshot(source, target_collection, materials):
    mesh = edm_convert.world_mesh(source)
    for vertex in mesh.vertices:
        vertex.co = world_to_edm(vertex.co)
    mesh.update()
    if source.name == "Superheavy V4":
        # ~850 outer-skin faces in the source face the axis; DCS culls or
        # darkens them (Blender's viewport hides it). Flip them outward.
        import bmesh, math
        bm = bmesh.new()
        bm.from_mesh(mesh)
        ax, ay = 0.042 * RADIUS, -0.03 * RADIUS
        flip = []
        for f in bm.faces:
            c = f.calc_center_median()
            r = math.hypot(c.x - ax, c.y - ay)
            # Tank barrel only (source z 0.2..12.5); the engine section below
            # has legitimately inward-facing bell interiors.
            if r > 0.85 * RADIUS and 4.2 < c.z < 69.1 and \
                    (f.normal.x * (c.x - ax) + f.normal.y * (c.y - ay)) / r < -0.7:
                flip.append(f)
        bmesh.ops.reverse_faces(bm, faces=flip, flip_multires=False)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        print("FLIPPED_INWARD_SKIN_FACES", len(flip))
    if source.name == "Superheavy V4" or source.name.startswith("Raptor 2 Engine."):
        trim_engine_bay(mesh, fixed_body=source.name == "Superheavy V4")
    for i, material in enumerate(mesh.materials):
        mesh.materials[i] = materials[material.name]
    clone = bpy.data.objects.new("B9_" + source.name.replace(" ", "_"), mesh)
    target_collection.objects.link(clone)
    return clone


bpy.ops.wm.open_mainfile(filepath=str(edm_convert.source_blend()))
assert bpy.context.mode == "OBJECT"
assert len([o for o in bpy.data.objects if o.type == "MESH"]) == 36, "Source changed: re-inventory first"
# Rig at argument 0 (frame 100): the argument helpers check the neutral pose at the current frame,
# and the source opens at frame 209.
bpy.context.scene.frame_set(100)
assert (TEXTURES / "B9_Steel_Base.png").exists(), "Run prepare_b9_textures.py first"
print("SOURCE_AUDIT", edm.audit_source_format()["source_format"],
      edm.audit_materials()["counts"], edm.audit_textures()["counts"])

booster = [bpy.data.objects["Superheavy V4"]]
gridfins = [bpy.data.objects["Gridfin" + ("." + f"{i:03d}" if i else "")]
            for i in range(4)]
booster += gridfins
engines = [bpy.data.objects["Raptor 2 Engine." + f"{i:03d}"] for i in range(3, 16)]
booster += engines
assert len(booster) == 18 and len(engines) == 13
# The ship shares this world frame; its base sits at z=12.651.
booster_top = max((obj.matrix_world @ Vector(c)).z for obj in booster for c in obj.bound_box)
assert 12.5 < booster_top < 12.8, booster_top
print("STAGE_BOUNDARY booster_top", booster_top)

export = bpy.data.collections.new("EXPORT")
bpy.context.scene.collection.children.link(export)
used_materials = {mat.name: mat for obj in booster for mat in obj.data.materials if mat}
materials = {name: render_material(mat) for name, mat in used_materials.items()}

for obj in booster:
    clone = snapshot(obj, export, materials)
    if obj == booster[0] or obj in engines:
        clone.EDMProps.TWO_SIDED = True
    if obj in engines:
        index = engines.index(obj)
        bounds = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
        pivot = world_to_edm(Vector((sum(p.x for p in bounds) / 8,
                                      sum(p.y for p in bounds) / 8,
                                      max(p.z for p in bounds))))
        pitch = {v: tuple(Quaternion((0, 1, 0), v * GIMBAL_ANGLE)) for v in (-1, 0, 1)}
        yaw = {v: tuple(Quaternion((1, 0, 0), v * GIMBAL_ANGLE)) for v in (-1, 0, 1)}
        pitch_name = f"B9_Engine_{index:02d}_PITCH"
        edm.scaffold_argument(export, pitch_name, 600 + 2 * index,
                              f"B9_Engine_{index:02d}_pitch", "rotation_quaternion",
                              pitch, pivot_world=pivot)
        edm.scaffold_argument(export, f"B9_Engine_{index:02d}_YAW", 601 + 2 * index,
                              f"B9_Engine_{index:02d}_yaw", "rotation_quaternion",
                              yaw, pivot_world=pivot, parent=bpy.data.objects[pitch_name],
                              children=[clone], rotation_space="PARENT")
    elif obj in gridfins:
        index = gridfins.index(obj)
        # Each original object's world origin is its shaft root. Its local Z
        # axis lies along the shaft; use the outward-facing sign consistently.
        root = obj.matrix_world.translation.copy()
        center = booster[0].matrix_world.translation
        outward = Vector((root.x - center.x, root.y - center.y, 0)).normalized()
        keys = {v: tuple(Quaternion(outward, v * radians(25.0))) for v in (-1, 0, 1)}
        edm.scaffold_argument(export, f"B9_Gridfin_{index}_HINGE", 630 + index,
                              f"B9_Gridfin_{index}_hinge", "rotation_quaternion",
                              keys, pivot_world=world_to_edm(root), children=[clone])

# First ground-test collision: a low-poly invisible body shell, set above the
# three virtual contact bottoms so the shell cannot hold the booster up first.
# Blender (x,y,z) -> DCS body (x,z,-y); the model points vertically up +Y DCS.
import math
segments = 32
# Shell bottom above the 1.5 m contact lines: a fully compressed strut (1 m
# stroke) must not put the hull shell on the ground.
radius, low, high = 4.25, 1.6, 69.7
vertices = [(radius * math.cos(2 * math.pi * i / segments),
             radius * math.sin(2 * math.pi * i / segments), height)
            for height in (low, high) for i in range(segments)]
vertices += [(0, 0, low), (0, 0, high)]
faces = []
for i in range(segments):
    j = (i + 1) % segments
    faces.extend(((i, j, j + segments, i + segments),
                  (2 * segments, j, i),
                  (2 * segments + 1, i + segments, j + segments)))
shell_mesh = bpy.data.meshes.new("FUSELAGE_BOTTOM")
shell_mesh.from_pydata(vertices, [], faces)
shell_mesh.update()
shell = bpy.data.objects.new("FUSELAGE_BOTTOM", shell_mesh)
export.objects.link(shell)
shell.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"

# Ground posts on a 4.2 m radius (just inside the 4.5 m hull): the tipping
# edge sits 2.1 m from the axis, ~4.3 deg for the landed booster's CG.
for name, x, y in (("WHEEL_F", 4.2, 0.0),
                   ("WHEEL_L", -2.1, 3.637),
                   ("WHEEL_R", -2.1, -3.637)):
    edm.scaffold_collision_line(export, name, (x, y, 0.0), (x, y, 1.5))

# Catch pins (test): suspension posts PIN_L / PIN_R (FM/config.lua) at the pin height, 5.8 m out to the
# sides (Blender +-Y = DCS left/right, toward the arms with the booster on the tower heading); like the
# base posts the line runs 1.5 m up from its contact end.
PIN_Z, PIN_R = 65.18, 5.8
for name, y in (("PIN_L", PIN_R), ("PIN_R", -PIN_R)):
    edm.scaffold_collision_line(export, name, (0.0, y, PIN_Z), (0.0, y, PIN_Z + 1.5))

# Ground contact for a tipped or toppled hull: 8 longitudinal rails at the
# 4.5 m hull radius plus the top ring. DCS left (-Z) is Blender +Y, so rails
# with y > 0 form FUSELAGE_LEFT_SIDE (cell 9), the rest FUSELAGE_RIGHT_SIDE (10).
RAIL_R, RAIL_LOW, RAIL_HIGH, RAILS = 4.5, 1.6, 69.5, 8  # low end above full strut travel
for name, side in (("FUSELAGE_LEFT_SIDE", 1), ("FUSELAGE_RIGHT_SIDE", -1)):
    verts, edges = [], []
    for k in range(RAILS):
        # Offset half a step so no rail lies on the y=0 split line.
        angle = 2 * math.pi * (k + 0.5) / RAILS
        x, y = RAIL_R * math.cos(angle), RAIL_R * math.sin(angle)
        if y * side < 0:
            continue
        n = len(verts)
        verts += [(x, y, RAIL_LOW), (x, y, RAIL_HIGH)]
        edges.append((n, n + 1))
    tops = [i for i in range(1, len(verts), 2)]
    edges += [(a, b) for a, b in zip(tops, tops[1:])]
    rail_mesh = bpy.data.meshes.new(name)
    rail_mesh.from_pydata(verts, edges, [])
    rail_mesh.update()
    rail = bpy.data.objects.new(name, rail_mesh)
    export.objects.link(rail)
    rail.EDMProps.SPECIAL_TYPE = "COLLISION_LINE"

# Flame connectors: DCS draws engines_nozzles entry n at connector AFTERBURN_<n:03d>, the flame along the
# connector's -X; the descriptor pos and elevation are unused. Same order as SuperHeavy.lua: 13 inner
# exits (centre 3 first), then the 20 outer bells by azimuth (atan2(y, x) from +X, measured from the mesh).
# The inner ones are parented under their engine's gimbal Empty.
INNER_EXITS = [  # EDM metres, Blender {x, y} at the exit plane z = -0.01 (bell exit centres)
    (-0.212, 0.606), (-0.165, -0.919), (1.150, -0.183),
    (-1.669, 1.294), (-2.157, -0.086), (-0.405, 2.148), (-1.714, -1.497),
    (1.060, 2.120), (-0.572, -2.415), (2.235, 1.222), (0.913, -2.486),
    (2.672, -0.250), (2.177, -1.618),
]
def outer_bell_exits(source):
    """Exit-plane centres (EDM metres) of the 20 outer bells merged into the hull mesh ("Outer Raptor"
    faces, one connected part per bell), by azimuth. The ring is not centred on the axis (r 3.9..4.5 m)."""
    import bmesh
    mesh = source.data
    bell = {i for i, m in enumerate(mesh.materials) if m and m.name == "Outer Raptor"}
    bm = bmesh.new()
    bm.from_mesh(mesh)
    seen, exits = set(), []
    for face in bm.faces:
        if face.material_index not in bell or face in seen:
            continue
        stack, verts = [face], set()
        seen.add(face)
        while stack:
            f = stack.pop()
            verts.update(f.verts)
            for edge in f.edges:
                for g in edge.link_faces:
                    if g.material_index in bell and g not in seen:
                        seen.add(g)
                        stack.append(g)
        points = [world_to_edm(source.matrix_world @ v.co) for v in verts]
        low = min(p.z for p in points)
        rim = [p for p in points if p.z < low + 0.02]
        exits.append(Vector((sum(p.x for p in rim) / len(rim), sum(p.y for p in rim) / len(rim), low)))
    bm.free()
    assert len(exits) == 20, len(exits)
    return sorted(exits, key=lambda p: math.atan2(p.y, p.x) % (2 * math.pi))


OUTER_EXITS = outer_bell_exits(booster[0])
print("OUTER_EXITS", [(round(p.x, 3), round(p.y, 3), round(p.z, 3)) for p in OUTER_EXITS])
# +X points up into the engine, so the flame runs down.
flame_down = Quaternion((0, 1, 0), radians(-90))  # local +X -> world +Z
bpy.context.view_layer.update()
pivots = {i: bpy.data.objects[f"B9_Engine_{i:02d}_YAW"] for i in range(len(engines))}
used = set()
nozzles = [(x, y, -0.01) for x, y in INNER_EXITS] + [tuple(p) for p in OUTER_EXITS]
for n, (x, y, z) in enumerate(nozzles):
    connector = bpy.data.objects.new(f"AFTERBURN_{n + 1:03d}", None)
    export.objects.link(connector)
    connector.empty_display_type = "SINGLE_ARROW"
    connector.empty_display_size = 1.0
    connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    world = Matrix.Translation((x, y, z)) @ flame_down.to_matrix().to_4x4()
    if n < len(INNER_EXITS):
        index, yaw = min(pivots.items(), key=lambda item: (item[1].matrix_world.translation.xy
                                                            - Vector((x, y))).length)
        offset = (yaw.matrix_world.translation.xy - Vector((x, y))).length
        assert index not in used and offset < 0.6, (n, index, offset)
        used.add(index)
        connector.parent = yaw
        connector.matrix_parent_inverse = yaw.matrix_world.inverted()
    connector.matrix_world = world
print("AFTERBURN_CONNECTORS", len(nozzles), "inner engines", sorted(used))

# The store's shape origin lies SHIP_ORIGIN_Z above Ship S25's stage interface (build_starship.py), so the
# connector sits that far above the booster top.
pylon = bpy.data.objects.new("Pylon1", None)
export.objects.link(pylon)
# Both EDMs keep the source's shared X/Y frame (the stages were modelled
# stacked), so the connector sits on the source origin axis. Vertex-bbox
# "ring centres" are skewed by flaps/tile edges and must not be used here.
pylon.location = (0.0, 0.0, (12.66 - BASE) * HEIGHT + SHIP_ORIGIN_Z)
pylon.empty_display_size = 0.3
pylon.EDMProps.SPECIAL_TYPE = "CONNECTOR"

edm_convert.move_origin(export, ORIGIN_Z)
bpy.context.view_layer.update()
for name in ("AFTERBURN_001", "AFTERBURN_013", "AFTERBURN_014", "AFTERBURN_033"):
    c = bpy.data.objects[name]
    print("CONNECTOR_CHECK", name, "world", tuple(round(v, 3) for v in c.matrix_world.translation),
          "x_axis", tuple(round(v, 3) for v in c.matrix_world.to_3x3().col[0]))
for obj in export.objects:
    if obj.type == "MESH" and obj.name.startswith("B9_Raptor"):
        print("BELL_CHECK", obj.name, "min z", round(min((obj.matrix_world @ v.co).z for v in obj.data.vertices), 3))
        break

# Only the snapshot gets exported; the original ship remains a separate group
# of objects, neither merged into the booster nor modified or saved.
for layer in bpy.context.view_layer.layer_collection.children:
    if layer.name != "EXPORT":
        layer.exclude = True
for name in ("Sun", "Camera"):
    obj = bpy.data.objects.get(name)
    if obj:
        for collection in list(obj.users_collection):
            collection.objects.unlink(obj)
bpy.context.scene.frame_set(100)
path = MOD / "Shapes/SuperHeavy.edm"
edm_convert.check_resources(materials.values(), TEXTURES)
print("EXPORT_AUDIT", edm.audit_materials(objects=export.all_objects)["counts"],
      edm.audit_textures(edm_only=True)["counts"],
      edm.audit_animation(objects=export.all_objects)["counts"])
collision = edm.audit_collision(objects=export.all_objects,
                                expected_names=["FUSELAGE_BOTTOM", "WHEEL_F", "WHEEL_L", "WHEEL_R", "PIN_L", "PIN_R",
                                                "FUSELAGE_LEFT_SIDE", "FUSELAGE_RIGHT_SIDE"])
print("COLLISION_AUDIT", collision["counts"], collision["issues"])
preflight = edm.preflight_export(str(path), overwrite=True)
print("PREFLIGHT", preflight["ready"], preflight["issues"])
assert preflight["ready"]
bpy.ops.edm.export(filepath=str(path), check_existing=False)
print("EXPORTED", path, path.stat().st_size)
