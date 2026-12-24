"""Batch the procedural tractor or trailer scene and export it for build_semi.py."""
import math
import re
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

TEXTURES: Path  # Set by build_semi.py to the temporary texture staging directory.
skills = Path(__file__).resolve().parents[5] / "skills"
sys.path.insert(0, str(skills / "dcs-edm/scripts/blender"))
import edm_snippets as edm

ASSETS = {"GMC General": "FLAG_GMC_General", "Dorsey Drop Van": "FLAG_Dorsey"}


def export_material(source, cache):
    bs = next(n for n in source.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = tuple(bs.inputs["Base Color"].default_value)
    rough = bs.inputs["Roughness"].default_value
    metal = bs.inputs["Metallic"].default_value
    key = (source.name, color, rough, metal)
    if key in cache:
        return cache[key]
    name = "FLAG_" + re.sub(r"[^A-Za-z0-9]+", "_", source.name).strip("_")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    if source.name == "GMC cab glazing":
        shader = edm.create_material_node(mat, "EDM_Glass_Material")
        shader.glass_type = "GLASS_INSTRUMENTAL"
        shader.glass_transparency = "ALPHA_BLENDING"
        shader.glass_shadow_caster = "SHADOW_CASTER_NO"
        shared = Path(__file__).resolve().parents[2] / "Textures"
        for socket, stem in (("Diffuse Color (Dirt)", "kitt_glass_glass"),
                             ("Glass Color (Color Filter)", "kitt_glass_glass_filter"),
                             ("RoughMet (Non-Color)", "kitt_rm_glass")):
            node = mat.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = bpy.data.images.load(str(shared / (stem + ".png")), check_existing=True)
            if socket.startswith("RoughMet"):
                node.image.colorspace_settings.name = "Non-Color"
            mat.node_tree.links.new(node.outputs["Color"], shader.inputs[socket])
            if socket.startswith("Diffuse"):
                mat.node_tree.links.new(node.outputs["Alpha"], shader.inputs["Diffuse Alpha*"])
        out = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
        mat.node_tree.links.new(shader.outputs["BSDF"], out.inputs["Surface"])
        cache[key] = mat
        return mat
    shader = edm.create_material_node(mat)
    shader.inputs["Base Color"].default_value = color
    base = bs.inputs["Base Color"]
    if base.is_linked:
        texture = base.links[0].from_node
        if texture.type != "TEX_IMAGE" or not texture.image:
            raise ValueError(f"{source.name}: EDM needs a direct base-color image")
        filename = Path(bpy.path.abspath(texture.image.filepath, library=texture.image.library)).name
        resource = TEXTURES / filename
        if not resource.is_file() and not resource.with_suffix(".dds").is_file():
            raise FileNotFoundError(resource)
        albedo = mat.node_tree.nodes.new("ShaderNodeTexImage")
        albedo.image = texture.image
        mat.node_tree.links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
        if source.name == "flag_gmc_letters":
            shader.transparency = "Z_TEST"
            mat.node_tree.links.new(albedo.outputs["Alpha"], shader.inputs["Base Alpha*"])
    normals = {"flag_van_livery": "flag_van_rivets.png",
               "flag_dorsey_front_livery": "flag_dorsey_front_rivets.png",
               "flag_tractor_livery": "flag_cab_rivets.png"}  # the sleeper sides
    if source.name in normals:
        normal = mat.node_tree.nodes.new("ShaderNodeTexImage")
        normal.image = bpy.data.images.load(str(TEXTURES.parents[1] / "Livery" / normals[source.name]))
        normal.image.colorspace_settings.name = "Non-Color"
        uv = mat.node_tree.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "PanelRivets" if source.name == "flag_van_livery" else "UVMap"
        mat.node_tree.links.new(uv.outputs["UV"], normal.inputs["Vector"])
        mat.node_tree.links.new(normal.outputs["Color"], shader.inputs["Normal (Non-Color)"])
    if source.name in ("flag_road_tire", "flag_ramp_plate"):
        normal = mat.node_tree.nodes.new("ShaderNodeTexImage")
        normal.image = bpy.data.images.load(str(TEXTURES / (source.name + "_normal.dds")), check_existing=True)
        normal.image.colorspace_settings.name = "Non-Color"
        mat.node_tree.links.new(normal.outputs["Color"], shader.inputs["Normal (Non-Color)"])
        image = bpy.data.images.load(str(TEXTURES / (source.name + "_rm.dds")), check_existing=True)
        image.colorspace_settings.name = "Non-Color"
    else:
        image = bpy.data.images.new(mat.name + "_RM.png", width=4, height=4)
        image.colorspace_settings.name = "Non-Color"
        image.pixels[:] = (1, rough, metal, 1) * 16
        image.filepath_raw = str(TEXTURES / image.name)
        image.file_format = "PNG"
        image.save()
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    mat.node_tree.links.new(node.outputs["Color"], shader.inputs["RoughMet (Non-Color)"])
    out = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    cache[key] = mat
    return mat


def export_scene(filename, stage, rig=None):
    dg = bpy.context.evaluated_depsgraph_get()
    scene = bpy.data.scenes.new("EDM build")
    group = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(group)
    cache = {}
    # Snapshot instances first; changing the dependency graph in the
    # iterator would invalidate the evaluated object references.
    parts = [(i.object.original, i.matrix_world.copy()) for i in dg.object_instances
             if i.object.type in {"MESH", "FONT", "CURVE"}]
    facing = Matrix.Rotation(math.pi, 4, "Z")
    controls = rig(group) if rig else {}
    wheels = [k for k in controls if k.startswith("wheel_")]
    for index, (original, world) in enumerate(parts):
        ev = original.evaluated_get(dg)
        mesh = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
        mesh.transform(facing @ world)
        parent = None
        if controls:
            role = original.get("ramp_control", "body")
            if original.name.startswith(("Telescopic leg", "Landing foot")):
                role = "legs"
            elif original.name.startswith(("Road tire", "Rolled rim", "Bearing cap", "Lug nut", "Wheel vent")):
                point = mesh.vertices[0].co
                axle = min(wheels, key=lambda k: abs(controls[k][1].x-point.x))
                role = axle if controls[axle][1].y == 0 else f"wheel_1841_{1 if point.y > 0 else -1}"
            elif original.name.startswith("Windshield wiper"):
                role = f"wiper_{1 if mesh.vertices[0].co.y > 0 else -1}"
            elif original.name.startswith(("Axle tube", "Bogie", "Leaf spring", "Suspension", "Rear mud flap")):
                role = "unsprung"
            parent, pivot = controls[role]
            mesh.transform(Matrix.Translation(-pivot))
        mesh.update()
        for i, material in enumerate(list(mesh.materials)):
            mesh.materials[i] = export_material(material, cache)
        if not mesh.uv_layers:
            uv = mesh.uv_layers.new(name="UVMap")
            for face in mesh.polygons:
                # Project on the two axes that span this face.
                u, v = sorted(range(3), key=lambda j: abs(face.normal[j]))[:2]
                for loop in face.loop_indices:
                    co = mesh.vertices[mesh.loops[loop].vertex_index].co
                    uv.data[loop].uv = (co[u], co[v])
        obj = bpy.data.objects.new(f"FLAG_part_{index:04}", mesh)
        group.objects.link(obj)
        obj.parent = parent
        if "drive_shell" in original:
            shell_mesh = mesh.copy()
            shell_mesh.materials.clear()
            shell = bpy.data.objects.new(original["drive_shell"], shell_mesh)
            group.objects.link(shell)
            shell.parent = parent
            shell.EDMProps.SPECIAL_TYPE = "COLLISION_SHELL"
        obj.EDMProps.TWO_SIDED = original.name.startswith(
            ("Windshield •", "FLAG •", "Side skin •", "Muffler guard"))
    bpy.context.window.scene = scene
    bpy.context.view_layer.update()
    # Batch static geometry; retain separate backface settings for thin decals.
    batches = {}
    for obj in group.objects:
        if obj.type == "MESH" and obj.EDMProps.SPECIAL_TYPE != "COLLISION_SHELL":
            batches.setdefault((obj.parent, obj.EDMProps.TWO_SIDED), []).append(obj)
    for selected in batches.values():
        if len(selected) > 1:
            with bpy.context.temp_override(active_object=selected[0], selected_editable_objects=selected):
                bpy.ops.object.join()
    # Keep the modeled pivots in their construction coordinates. Move the
    # complete hierarchy together so local zero is the closed body's midpoint.
    offset_x = 0.0
    if filename in ("FLAG_GMC_General", "FLAG_Dorsey"):
        tractor = filename == "FLAG_GMC_General"
        scale = 12.192 / 1321
        center = (1195+1916)/2 if tractor else (91+1412)/2
        offset_x = ((1841 if tractor else 1323) - center) * scale
        roots = [obj for obj in group.objects if obj.parent is None]
        assembly = bpy.data.objects.new("Vehicle_assembly", None)
        group.objects.link(assembly)
        assembly.location.x = offset_x
        for obj in roots:
            obj.parent = assembly
    bpy.context.view_layer.update()
    corners = []
    for frame in ((0, 100, 135, 165, 175, 200) if rig else (100,)):
        scene.frame_set(frame)
        corners.extend(o.matrix_world @ Vector(v) for o in group.objects
                       if o.type == "MESH" for v in o.bound_box)
    scene.frame_set(100)
    low, high = (Vector([fn(v[j] for v in corners) for j in range(3)]) for fn in (min, max))
    edm.scaffold_bounds(group, "FLAG_bounds", {"center": (low + high) / 2, "size": high - low})
    # DCS tow joints use these exact connector names. Source elevation p=1323
    # is the fifth wheel / kingpin.
    if filename in ("FLAG_GMC_General", "FLAG_Dorsey"):
        tractor = filename == "FLAG_GMC_General"
        scale = 12.192 / 1321
        joint = bpy.data.objects.new("master_coupler_point" if tractor else "slave_coupler_point", None)
        group.objects.link(joint)
        # At exactly x=0 DCS attaches the parked trailer upside down. A 1 cm
        # forward offset stays within the kingpin and gives an upright start.
        joint.location = (offset_x + ((1323-1841)*scale if tractor else 0.01), 0, (500-359)*scale)
        # Match the stock TZ-22 coupling frames: local Z points up in DCS.
        joint.rotation_euler.x = -math.pi / 2
        joint.EDMProps.SPECIAL_TYPE = "CONNECTOR"
    path = stage / (filename + ".edm")
    checks = edm.preflight_export(str(path))
    if not checks["ready"]:
        raise RuntimeError(checks)
    result = bpy.ops.edm.export(filepath=str(path), check_existing=False)
    if result != {"FINISHED"} or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Export failed: {filename}: {result}")
    print(f"Built {filename} from {len(parts)} parts; {len(cache)} materials")
