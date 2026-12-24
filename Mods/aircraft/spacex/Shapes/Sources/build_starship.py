"""Export Ship 25 as Shapes/Starship.edm: the flyable-ship model and the booster's pylon store.

Run inside Blender 4.5 (also works with blender -b), with SUPERHEAVY_SOURCE set to the downloaded
"Starship S25 B9 V4.blend" (edm_convert.source_blend()); the source is not saved. The ship is the 18 meshes
above the stage interface (source z > 12.5); the booster's grid fins start at z 12.08.
Same 5x horizontal / 70/13.27 vertical scale as build_booster_9.py. Built with Z=0 at the stage
interface; the exported origin is SHIP_ORIGIN_Z above it.

Flaps: the source models them spread flat. Each folds 90 deg about its hinge
toward the leeward side (Blender +X; the heat-shield tiles face -X).
Arguments, 0 = spread flat (neutral, the modelled pose), 1 = folded against
the hull (90 deg), linear in hinge angle; -1 equals 0:
  640 forward left   (Blender +Y, DCS -Z)  Foward Flap.001
  641 forward right  (Blender -Y, DCS +Z)  Foward Flap
  642 aft left       (Blender +Y, DCS -Z)  Aft Flaps.001
  643 aft right      (Blender -Y, DCS +Z)  Aft Flaps
Aft hinges run parallel to the ship axis (z 0.05..12.8 m); forward hinges
follow the nose taper (z 36.6..44.1 m, about 11.6 deg to the axis).

Gimbals: the 3 sea-level Raptors, two axes each, args 600..605, same scheme
as the booster: even args rotate about Blender +Y, odd args about Blender +X
(nested under the +Y control), -1/0/+1 = -15/0/+15 deg, pivot at the engine
top centre. The 3 vacuum Raptors are fixed.
"""
from pathlib import Path
import os
import re
import sys
import math
import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

MOD = Path(os.environ["OPSDCS_ROOT"]) / "Mods/aircraft/spacex"
TEXTURES = MOD / "Textures"
sys.path.insert(0, str(MOD.parents[2] / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm

INTERFACE_Z = 12.66
AXIAL = 70.0 / 13.27
RADIAL = 5.0
# EDM origin above the stage interface (the base of the flyable ship). DCS centres the external camera on
# the origin, so it sits as high as possible: at most ~19 m above the ground contacts: DCS finds no wheel-line contact farther below the origin. Built with Z=0 at the
# stage interface; edm_convert.move_origin() shifts the export. The booster's Pylon1 sits this far above
# the booster top (build_booster_9.py SHIP_ORIGIN_Z).
SHIP_ORIGIN_Z = 18.0
ENGINE_BAY_TOP = 3.77


sys.path.insert(0, str(MOD / "Shapes/Sources"))
import importlib
import edm_convert
importlib.reload(edm_convert)


def hollow_ship_body(bm):
    """Keep the original skin and lower engine deck; discard the enclosed tank geometry."""
    # The barrel and nose share vertices with the internal domes. Material names
    # also overlap. Measure the actual outer profile, including the nose taper.
    # Median distance around a horizontal slice ignores fittings and door gaps.
    surface = BVHTree.FromBMesh(bm)
    axis = Vector((0.191, -0.165, 0))
    directions = [Vector((math.cos(a * math.tau / 16), math.sin(a * math.tau / 16), 0))
                  for a in range(16)]
    profile = {}

    def skin_radius(z):
        level = round(z * 100)
        if level not in profile:
            center = Vector((axis.x, axis.y, level / 100))
            radii = []
            for direction in directions:
                hit = surface.ray_cast(center + direction * 8, -direction)[0]
                if hit is not None:
                    radii.append((hit - center).dot(direction))
            profile[level] = sorted(radii)[len(radii) // 2] if radii else 0
        return profile[level]

    def depth(point):
        return skin_radius(point.z) - math.hypot(point.x - axis.x, point.y - axis.y)

    # Leave the skin thickness and exterior fittings. Test face interiors, too:
    # the outer row of a dome can have its boundary vertices on the hull.
    interior = []
    for face in bm.faces:
        if max(v.co.z for v in face.verts) <= ENGINE_BAY_TOP:
            continue
        center = face.calc_center_median()
        if depth(center) > 0.065 and all(depth(v.co) > -0.035 for v in face.verts):
            interior.append(face)
    edges = {e for f in interior for e in f.edges}
    verts = {v for f in interior for v in f.verts}
    # Split only the interior faces crossing the cut. Don't delete shared hull
    # vertices above the plane: some also belong to a retained exterior face.
    split = bmesh.ops.bisect_plane(bm, geom=[*verts, *edges, *interior],
                                   plane_co=(0, 0, ENGINE_BAY_TOP), plane_no=(0, 0, 1),
                                   dist=0.00001)
    discard = [f for f in split["geom"] if isinstance(f, bmesh.types.BMFace)
               and f.calc_center_median().z > ENGINE_BAY_TOP]
    print("BODY_INTERIOR_TRIANGLES", sum(len(f.verts) - 2 for f in discard))
    bmesh.ops.delete(bm, geom=discard, context="FACES")


def link_image(material, shader, socket, path, space="sRGB"):
    image = edm_convert.load_image(path, space)
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    material.node_tree.links.new(node.outputs["Color"], shader.inputs[socket])


def convert_material(source):
    bsdf = next(n for n in source.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = tuple(bsdf.inputs["Base Color"].default_value)
    if max(rgb[:3]) < 0.025:
        rgb = (0.035, 0.035, 0.035, 1.0)
    if rgb[1] > rgb[0] * 1.23 and rgb[1] > rgb[2] * 1.23:
        rgb = (0.30, 0.32, 0.34, 1.0)
    name = "S25_" + re.sub(r"[^A-Za-z0-9_]", "_", source.name)
    material = bpy.data.materials[edm.create_constant_material(name, rgb)["name"]]
    shader = next(n for n in material.node_tree.nodes if n.bl_idname == "EdmDefaultShaderNodeType")
    linked_color = bool(bsdf.inputs["Base Color"].links)
    metal = bsdf.inputs["Metallic"].default_value
    if linked_color and metal > 0.85 and source.name not in ("Logo", "Logo.001", "Serial Number", "Serial Number.001"):
        link_image(material, shader, "Base Color", TEXTURES / "B9_Steel_Base.png")
    else:
        if source.name.startswith("Heatshield Tiles"):
            link_image(material, shader, "Base Color", TEXTURES / "tiletexture.jpg")
        elif source.name.startswith(("Serial Number", "Logo")):
            # The source overlays the glyph onto the hull; reproduce that with
            # weathered steel as base and the black glyph as an alpha decal.
            decal = "S25_Serial_Decal.png" if source.name.startswith("Serial") else "SpaceX_Logo_Decal.png"
            link_image(material, shader, "Base Color", TEXTURES / "B9_Steel_Base.png")
            link_image(material, shader, "Decal Color", TEXTURES / decal)
        else:
            for image_node in source.node_tree.nodes:
                if linked_color and image_node.type == "TEX_IMAGE" and image_node.image and image_node.image.name.startswith("RBXX Logo"):
                    link_image(material, shader, "Base Color", TEXTURES / "RBXX_Logo.png")
                    break
    link_image(material, shader, "RoughMet (Non-Color)",
               edm_convert.rmo_path(bsdf, TEXTURES), "Non-Color")
    return material


bpy.ops.wm.open_mainfile(filepath=str(edm_convert.source_blend()))
assert bpy.context.mode == "OBJECT"
print("SOURCE_AUDIT", edm.audit_source_format()["source_format"],
      edm.audit_materials()["counts"], edm.audit_textures()["counts"])

ship = [obj for obj in bpy.data.objects if obj.type == "MESH" and min((obj.matrix_world @ Vector(c)).z for c in obj.bound_box) > 12.5]
assert len(ship) == 18, "Source changed: re-inventory first"

export = bpy.data.collections.new("EXPORT")
bpy.context.scene.collection.children.link(export)
used = {m.name: m for obj in ship for m in obj.data.materials if m}
materials = {name: convert_material(material) for name, material in used.items()}

for source in ship:
    mesh = edm_convert.world_mesh(source)
    for vertex in mesh.vertices:
        v = vertex.co
        vertex.co = (v.x * RADIAL, v.y * RADIAL, (v.z - INTERFACE_Z) * AXIAL)
    mesh.update()
    if source.name == "Starship V4":
        # ~600 outer-skin faces in the source face the axis. Blender's viewport
        # hides this; DCS culls them (one-sided) or lights them dark (two-sided).
        import math
        bm = bmesh.new()
        bm.from_mesh(mesh)
        ax, ay = 0.096 * RADIAL, -0.049 * RADIAL
        flip = []
        for f in bm.faces:
            c = f.calc_center_median()
            r = math.hypot(c.x - ax, c.y - ay)
            if r > 0.85 * RADIAL and (f.normal.x * (c.x - ax) + f.normal.y * (c.y - ay)) / r < -0.7:
                flip.append(f)
        bmesh.ops.reverse_faces(bm, faces=flip, flip_multires=False)
        # Detached cargo-bay rack: uprights, rails and braces, not the cargo door.
        rack_slot = mesh.materials.find("Material.004")
        rack = [f for f in bm.faces if f.material_index == rack_slot
                and all(26 < v.co.z < 38 for v in f.verts)]
        rack_triangles = sum(len(f.verts) - 2 for f in rack)
        assert rack_triangles == 17960, "Cargo rack changed: re-inventory before trimming"
        bmesh.ops.delete(bm, geom=rack, context="FACES")
        print("CARGO_RACK_TRIANGLES_REMOVED", rack_triangles)
        hollow_ship_body(bm)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        print("FLIPPED_INWARD_SKIN_FACES", len(flip))
    elif source.name.split(".")[0] == "Raptor 2 Vaccum Engine":  # spelling in the download
        bm = bmesh.new()
        bm.from_mesh(mesh)
        # Ship-local metres: level with the tops of the three unmodified sea-level engines.
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(0, 0, ENGINE_BAY_TOP), plane_no=(0, 0, 1),
                               dist=0.00001, clear_outer=True)
        assert abs(max(v.co.z for v in bm.verts) - ENGINE_BAY_TOP) < 0.00002
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
    for index, mat in enumerate(mesh.materials):
        mesh.materials[index] = materials[mat.name]
    obj = bpy.data.objects.new("S25_" + source.name.replace(" ", "_"), mesh)
    export.objects.link(obj)
    if source.name == "Starship V4" or "Engine" in source.name:
        obj.EDMProps.TWO_SIDED = True

for layer in bpy.context.view_layer.layer_collection.children:
    if layer.name != "EXPORT":
        layer.exclude = True
for name in ("Sun", "Camera"):
    obj = bpy.data.objects.get(name)
    if obj:
        for collection in list(obj.users_collection):
            collection.objects.unlink(obj)

import math
from mathutils import Quaternion

FOLD = math.radians(90.0)
GIMBAL_ANGLE = math.radians(15.0)  # Raptor gimbal range ~±15°, as on the booster
AXIS_X, AXIS_Y = 0.096 * RADIAL, -0.049 * RADIAL  # ship axis in export metres

FLAPS = (
    (640, "Fwd_L", "S25_Foward_Flap.001"),
    (641, "Fwd_R", "S25_Foward_Flap"),
    (642, "Aft_L", "S25_Aft_Flaps.001"),
    (643, "Aft_R", "S25_Aft_Flaps"),
)
ENGINES = ("S25_Raptor_2_Engine", "S25_Raptor_2_Engine.001", "S25_Raptor_2_Engine.002")


def radius(v):
    return math.hypot(v.x - AXIS_X, v.y - AXIS_Y)


def hinge_line(obj):
    """Hinge end points: centre of the innermost vertices in the lowest and highest 3 % of the flap."""
    vs = [obj.matrix_world @ v.co for v in obj.data.vertices]
    z0, z1 = min(v.z for v in vs), max(v.z for v in vs)
    band = 0.03 * (z1 - z0)
    ends = []
    for low in (True, False):
        part = [v for v in vs if (v.z < z0 + band if low else v.z > z1 - band)]
        r_min = min(radius(v) for v in part)
        inner = [v for v in part if radius(v) < r_min + 0.3]
        centre = sum(inner, Vector()) / len(inner)
        centre.z = z0 if low else z1
        ends.append(centre)
    return ends[0], ends[1], max(vs, key=radius)


# Rig at argument 0 (frame 100): the helpers check the neutral pose at the
# current frame, and the source opens at frame 1 (argument -0.99).
bpy.context.scene.frame_set(100)
for arg, label, name in FLAPS:
    flap = bpy.data.objects[name]
    bottom, top, tip = hinge_line(flap)
    axis = (top - bottom).normalized()
    outward = Vector((tip.x - bottom.x, tip.y - bottom.y, 0.0)).normalized()
    # Positive rotation about the axis moves the flap toward axis x outward;
    # pick the sign that folds it toward Blender +X (leeward).
    sign = 1.0 if axis.cross(outward).x > 0 else -1.0
    keys = {a: tuple(Quaternion(axis, sign * FOLD * a)) for a in (0.0, 0.5, 1.0)}
    keys[-1.0] = keys[0.0]
    edm.scaffold_argument(export, f"S25_Flap_{label}_HINGE", arg, f"Flap_{label}_hinge",
                          "rotation_quaternion", keys, pivot_world=bottom, children=[flap])
    print(f"FLAP {arg} {label} hinge=({bottom.x:.2f},{bottom.y:.2f},{bottom.z:.2f})->"
          f"({top.x:.2f},{top.y:.2f},{top.z:.2f}) tilt={math.degrees(axis.angle(Vector((0, 0, 1)))):.1f} deg")

for index, name in enumerate(ENGINES):
    engine = bpy.data.objects[name]
    vs = [engine.matrix_world @ v.co for v in engine.data.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z))
    pitch = {v: tuple(Quaternion((0, 1, 0), v * GIMBAL_ANGLE)) for v in (-1, 0, 1)}
    yaw = {v: tuple(Quaternion((1, 0, 0), v * GIMBAL_ANGLE)) for v in (-1, 0, 1)}
    pitch_name = f"S25_Engine_{index:02d}_PITCH"
    edm.scaffold_argument(export, pitch_name, 600 + 2 * index, f"S25_Engine_{index:02d}_pitch",
                          "rotation_quaternion", pitch, pivot_world=pivot)
    edm.scaffold_argument(export, f"S25_Engine_{index:02d}_YAW", 601 + 2 * index,
                          f"S25_Engine_{index:02d}_yaw", "rotation_quaternion", yaw,
                          pivot_world=pivot, parent=bpy.data.objects[pitch_name],
                          children=[engine], rotation_space="PARENT")
    print(f"ENGINE {index} {name} args={600 + 2 * index}/{601 + 2 * index} "
          f"pivot=({pivot.x:.2f},{pivot.y:.2f},{pivot.z:.2f}) exit_z={lo.z:.2f}")

# Check the motion: flap tips flat at arg 0 (frame 100), on the leeward side
# at arg 1 (frame 200); engine exit centre moves with a +1 pitch/yaw.
scene = bpy.context.scene
for frame, pose in ((100, "flat"), (200, "folded/+15deg")):
    scene.frame_set(frame)
    for arg, label, name in FLAPS:
        obj = bpy.data.objects[name]
        far = max((obj.matrix_world @ v.co for v in obj.data.vertices), key=radius)
        print(f"CHECK frame={frame} {pose} {label} tip=({far.x:.2f},{far.y:.2f},{far.z:.2f})")
    for name in ENGINES:
        obj = bpy.data.objects[name]
        vs = [obj.matrix_world @ v.co for v in obj.data.vertices]
        z0 = min(v.z for v in vs)
        exit_c = sum((v for v in vs if v.z < z0 + 0.2), Vector()) / len([v for v in vs if v.z < z0 + 0.2])
        print(f"CHECK frame={frame} {pose} {name} exit=({exit_c.x:.2f},{exit_c.y:.2f},{exit_c.z:.2f})")
scene.frame_set(100)

path = MOD / "Shapes/Starship.edm"
heights = [(obj.matrix_world @ v.co).z for obj in export.objects if obj.type == "MESH" for v in obj.data.vertices]
print("SHIP_HEIGHT", min(heights), max(heights), "middle", (min(heights) + max(heights)) / 2)
edm_convert.move_origin(export, SHIP_ORIGIN_Z)
edm_convert.check_resources(materials.values(), TEXTURES)
if globals().get("STARSHIP_SKIP_EXPORT"):
    raise SystemExit  # scene built and rigged only (inspection scripts)
print("EXPORT_AUDIT", edm.audit_materials(objects=export.all_objects)["counts"],
      edm.audit_textures(edm_only=True)["counts"],
      edm.audit_animation(objects=export.all_objects)["counts"])
check = edm.preflight_export(str(path), overwrite=True)
print("PREFLIGHT", check["ready"], check["issues"])
assert check["ready"]
bpy.ops.edm.export(filepath=str(path), check_existing=False)
print("EXPORTED", path, path.stat().st_size)
