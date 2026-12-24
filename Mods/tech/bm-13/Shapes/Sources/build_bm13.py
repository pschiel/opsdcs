"""Build the BM-13 truck from the download and the M-13 rocket from code; export both to Shapes/.

Run with Blender 4.5 in background mode:
    blender -b --python Mods/tech/bm-13/Shapes/Sources/build_bm13.py
Set BM13_EXPORT_OVERWRITE=1 to replace existing generated EDMs, OPSDCS_ROOT if the script is
copied elsewhere, BM13_ORIGINAL to another copy of the download (default below).

Truck: imports the download's FBX and rebuilds every part from bm13_parts.json: the FBX faces
each part uses, the few faces not in the FBX (center-jack shaft, small repairs), UV and normal
rules, pivots and hierarchy, EDM materials and properties, lights, connectors, and all
animation keys. The albedos come from the download: body, rack and launcher base from the FBX
textures, chassis and wheels from the GLB. Rocket: build_rocket() below, with the four
m13_*_roughmet.png maps from Textures/.
"""

import hashlib
import json
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


SOURCE = Path(__file__).resolve().parent
ORIGINAL = Path(os.environ.get("BM13_ORIGINAL", "D:/Blender/Vehicles/BM-13 Katyusha HD"))  # downloaded truck model
PARTS = SOURCE / "bm13_parts.json"
TEXTURES = SOURCE.parents[1] / "Textures"
EDM = SOURCE.parent / "bm_13.edm"
ROCKET_EDM = SOURCE.parent / "m_13.edm"
REPO = Path(os.environ.get("OPSDCS_ROOT") or SOURCE.parents[4])
OVERWRITE = os.environ.get("BM13_EXPORT_OVERWRITE") == "1"
GRID = 1e-4  # m; vertex positions in bm13_parts.json are keyed on this grid
# The parts data names the brightened copies used before; the dark look came from inverted
# normals, so the original albedos are used.
IMAGE_FILES = {
    "bm13_gun_lift_albedo.png": "R242_BM_13_Katyusha_gun_0_albedo.png",
    "bm13_turret_lift_albedo.png": "R242_BM_13_Katyusha_turret_0_albedo.png",
    "bm13_chassis_lift_albedo.png": "bm13_chassis_glb_albedo.png",
}

if not bpy.app.background:
    raise RuntimeError("Run this builder in background Blender; it replaces the open scene")
if not (ORIGINAL / "source").is_dir() or not EDM.parent.is_dir():
    raise FileNotFoundError("BM-13 download (BM13_ORIGINAL) or Shapes directory is missing")
for target in (EDM, ROCKET_EDM):
    if target.exists() and not OVERWRITE:
        raise FileExistsError(f"{target}: set BM13_EXPORT_OVERWRITE=1 to replace it")

snippets = REPO / "skills" / "dcs-edm" / "scripts" / "blender"
if not snippets.is_dir():
    raise FileNotFoundError(f"EDM helpers are missing: {snippets}")
sys.path.insert(0, str(snippets))
import edm_snippets


def write_glb_base_color(glb_path, material_name, target):
    """Write the base-color image a GLB material uses, byte for byte (the FBX has no chassis map)."""
    import struct
    glb = glb_path.read_bytes()
    json_length = struct.unpack_from("<I", glb, 12)[0]
    doc = json.loads(glb[20:20 + json_length])
    binary_length = struct.unpack_from("<I", glb, 20 + json_length)[0]
    binary = glb[28 + json_length:28 + json_length + binary_length]
    material = next(m for m in doc["materials"] if m.get("name") == material_name)
    image = doc["images"][doc["textures"][material["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]
    view = doc["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    target.write_bytes(binary[start:start + view["byteLength"]])


def image_rgba(path):
    """8-bit RGBA pixels of an image file, top row first, exactly as stored."""
    import numpy as np
    image = bpy.data.images.load(str(path), check_existing=False)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return np.rint(pixels * 255).astype(np.uint8).reshape(height, width, 4)[::-1]


def write_png_rgb(source, target):
    """Write `source` losslessly as an 8-bit RGB PNG; it must be fully opaque.

    Blender's own PNG writer applies the scene color transform, so this encodes the PNG directly:
    per row the filter with the smallest absolute sum, then zlib level 9. Verified on read-back.
    """
    import struct
    import zlib
    import numpy as np
    rgba = image_rgba(source)
    if (rgba[..., 3] != 255).any():
        raise RuntimeError(f"{source.name} has transparent pixels; it cannot be written as RGB")
    rows = rgba[..., :3].reshape(rgba.shape[0], -1).astype(np.int16)
    left = np.zeros_like(rows)
    left[:, 3:] = rows[:, :-3]
    up = np.zeros_like(rows)
    up[1:] = rows[:-1]
    up_left = np.zeros_like(rows)
    up_left[1:, 3:] = rows[:-1, :-3]
    p = left + up - up_left
    pa, pb, pc = np.abs(p - left), np.abs(p - up), np.abs(p - up_left)
    paeth = np.where((pa <= pb) & (pa <= pc), left, np.where(pb <= pc, up, up_left))
    filtered = np.stack([rows, rows - left, rows - up, rows - (left + up) // 2, rows - paeth]).astype(np.uint8)
    best = np.abs(filtered.astype(np.int8).astype(np.int16)).sum(axis=2).argmin(axis=0)
    body = np.empty((rows.shape[0], rows.shape[1] + 1), dtype=np.uint8)
    body[:, 0] = best
    body[:, 1:] = filtered[best, np.arange(rows.shape[0])]

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    header = struct.pack(">IIBBBBB", rgba.shape[1], rgba.shape[0], 8, 2, 0, 0, 0)
    target.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
                       chunk(b"IDAT", zlib.compress(body.tobytes(), 9)) + chunk(b"IEND", b""))
    if not np.array_equal(image_rgba(target), rgba):
        raise RuntimeError(f"{target.name}: RGB re-encode is not pixel-identical to {source}")


def grid_key(position):
    return tuple(int(round(c / GRID)) for c in position)


def set_props(owner, values):
    """Apply stored RNA values; keys the installed exporter or Blender no longer has are skipped."""
    for name, value in values.items():
        try:
            setattr(owner, name, value)
        except (AttributeError, TypeError, ValueError):
            pass


def build_actions(saved):
    actions = {}
    for entry in saved:
        action = bpy.data.actions.new(entry["name"])
        action.use_fake_user = entry["fake_user"]
        for curve in entry["fcurves"]:
            fcurve = action.fcurves.new(curve["path"], index=curve["index"], action_group=curve["group"] or "")
            fcurve.keyframe_points.add(len(curve["keys"]))
            for point, (frame, value, interpolation) in zip(fcurve.keyframe_points, curve["keys"]):
                point.co = frame, value
                point.interpolation = interpolation
            fcurve.extrapolation = curve["extrapolation"]
            fcurve.update()
        actions[entry["name"]] = action
    return actions


def build_material(entry, actions):
    from edm_snippets.edm_api import _material_descriptions
    families = {definition.node_group_name: name for name, definition in _material_descriptions()[0].items()}
    material = bpy.data.materials.new(entry["name"])
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    linked = {link[0] for link in entry["links"]} | {link[2] for link in entry["links"]}
    for saved in entry["nodes"]:
        if saved["bl_idname"].startswith("Edm"):
            node = edm_snippets.create_material_node(material, families[saved["bl_idname"]])
            set_props(node, saved.get("props", {}))
            for name, value in saved.get("inputs", {}).items():
                if name in node.inputs:
                    set_props(node.inputs[name], {"default_value": value})
        elif saved["bl_idname"] == "ShaderNodeTexImage" and saved["name"] in linked and "image" in saved:
            filename = IMAGE_FILES.get(saved["image"]["file"], saved["image"]["file"])
            image = bpy.data.images.get(filename)
            if image is None:
                image = bpy.data.images.load(str(TEXTURES / filename), check_existing=False)
                image.name = filename  # the EDM texture name is the datablock name
            image.colorspace_settings.name = saved["image"]["colorspace"]
            node = tree.nodes.new("ShaderNodeTexImage")
            node.image = image
        elif saved["bl_idname"] == "ShaderNodeOutputMaterial":
            node = tree.nodes.new("ShaderNodeOutputMaterial")
        else:
            continue  # inactive authoring nodes of the old blend
        node.name, node.label, node.location = saved["name"], saved["label"], saved["location"]
    for from_node, from_socket, to_node, to_socket in entry["links"]:
        a, b = tree.nodes.get(from_node), tree.nodes.get(to_node)
        if a and b:
            out = next((s for s in a.outputs if s.identifier == from_socket), None)
            inp = next((s for s in b.inputs if s.identifier == to_socket), None)
            if out and inp:
                tree.links.new(out, inp)
    if entry["blend_method"]:
        set_props(material, {"blend_method": entry["blend_method"]})
    if entry["action"]:
        tree.animation_data_create().action = actions[entry["action"]]
    return material


def build_mesh(entry, sources, materials):
    """A part as FBX faces (in unit space) plus its stored extra faces, in the original face order."""
    src = sources[entry["source"]]
    inverse = Matrix(entry["match_matrix_world"]).inverted()
    to_local = inverse.to_3x3().normalized()
    flip = entry["uv_rule"] == "flip3"
    turn = Matrix.Rotation(math.pi, 3, "Z") if entry["normal_rule"] == "rot180z" else Matrix.Identity(3)
    verts, index_of_src, index_of_key = [], {}, {}

    def vertex_for_source(i):
        if i not in index_of_src:
            index_of_src[i] = len(verts)
            index_of_key.setdefault(src["keys"][i], len(verts))
            verts.append(inverse @ src["positions"][i])
        return index_of_src[i]

    def vertex_for_position(position):
        key = grid_key(position)
        if key not in index_of_key:
            index_of_key[key] = len(verts)
            verts.append(inverse @ Vector(position))
        return index_of_key[key]

    faces, uvs, normals, smooth, material_index = [], [], [], [], []
    exceptions = {}
    for face, key, normal in entry["normal_exceptions"]:
        exceptions[(face, tuple(key))] = Vector(normal)
    for run in entry["faces"]:
        if run[0] == "s":
            for source_face in range(run[1], run[1] + run[2]):
                polygon = src["mesh"].polygons[source_face]
                loops = list(polygon.loop_indices)
                face_index = len(faces)
                faces.append([vertex_for_source(src["mesh"].loops[l].vertex_index) for l in loops])
                for l in loops:
                    u, v = src["uvs"][l]
                    uvs.append((u, 3 - v) if flip else (u, v))
                    key = src["keys"][src["mesh"].loops[l].vertex_index]
                    normals.append(exceptions.get((face_index, key), turn @ src["normals"][l]))
                smooth.append(True)
        else:
            saved = entry["free_faces"][run[1]]
            faces.append([vertex_for_position(c[0]) for c in saved["corners"]])
            for position, uv, normal in saved["corners"]:
                uvs.append(tuple(uv) if uv else (0.0, 0.0))
                normals.append(Vector(normal))
            smooth.append(saved["smooth"])
    mesh = bpy.data.meshes.new(entry["data_name"])
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    layer = mesh.uv_layers.new(name=entry["uv_name"] or "UVMap")
    layer.data.foreach_set("uv", [c for uv in uvs for c in uv])
    for name in entry["materials"]:
        mesh.materials.append(materials[name] if name else None)
    if entry["material_index"]:
        mesh.polygons.foreach_set("material_index", entry["material_index"])
    flat = set(entry["flat_faces"])
    mesh.polygons.foreach_set("use_smooth", [s and i not in flat for i, s in enumerate(smooth)])
    if entry["custom_normals"]:
        mesh.normals_split_custom_set([(to_local @ n).normalized() for n in normals])
    else:
        pairs = {frozenset((tuple(a), tuple(b))) for a, b in entry["sharp_edges_by_position"]}
        keys = [None] * len(verts)
        for key, i in index_of_key.items():
            keys[i] = key
        for i, s in index_of_src.items():
            keys[s] = src["keys"][i]
        sharp = mesh.attributes.new("sharp_edge", "BOOLEAN", "EDGE")
        sharp.data.foreach_set("value", [frozenset((keys[e.vertices[0]], keys[e.vertices[1]])) in pairs for e in mesh.edges])
    mesh.validate(clean_customdata=False)
    mesh.update()
    return mesh


def build_truck():
    """Replace the scene with the truck rebuilt from the FBX download and bm13_parts.json."""
    data = json.loads(PARTS.read_text(encoding="utf-8"))
    bpy.ops.wm.read_homefile(use_empty=True)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=str(ORIGINAL / "source" / data["fbx"]))
    bpy.context.view_layer.update()
    to_edm = Matrix(data["to_edm"])
    sources = {}
    for obj in [o for o in bpy.data.objects if o not in before]:
        name = obj.name.split(".")[0]
        if obj.type != "MESH" or name not in data["import_matrices"]:
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        if any(abs(a - b) > 1e-6 for row, saved in zip(obj.matrix_world, data["import_matrices"][name])
               for a, b in zip(row, saved)):
            raise RuntimeError(f"The FBX import of {name} moved: re-extract bm13_parts.json")
        unit = to_edm @ obj.matrix_world
        rotation = unit.to_3x3().normalized()
        mesh = obj.data
        positions = [unit @ v.co for v in mesh.vertices]
        sources[name] = {"object": obj, "mesh": mesh, "positions": positions, "keys": [grid_key(p) for p in positions],
                         "uvs": [tuple(d.uv) for d in mesh.uv_layers.active.data],
                         "normals": [rotation @ c.vector for c in mesh.corner_normals]}
        bpy.context.scene.collection.objects.unlink(obj)  # meshes stay as data, out of the scene

    for name in ("R242_BM_13_Katyusha_hull_0_albedo.png", "R242_BM_13_Katyusha_gun_0_albedo.png",
                 "R242_BM_13_Katyusha_turret_0_albedo.png"):
        write_png_rgb(ORIGINAL / "textures" / name, TEXTURES / name)  # opaque RGBA -> RGB, same pixels
    write_glb_base_color(ORIGINAL / "bm-13_katyusha_hd.glb", "chassis_0", TEXTURES / "bm13_chassis_glb_albedo.png")
    actions = build_actions(data["actions"])
    materials = {entry["name"]: build_material(entry, actions) for entry in data["materials"]}
    export = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export)
    for entry in data["objects"]:
        if entry["type"] == "LIGHT":
            light = bpy.data.lights.new(entry["light"]["data_name"], entry["light"]["type"])
            set_props(light, {k: v for k, v in entry["light"].items() if k not in ("type", "data_name", "action")})
            if entry["light"].get("action"):
                light.animation_data_create().action = actions[entry["light"]["action"]]
            obj = bpy.data.objects.new(entry["name"], light)
        elif "mesh" in entry:
            obj = bpy.data.objects.new(entry["name"], build_mesh(entry["mesh"], sources, materials))
            if entry["mesh"]["uv_rule"] == "flip3":
                obj["bm13_glb_uv_flipped"] = True  # GLB atlas origin is top-left
        elif "raw_mesh" in entry:
            raw = entry["raw_mesh"]
            mesh = bpy.data.meshes.new(raw["data_name"])
            mesh.from_pydata([tuple(v) for v in raw["verts"]], [], [tuple(f) for f in raw["faces"]])
            for name in raw["materials"]:
                mesh.materials.append(materials[name] if name else None)
            obj = bpy.data.objects.new(entry["name"], mesh)
        else:
            obj = bpy.data.objects.new(entry["name"], None)
            obj.empty_display_type = entry["empty"]["display_type"]
            obj.empty_display_size = entry["empty"]["display_size"]
        export.objects.link(obj)
        if entry["parent"]:
            obj.parent = bpy.data.objects[entry["parent"]]
            obj.parent_type = entry["parent_type"]
            obj.matrix_parent_inverse = Matrix(entry["matrix_parent_inverse"])
        obj.rotation_mode = entry["rotation_mode"]
        obj.matrix_basis = Matrix(entry["matrix_basis"])
        set_props(obj.EDMProps, entry["edm"])
        obj.hide_render = entry["hide_render"]
        if entry.get("action"):
            obj.animation_data_create().action = actions[entry["action"]]
    for source in sources.values():  # the FBX parts are no longer needed
        bpy.data.objects.remove(source["object"], do_unlink=True)
        bpy.data.meshes.remove(source["mesh"])
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, 200


build_truck()
scene = bpy.context.scene
scene.frame_set(100)
collection = bpy.data.collections.get("EXPORT")
if not collection:
    raise RuntimeError("The BM-13 source has no EXPORT collection")
for name in ("BM13_Body", "BM13_Shield_Fixed_Roof_Pins",
             "BM13_Shield_L_RoofPivot", "BM13_Shield_L_Upper",
             "BM13_Shield_L_LowerPivot", "BM13_Shield_L_Lower",
             "BM13_Shield_R_RoofPivot", "BM13_Shield_R_Upper",
             "BM13_Shield_R_LowerPivot", "BM13_Shield_R_Lower",
             "BM13_Shield_CenterLatch", "BM13_Shield_SmallCatch_Pivot",
             "BM13_Shield_SmallCatch_Arm", "BM13_Shield_Metal_Pin",
             "BM13_Headlamp_L_Lit", "BM13_Headlamp_R_Lit",
             "BM13_Taillamp_Lit", "BM13_Headlight_Spot_L",
             "BM13_Headlight_Spot_R", "BM13_Headlamp_Halo_L",
             "BM13_Headlamp_Halo_R", "BM13_Taillamp_Halo",
             "BM13_Crank_Elevation", "BM13_Crank_Elevation_Mesh",
             "BM13_Crank_Traverse", "BM13_Crank_Traverse_Mesh",
             "BM13_Launcher_Lever_Static", "CENTER_TOWER", "POINT_ROCKET_01"):
    if name not in collection.objects:
        raise RuntimeError(f"Missing BM-13 animated part/control: {name}")
if bpy.data.objects["BM13_Launcher_Lever_Static"].animation_data:
    raise RuntimeError("The long launcher-base lever must remain static")
if (bpy.data.objects["BM13_Shield_Fixed_Roof_Pins"].parent or
        bpy.data.objects["BM13_Shield_Fixed_Roof_Pins"].animation_data):
    raise RuntimeError("The roof hinge pins must remain fixed")
for side in ("L", "R"):
    roof = bpy.data.objects[f"BM13_Shield_{side}_RoofPivot"]
    if bpy.data.objects[f"BM13_Shield_{side}_Upper"].parent != roof:
        raise RuntimeError(f"The {side} upper shield must follow its roof hinge")
    for frame in (100, 200):
        scene.frame_set(frame)
        if frame == 100:
            hinge_center = roof.matrix_world.translation.copy()
            folded_angle = roof.matrix_world.to_quaternion().angle
        elif (roof.matrix_world.translation - hinge_center).length > 0.0001:
            raise RuntimeError(f"The {side} roof hinge moves between argument endpoints")
    if folded_angle < math.radians(120) or roof.matrix_world.to_quaternion().angle > math.radians(2):
        raise RuntimeError(f"The {side} shield must be folded at default and protective at red alert")
scene.frame_set(100)
catch = bpy.data.objects["BM13_Shield_SmallCatch_Pivot"]
for name in ("BM13_Shield_CenterLatch", "BM13_Shield_SmallCatch_Arm",
             "BM13_Shield_Metal_Pin"):
    if bpy.data.objects[name].parent != catch:
        raise RuntimeError(f"{name} must follow the left-side catch")
tower = bpy.data.objects["CENTER_TOWER"]
rocket_point = bpy.data.objects["POINT_ROCKET_01"]
if (tower.EDMProps.SPECIAL_TYPE != "CONNECTOR" or tower.parent or
        (tower.matrix_world.translation - bpy.data.objects["BM13_Aim_Azimuth"].matrix_world.translation).length > .001 or
        rocket_point.EDMProps.SPECIAL_TYPE != "CONNECTOR" or
        rocket_point.parent != bpy.data.objects["BM13_Aim_Elevation"] or
        (rocket_point.matrix_world.translation - Vector((-3.39, -.74, 2.31))).length > .001 or
        (rocket_point.matrix_world.to_3x3() @ Vector((1, 0, 0)) -
         Vector((.991445, 0, .130526))).length > .001 or
        (rocket_point.matrix_world.to_3x3() @ Vector((0, 1, 0)) -
         Vector((-.092296, .707107, .701057))).length > .001):
    raise RuntimeError("M-13 launch guide or weapon-station connector is missing or displaced")
rocket_positions = [
    (-.74, 2.31), (.74, 1.98), (.425, 2.31), (-.425, 1.98),
    (-.157, 2.31), (.157, 1.98), (1.007, 2.31), (-1.007, 1.98),
    (.74, 2.31), (-.74, 1.98), (-.425, 2.31), (.425, 1.98),
    (.157, 2.31), (-.157, 1.98), (-1.007, 2.31), (1.007, 1.98),
]
if len([ob for ob in collection.objects if ob.name.startswith("POINT_ROCKET_")]) != 16:
    raise RuntimeError("The BM-13 rack needs sixteen rocket guide connectors")
for index, (y, z) in enumerate(rocket_positions, 1):
    point = bpy.data.objects.get(f"POINT_ROCKET_{index:02d}")
    if (not point or point.name not in collection.objects or
            point.EDMProps.SPECIAL_TYPE != "CONNECTOR" or
            point.parent != bpy.data.objects["BM13_Aim_Elevation"] or
            (point.matrix_world.translation - Vector((-3.39, y, z))).length > .001 or
            (point.matrix_world.to_3x3() @ Vector((1, 0, 0)) -
             Vector((.991445, 0, .130526))).length > .001):
        raise RuntimeError(f"M-13 guide connector {index:02d} is missing or displaced")
for side in ("L", "R"):
    light = bpy.data.objects[f"BM13_Headlight_Spot_{side}"]
    halo = bpy.data.objects[f"BM13_Headlamp_Halo_{side}"]
    if (light.type != "LIGHT" or light.data.type != "SPOT" or
            light.EDMProps.LIGHT_POWER_ARG != 31 or
            (light.matrix_world.to_3x3() @ Vector((0, 0, -1))).x < .95 or
            halo.EDMProps.SPECIAL_TYPE != "FAKE_LIGHT" or
            bpy.data.objects[f"BM13_Headlamp_{side}_Lit"].EDMProps.EMISSIVE_ARG != 31):
        raise RuntimeError(f"The {side} headlamp must have a forward-facing Spot and halo")
if (bpy.data.objects["BM13_Taillamp_Halo"].EDMProps.SPECIAL_TYPE != "FAKE_LIGHT" or
        bpy.data.objects["BM13_Taillamp_Lit"].EDMProps.EMISSIVE_ARG != 30):
    raise RuntimeError("The rear lens needs its fake light")
for frame, on in ((0, False), (100, False), (200, True)):
    scene.frame_set(frame)
    for side in ("L", "R"):
        light = bpy.data.objects[f"BM13_Headlight_Spot_{side}"]
        halo = bpy.data.objects[f"BM13_Headlamp_Halo_{side}"]
        if (light.data.energy > 0) != on or (halo.EDMProps.ANIMATED_BRIGHTNESS > 0) != on:
            raise RuntimeError(f"The {side} headlamp needs argument 31 off/on keys")
    if (bpy.data.objects["BM13_Taillamp_Halo"].EDMProps.ANIMATED_BRIGHTNESS > 0) != on:
        raise RuntimeError("The rear halo needs argument 30 off/on keys")
    for name in ("BM13_Headlamp_Lit", "BM13_Taillamp_Lit"):
        shader = next(node for node in bpy.data.materials[name].node_tree.nodes
                      if node.bl_idname == "EdmDefaultShaderNodeType")
        if (shader.inputs["Emissive Value"].default_value > 0) != on:
            raise RuntimeError(f"The {name} emissive strength needs off/on keys")
scene.frame_set(100)
chassis_materials = {"BM13_EDM_chassis_0", "BM13_EDM_wheels_original_atlas"}
chassis_meshes = [ob for ob in collection.objects if ob.type == "MESH" and
                   any(slot.material and slot.material.name in chassis_materials
                       for slot in ob.material_slots)]
if len(chassis_meshes) != 17 or any(not ob.get("bm13_glb_uv_flipped")
                                       for ob in chassis_meshes):
    raise RuntimeError("The 17 BM-13 chassis/rim/tyre meshes need the GLB V-axis UV correction")
body = bpy.data.objects["BM13_Body"]
body_normals = edm_snippets.audit_custom_normals(objects=[body])["details"]
if (not body_normals or
        body_normals[0]["opposed"] > body_normals[0]["corners"] / 100):
    raise RuntimeError("The BM-13 body's exported custom normals must follow its face winding")
wheel_meshes = [ob for ob in collection.objects if ob.name.startswith(("BM13_Tire_", "BM13_Rim_"))]
if len(wheel_meshes) != 16:
    raise RuntimeError("The BM-13 needs all sixteen tyre and rim wheel meshes")
for ob in wheel_meshes:
    mesh = ob.data
    if len(mesh.materials) != 1 or mesh.materials[0].name != "BM13_EDM_wheels_original_atlas":
        raise RuntimeError(f"Wheel must use the original unlifted chassis atlas: {ob.name}")
    if mesh.has_custom_normals or any(
            mesh.corner_normals[loop].vector.dot(face.normal) < .75
            for face in mesh.polygons for loop in face.loop_indices):
        raise RuntimeError(f"Inverted or invalid wheel normals: {ob.name}")

expected_images = {
    "BM13_EDM_hull_0": "R242_BM_13_Katyusha_hull_0_albedo",
    "BM13_EDM_gun_0": "R242_BM_13_Katyusha_gun_0_albedo",
    "BM13_EDM_turret_0": "R242_BM_13_Katyusha_turret_0_albedo",
    "BM13_EDM_chassis_0": "bm13_chassis_glb_albedo",
    "BM13_EDM_wheels_original_atlas": "bm13_chassis_glb_albedo",
    "BM13_Headlamp_Lit": "R242_BM_13_Katyusha_hull_0_albedo",
    "BM13_Taillamp_Lit": "R242_BM_13_Katyusha_hull_0_albedo",
}
for material_name, stem in expected_images.items():
    material = bpy.data.materials.get(material_name)
    if not material or not material.use_nodes:
        raise RuntimeError(f"Missing EDM material: {material_name}")
    active = [node.image for node in material.node_tree.nodes
              if node.type == "TEX_IMAGE" and node.image and
               any(link.from_node == node and link.to_node.bl_idname ==
                   "EdmDefaultShaderNodeType" and link.to_socket.name == "Base Color"
                   for link in material.node_tree.links)]
    if len(active) != 1:
        raise RuntimeError(f"Expected one active EDM albedo in {material_name}")
    image = active[0]
    if (Path(image.name).stem.lower() != stem.lower() or
            Path(bpy.path.abspath(image.filepath)).stem.lower() != stem.lower() or
            not Path(bpy.path.abspath(image.filepath)).is_file()):
        raise RuntimeError(f"Incorrect or missing mounted image in {material_name}: "
                           f"{image.name} -> {image.filepath}")

halo_images = {
    "BM13_Headlamp_Halo": "bm13_lamp_halo_soft_white",
    "BM13_Taillamp_Halo": "bm13_lamp_halo_soft_red",
}
for material_name, stem in halo_images.items():
    material = bpy.data.materials.get(material_name)
    if not material or not material.use_nodes:
        raise RuntimeError(f"Missing EDM halo material: {material_name}")
    images = [node.image for node in material.node_tree.nodes
              if node.type == "TEX_IMAGE" and node.image and
              any(link.from_node == node and link.to_node.bl_idname ==
                  "EdmFakeOmniShaderNodeType" for link in material.node_tree.links)]
    if (len(images) != 1 or Path(images[0].name).stem.lower() != stem or
            Path(bpy.path.abspath(images[0].filepath)).stem.lower() != stem or
            not Path(bpy.path.abspath(images[0].filepath)).is_file()):
        raise RuntimeError(f"Missing or incorrect EDM halo texture: {material_name}")
for material_name in ("BM13_Headlamp_Lit", "BM13_Taillamp_Lit"):
    material = bpy.data.materials[material_name]
    if not (material.node_tree.animation_data and
            material.node_tree.animation_data.action):
        raise RuntimeError(f"The {material_name} emissive strength must be animated")

# The imported source and Blender-only AREA preview lights must not enter the
# EDM. Change only this in-memory background view layer; never save the blend.
layers = list(bpy.context.view_layer.layer_collection.children)
states = {layer.name: layer.exclude for layer in layers}
try:
    for layer in layers:
        layer.exclude = layer.name != "EXPORT"
    material_audit = edm_snippets.audit_materials(objects=collection.objects)
    texture_audit = edm_snippets.audit_textures(
        materials=[bpy.data.materials[name] for name in (*expected_images, *halo_images)],
        edm_only=True)
    if material_audit["counts"]["error"] or texture_audit["counts"]["error"]:
        raise RuntimeError(f"EDM source audit failed: {material_audit['issues']}, "
                           f"{texture_audit['issues']}")
    result = edm_snippets.smoke_test_export(str(EDM), overwrite=OVERWRITE)
    if result["result"] != "FINISHED" or result["preflight"]["counts"]["error"]:
        raise RuntimeError(f"EDM export failed: {result.get('error', result)}")
finally:
    for layer in layers:
        layer.exclude = states[layer.name]

digest = hashlib.sha256(EDM.read_bytes()).hexdigest()
print(f"BM-13 EDM: {EDM} ({EDM.stat().st_size} bytes, SHA256 {digest})")

# --- M-13 rocket, built from code --------------------------------------------------------------
# Dimensions follow the reference photos of a real M-13 (D:/Blender/Weapons/M-13 Rocket/original),
# scaled to the published 1.465 m length, 132 mm caliber and 300 mm fin span. Tail at X=0, nose
# along +X; fins at 0/90/180/270 degrees about X (the rack connectors roll them to 45 degrees).
# The two guide studs face -Y-Z, between two fins: the connectors turn them toward the rail.
M13_LENGTH = 1.465
M13_SEGMENTS = 32  # around the body
M13_RADIUS = 0.066
# Nose profile: (distance from the tip, radius) in metres, from the side-view outline.
M13_OGIVE = [(0.000, 0.0000), (0.000, 0.0085), (0.004, 0.0098), (0.007, 0.0102), (0.007, 0.0112), (0.026, 0.0118),
             (0.039, 0.0147), (0.045, 0.0163), (0.059, 0.0190), (0.071, 0.0217), (0.084, 0.0259), (0.097, 0.0298),
             (0.111, 0.0333), (0.123, 0.0368), (0.136, 0.0403), (0.149, 0.0438), (0.168, 0.0473), (0.188, 0.0515),
             (0.214, 0.0558), (0.240, 0.0593), (0.259, 0.0612), (0.292, 0.0647), (0.320, 0.0660)]
M13_BAND = (0.557, 0.583, 0.0690)       # coupling band: from, to (distance from tip), radius
M13_REAR_BAND = (1.228, 1.240, 0.0680)  # just in front of the fins
M13_SLEEVE_RADIUS = 0.0635              # tail sleeve behind the rear band
M13_NOZZLE_RADIUS = 0.0550              # open tail end, inner wall
M13_NOZZLE_DEPTH = 0.060
M13_HOLES = {"d": 0.600, "radius": 0.010, "spread": math.radians(34), "angle": math.radians(-45), "depth": 0.014}
M13_STUDS = {"d": (0.610, 1.165), "angle": math.radians(-135), "shaft": (0.0040, 0.011), "head": (0.0065, 0.0035)}
M13_FIN = {"root": M13_SLEEVE_RADIUS, "tip": 0.150, "x_lead": M13_LENGTH - 1.245, "corner": 0.024,
           "thickness": 0.002, "fold": (0.010, 0.014), "u_steps": 14, "v_steps": 5,
           "grooves": [(0.38, 0.030, 0.175), (0.74, 0.030, 0.175)], "groove_width": 0.012, "groove_depth": 0.0025}
M13_MATERIALS = {  # name: (constant base color, RoughMet texture)
    "M13_Dull_Nickel": ((0.205, 0.205, 0.155, 1.0), "m13_nickel_roughmet.png"),
    "M13_Collar_Steel": ((0.147, 0.133, 0.078, 1.0), "m13_collar_roughmet.png"),
    "M13_Dark_Oxidized": ((0.040, 0.047, 0.036, 1.0), "m13_oxidized_roughmet.png"),
    "M13_Interior_Steel": ((0.022, 0.025, 0.020, 1.0), "m13_interior_roughmet.png"),
}


def m13_x(d):
    """Distance from the nose tip -> X from the tail."""
    return M13_LENGTH - d


def m13_lathe(name, profile, materials, segments=M13_SEGMENTS, smooth_angle=35):
    """Revolve (x, r) points around X; r == 0 closes the end with a single pole vertex.

    `materials` is one material or one per profile segment. A profile closed at both ends is a
    solid: its normals are recalculated to face outward, end rings and steps included.
    """
    import bmesh
    if not isinstance(materials, (list, tuple)):
        materials = [materials] * (len(profile) - 1)
    slots = list(dict.fromkeys(materials))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rings = []
    for x, r in profile:
        if r == 0:
            rings.append([bm.verts.new((x, 0, 0))])
        else:
            rings.append([bm.verts.new((x, r * math.cos(2 * math.pi * i / segments), r * math.sin(2 * math.pi * i / segments)))
                          for i in range(segments)])
    length = max(x for x, _ in profile) - min(x for x, _ in profile) or 1
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(segments):
            j = (i + 1) % segments
            if len(a) == 1:
                verts = (a[0], b[j], b[i])
            elif len(b) == 1:
                verts = (a[i], a[j], b[0])
            else:
                verts = (a[i], a[j], b[j], b[i])
            face = bm.faces.new(verts)
            face.material_index = slots.index(materials[k])
            for loop in face.loops:
                u = (math.atan2(loop.vert.co.z, loop.vert.co.y) % (2 * math.pi)) / (2 * math.pi)
                if loop.vert.co.yz.length < 1e-9:
                    u = (i + 0.5) / segments
                loop[uv].uv = (u, (loop.vert.co.x - profile[0][0]) / length)
    if profile[0][1] == 0 and profile[-1][1] == 0:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for material in slots:
        mesh.materials.append(material)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(smooth_angle))
    return mesh


def m13_fin(name, material):
    """One fin in the X-Y plane (pointing to +Y): a pressed sheet with two grooves and a thicker root fold."""
    import bmesh
    f = M13_FIN
    nu, nv = f["u_steps"], f["v_steps"]
    spans = [f["root"] + (f["tip"] - f["root"]) * (v / nv) for v in range(nv + 1)]
    for frac, *_ in f["grooves"]:  # extra span lines at the groove edges keep their shape
        s = f["root"] + frac * (f["tip"] - f["root"])
        spans += [s - f["groove_width"] / 2, s, s + f["groove_width"] / 2]
    spans += [f["tip"] - f["corner"] * k for k in (0.5, 0.15)] + [f["root"] + f["fold"][1] * k for k in (0.3, 0.7)]
    spans = sorted(set(round(v, 5) for v in spans))
    c = f["corner"]

    def x_range(s):  # trailing edge at X=0, straight leading edge, rounded outer corners
        trail, lead = 0.0, f["x_lead"]
        if s > f["tip"] - c:
            k = c - math.sqrt(max(c * c - (s - (f["tip"] - c)) ** 2, 0.0))
            trail, lead = trail + k, lead - k
        return trail, lead

    def groove(x, s):
        depth = 0.0
        for frac, x0, x1 in f["grooves"]:
            s0 = f["root"] + frac * (f["tip"] - f["root"])
            half = f["groove_width"] / 2
            dist = math.hypot(max(x0 + half - x, 0, x - (x1 - half)), s - s0)
            if dist < half:
                depth = max(depth, f["groove_depth"] * 0.5 * (1 + math.cos(math.pi * dist / half)))
        return depth

    def thickness(s):
        fold_t, fold_w = f["fold"]
        k = max(0.0, 1 - (s - f["root"]) / fold_w)
        return f["thickness"] + (fold_t - f["thickness"]) * k * k

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = {}
    for side in (1, -1):
        for vi, s in enumerate(spans):
            x0, x1 = x_range(s)
            for ui in range(nu + 1):
                x = x0 + (x1 - x0) * ui / nu
                grid[side, vi, ui] = bm.verts.new((x, s, side * thickness(s) / 2 - groove(x, s)))

    def quad(verts):
        face = bm.faces.new(verts)
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x / 0.25, (loop.vert.co.y - f["root"]) / 0.1)

    for side in (1, -1):
        for vi in range(len(spans) - 1):
            for ui in range(nu):
                q = [grid[side, vi, ui], grid[side, vi, ui + 1], grid[side, vi + 1, ui + 1], grid[side, vi + 1, ui]]
                quad(q if side == 1 else q[::-1])
    last = len(spans) - 1
    rim = ([(0, ui) for ui in range(nu + 1)] + [(vi, nu) for vi in range(1, last + 1)] +
           [(last, ui) for ui in range(nu - 1, -1, -1)] + [(vi, 0) for vi in range(last - 1, 0, -1)])
    for (va, ua), (vb, ub) in zip(rim, rim[1:] + rim[:1]):
        quad([grid[1, va, ua], grid[-1, va, ua], grid[-1, vb, ub], grid[1, vb, ub]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(40))
    return mesh


def build_rocket():
    """Replace the scene with the M-13: its materials, render meshes and bounding box in EXPORT."""
    import bmesh
    bpy.ops.wm.read_homefile(use_empty=True)
    collection = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(collection)
    mats = {}
    for name, (color, roughmet) in M13_MATERIALS.items():
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        tree = material.node_tree
        tree.nodes.clear()
        shader = edm_snippets.create_material_node(material)
        shader.inputs["Base Color"].default_value = color
        image = bpy.data.images.load(str(TEXTURES / roughmet), check_existing=True)
        image.name = roughmet
        image.colorspace_settings.name = "Non-Color"
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        tree.links.new(node.outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
        tree.links.new(shader.outputs["BSDF"], tree.nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
        mats[name] = material
    nickel, collar = mats["M13_Dull_Nickel"], mats["M13_Collar_Steel"]
    dark, interior = mats["M13_Dark_Oxidized"], mats["M13_Interior_Steel"]

    def add(name, mesh, matrix=Matrix.Identity(4)):
        obj = bpy.data.objects.new(name, mesh)
        obj.matrix_world = matrix
        collection.objects.link(obj)
        return obj

    def radial(angle, x, distance):
        """Placement on the body surface: local +Z points outward at `angle` about X."""
        direction = Vector((0, math.cos(angle), math.sin(angle)))
        return Matrix.Translation(Vector((x, 0, 0)) + direction * distance) @ \
            direction.to_track_quat("Z", "X").to_matrix().to_4x4()

    b0, b1, band_r = M13_BAND
    r0, r1, rear_r = M13_REAR_BAND
    # The body is one closed solid from the nose tip around the tail to the nozzle bottom, so
    # every step (band edges, sleeve end) is a face with an outward normal and nothing is open.
    nose = [(m13_x(d), r) for d, r in M13_OGIVE]
    profile = nose + [
        (m13_x(b0), M13_RADIUS), (m13_x(b0), band_r), (m13_x(b1), band_r), (m13_x(b1), M13_RADIUS),
        (m13_x(r0), M13_RADIUS), (m13_x(r0), rear_r), (m13_x(r1), rear_r), (m13_x(r1), M13_SLEEVE_RADIUS),
        (0.0, M13_SLEEVE_RADIUS), (0.0, M13_NOZZLE_RADIUS), (M13_NOZZLE_DEPTH, M13_NOZZLE_RADIUS),
        (M13_NOZZLE_DEPTH, 0.0)]
    segment_materials = ([dark] * len(nose) + [collar] * 3 + [nickel] + [collar] * 3 +
                         [nickel] * 2 + [interior] * 2)
    body = add("M13_Body", m13_lathe("M13_Body", profile, segment_materials))

    # Two port holes: pockets cut into the solid body; their walls and floor take the cutter's
    # dark interior material.
    h = M13_HOLES
    cutters = []
    for sign in (-1, 1):
        angle = h["angle"] + sign * h["spread"] / 2
        cutter = bpy.data.meshes.new("M13_Hole_Cutter")
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=h["radius"], radius2=h["radius"],
                              depth=2 * h["depth"])
        bm.to_mesh(cutter)
        bm.free()
        cutter.materials.append(interior)
        cutters.append(add("M13_Hole_Cutter", cutter, radial(angle, m13_x(h["d"]), M13_RADIUS)))
    for cutter in cutters:
        modifier = body.modifiers.new("hole", "BOOLEAN")
        modifier.operation, modifier.solver, modifier.object = "DIFFERENCE", "EXACT", cutter
        modifier.material_mode = "TRANSFER"
    cut = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    body.modifiers.clear()
    old = body.data
    body.data, cut.name = cut, "M13_Body"
    bpy.data.meshes.remove(old)
    for cutter in cutters:
        mesh = cutter.data
        bpy.data.objects.remove(cutter, do_unlink=True)
        bpy.data.meshes.remove(mesh)

    # Two guide studs on one line.
    (shaft_r, shaft_l), (head_r, head_t) = M13_STUDS["shaft"], M13_STUDS["head"]
    for d, label in zip(M13_STUDS["d"], ("Front", "Rear")):
        stud = m13_lathe("M13_Stud", [(0.0, 0.0), (0.0, shaft_r), (shaft_l, shaft_r), (shaft_l, head_r),
                                      (shaft_l + head_t, head_r), (shaft_l + head_t, 0.0)], collar, segments=10)
        stud.transform(Matrix.Rotation(-math.pi / 2, 4, "Y"))
        surface = M13_SLEEVE_RADIUS if m13_x(d) < m13_x(r1) else M13_RADIUS
        add(f"M13_Stud_{label}", stud, radial(M13_STUDS["angle"], m13_x(d), surface - 0.002))

    fin = m13_fin("M13_Fin", nickel)
    for k in range(4):
        mesh = fin.copy()
        mesh.name = f"M13_Fin_{k + 1}"
        add(f"M13_Fin_{k + 1}", mesh, Matrix.Rotation(k * math.pi / 2, 4, "X"))
    bpy.data.meshes.remove(fin)

    bounds = bpy.data.objects.new("M13_Bounds", None)
    bounds.empty_display_type = "CUBE"
    bounds.location, bounds.scale = (M13_LENGTH / 2, 0, 0), (0.7825, 0.17, 0.17)  # one rocket plus margin
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"
    collection.objects.link(bounds)
    return collection


collection = build_rocket()
scene = bpy.context.scene
rocket_meshes = [ob for ob in collection.objects if ob.type == "MESH"]
if any(ob.parent or not ob.data.uv_layers for ob in rocket_meshes):
    raise RuntimeError("M-13 render meshes must be UV-mapped and unparented")
rocket_roughmet = {name: Path(file).stem for name, (_, file) in M13_MATERIALS.items()}
for material_name, stem in rocket_roughmet.items():
    material = bpy.data.materials[material_name]
    images = [node.image for node in material.node_tree.nodes
              if node.type == "TEX_IMAGE" and node.image and
              any(link.from_node == node and link.to_node.bl_idname ==
                  "EdmDefaultShaderNodeType" and
                  link.to_socket.name == "RoughMet (Non-Color)"
                  for link in material.node_tree.links)]
    if (len(images) != 1 or Path(images[0].name).stem.lower() != stem or
            Path(bpy.path.abspath(images[0].filepath)).stem.lower() != stem or
            not Path(bpy.path.abspath(images[0].filepath)).is_file() or
            images[0].colorspace_settings.name != "Non-Color"):
        raise RuntimeError(f"Missing or incorrect M-13 RoughMet image: {material_name}")
vertices = [ob.matrix_world @ vertex.co for ob in rocket_meshes for vertex in ob.data.vertices]
length = max(vertex.x for vertex in vertices) - min(vertex.x for vertex in vertices)
span = max(max(abs(vertex.y), abs(vertex.z)) for vertex in vertices) * 2
body = bpy.data.objects["M13_Body"]
tube_x = (m13_x(M13_REAR_BAND[0]) + .001, m13_x(M13_BAND[1]) - .001)  # motor tube between the bands
caliber = max((body.matrix_world @ vertex.co).yz.length for vertex in body.data.vertices
              if tube_x[0] < (body.matrix_world @ vertex.co).x < tube_x[1]) * 2
if any(abs(actual - target) > .001 for actual, target in
       ((length, 1.465), (span, .300), (caliber, .132))):
    raise RuntimeError("M-13 length, fin span, or caliber no longer matches its source dimensions")

layers = list(bpy.context.view_layer.layer_collection.children)
states = {layer.name: layer.exclude for layer in layers}
try:
    for layer in layers:
        layer.exclude = layer.name != "EXPORT"
    material_audit = edm_snippets.audit_materials(objects=collection.objects)
    texture_audit = edm_snippets.audit_textures(
        materials=[bpy.data.materials[name] for name in rocket_roughmet], edm_only=True)
    if material_audit["counts"]["error"] or texture_audit["counts"]["error"]:
        raise RuntimeError(f"M-13 material/texture audit failed: "
                           f"{material_audit['issues']}, {texture_audit['issues']}")
    result = edm_snippets.smoke_test_export(str(ROCKET_EDM), overwrite=OVERWRITE)
    if result["result"] != "FINISHED" or any(
            result["preflight"]["counts"][severity] for severity in ("error", "warning")):
        raise RuntimeError(f"M-13 EDM export failed: {result.get('error', result)}")
finally:
    for layer in layers:
        layer.exclude = states[layer.name]

digest = hashlib.sha256(ROCKET_EDM.read_bytes()).hexdigest()
print(f"M-13 EDM: {ROCKET_EDM} ({ROCKET_EDM.stat().st_size} bytes, SHA256 {digest})")
