"""Build the Debug Mod cockpit, canopy, and clickable test controls.

Skills: dcs-edm (references/number-type-glass.md, references/cockpit-lighting-and-mirrors.md), dcs-cockpit (clickables, gauges), dcs-indicator (three-connector displays).

Run from the repository root with Blender 4.5 and the ED exporter enabled:
    blender -b --python Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit.py
or in Blender's Python console / MCP:
    import runpy; runpy.run_path('<OPSDCS_ROOT>/Mods/aircraft/debug-mod/Cockpit/Shape/Sources/build_debug_cockpit.py')

This script is the only source: it replaces the open scene, regenerates the
canopy, mirror and kneeboard placeholder textures, and overwrites
Cockpit/Shape/cockpit_debug-mod.edm. DEBUG_COCKPIT_STAGE_EDM=<path> exports to
a new file instead. Argument numbers come from build_debug_args.py, which
writes Cockpit/Scripts/argument_defs.lua after the export. Cockpit textures go to Cockpit/Textures (mounted by
entry.lua). Label textures (cockpit_debug-mod_{front-panel,wall-left,
wall-right}.png) are hand-edited: the build creates them only when missing and
writes Sources/label_guides/layout.json for build_debug_cockpit_label_guides.py.

Blender +X is aircraft forward, +Y left, +Z up. The cockpit model's origin is
the eye reference; the opaque sill at Z=-1.07 corresponds to the exterior
fuselage top (Z=2.13) below Views.lua's 3.2 m CockpitLocalPoint.
"""

import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector


SOURCE = Path(__file__).resolve().parent
SHAPE = SOURCE.parent                      # Cockpit/Shape, mounted by entry.lua
TEXTURES = SHAPE.parent / "Textures"       # Cockpit/Textures, mounted by entry.lua
EDM = SHAPE / "cockpit_debug-mod.edm"      # = mainpanel_init.lua shape_name
BASE = TEXTURES / "cockpit_debug-mod_canopy-glass-base.png"
FILTER = TEXTURES / "cockpit_debug-mod_canopy-glass-filter.png"
NORMAL = TEXTURES / "cockpit_debug-mod_canopy-glass-normal.png"
# Blender preview/export placeholder; the cockpit livery supplies mfd3 in DCS.
KNEEBOARD_BASE = SOURCE / "cockpit_debug-mod_kneeboard-blank.png"
SILVER_BASE = TEXTURES / "cockpit_debug-mod_mirror-silver.png"
SILVER_ROUGHMET = TEXTURES / "cockpit_debug-mod_mirror-silver-roughmet.png"
ROOT = Path(os.environ.get("OPSDCS_ROOT", str(SOURCE.parents[5])))
sys.path.insert(0, str(ROOT / "skills/dcs-edm/scripts/blender"))
sys.path.insert(0, str(SOURCE))
import edm_snippets
import build_debug_args as args  # argument numbers; writes Cockpit/Scripts/argument_defs.lua


# Material and mesh helpers.
def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat)
    node.inputs["Base Color"].default_value = (*color, 1)
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (*color, 1)
    return mat


def mesh_object(collection, name, vertices, faces, mat):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(mat)
    data.uv_layers.new(name="UVMap")
    data.update()
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    return obj


def box(collection, name, center, size, mat):
    x, y, z = center
    dx, dy, dz = (v / 2 for v in size)
    vertices = [(x + i * dx, y + j * dy, z + k * dz)
                for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh_object(collection, name, vertices, faces, mat)


def cylinder_x(collection, name, center, radius, length, mat, sides=16):
    x, y, z = center
    vertices = [(x + sign * length / 2,
                 y + radius * math.cos(i * 2 * math.pi / sides),
                 z + radius * math.sin(i * 2 * math.pi / sides))
                for sign in (-1, 1) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces.extend((i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
                 for i in range(sides))
    return mesh_object(collection, name, vertices, faces, mat)


def cylinder_y(collection, name, center, radius, length, mat, sides=24):
    x, y, z = center
    vertices = [(x + radius * math.sin(i * 2 * math.pi / sides),
                 y + sign * length / 2,
                 z + radius * math.cos(i * 2 * math.pi / sides))
                for sign in (-1, 1) for i in range(sides)]
    faces = [tuple(reversed(range(sides))), tuple(range(sides, 2 * sides))]
    faces.extend((i, (i + 1) % sides, (i + 1) % sides + sides, i + sides)
                 for i in range(sides))
    return mesh_object(collection, name, vertices, faces, mat)


# Connector Empty; displays and mirror cameras anchor on these.
def indicator_connector(collection, name, position):
    connector = bpy.data.objects.new(name, None)
    collection.objects.link(connector)
    connector.location = position
    connector.empty_display_type = "PLAIN_AXES"
    connector.empty_display_size = .025
    connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"


GAUGE_RADIUS = .072


# Wall gauges: (name, x, y, z, argument, side sign); two rows of five per wall.
def gauge_layout():
    signs = {"Left": 1, "Right": -1}
    heights = {"Upper": -1.30, "Lower": -1.49}
    for side, row, index, argument in args.gauge_pointers():
        sign = signs[side]
        yield (f"Gauge_{side}_{row}_{index + 1}", 1.48 - index * .262,
               sign * 1.031, heights[row], argument, sign)


# Three-connector MFD faces and gauge pointers (build_debug_args.GAUGE_ROWS).
def displays_and_gauges(collection, black, dial, pointer):
    # The three points define each indicator's centre, down and right axes.
    # From the seat (+X forward), screen-right is aircraft -Y.
    # Three independent 39 cm faces meet edge-to-edge as one wide display.
    for side, y in (("Left", .39), ("Center", 0), ("Right", -.39)):
        box(collection, f"MFD_{side}_Background", (1.675, y, -.88),
            (.05, .39, .39), black)
        indicator_connector(collection, f"PNT_MFD_{side}_CENTER", (1.644, y, -.88))
        indicator_connector(collection, f"PNT_MFD_{side}_DOWN", (1.644, y, -1.055))
        indicator_connector(collection, f"PNT_MFD_{side}_RIGHT", (1.644, y - .175, -.88))

    # Two straight rows of five on each inward-facing wall.
    for name, x, y, z, argument, sign in gauge_layout():
        cylinder_y(collection, f"{name}_Dial", (x, y, z), GAUGE_RADIUS, .016, dial)
        # The tip is at twelve o'clock at neutral. Keep the pointer
        # just inside the cabin from the dial's front surface.
        tip_y = y - sign * .014
        hand = box(collection, f"{name}_Pointer", (x, tip_y, z + .029),
                   (.009, .005, .056), pointer)
        keys = {step / 4: tuple(Quaternion(Vector((0, 1, 0)),
                                          math.radians(90 * step)))
                for step in range(-4, 5)}
        edm_snippets.scaffold_argument(
            collection, f"CTRL_{name}", argument,
            f"{name}_Pointer", "rotation_quaternion", keys,
            pivot_world=(x, tip_y, z), children=(hand,))


# Front panel face (pilot side) and control blocks.
PANEL_FACE_X = 1.71
# One block of 3 columns per MFD; +Y is screen-left, so column 1 is leftmost.
CONTROL_BLOCKS = tuple((block, y, args.FRONT_PANEL_BLOCKS[block])
                       for block, y in (("L", .39), ("C", 0), ("R", -.39)))
CONTROL_COLUMNS = (.12, 0, -.12)
# Rows top to bottom: switches, three button rows, rotaries.
CONTROL_ROWS = (("Switch", -1.27), ("Button", -1.37), ("Button", -1.47),
                ("Button", -1.57), ("Rotary", -1.67))


# One clickable control: PNT_<block>_<kind>_<n> on its own cockpit argument.
def test_control(collection, kind, label, argument, y, z, charcoal, trim):
    if kind == "Button":
        center = (PANEL_FACE_X - .0125, y, z)
        moving = cylinder_x(collection, label, center, .018, .025, charcoal)
        prop = "location"
        keys = {-1: (0, 0, 0), 0: (0, 0, 0), 1: (.015, 0, 0)}
        pivot, connector_x, scale = center, center[0], (.015, .02, .02)
    elif kind == "Switch":
        # The lever hinges at the panel, so its free end swings sideways.
        moving = box(collection, label, (PANEL_FACE_X - .025, y, z),
                     (.05, .0075, .0075), charcoal)
        prop = "rotation_quaternion"
        keys = {v: tuple(Quaternion(Vector((0, 0, 1)), math.radians(v * 28)))
                for v in (-1, 0, 1)}
        pivot, connector_x, scale = (PANEL_FACE_X, y, z), PANEL_FACE_X - .025, (.0275, .006, .006)
    else:
        center = (PANEL_FACE_X - .0125, y, z)
        moving = cylinder_x(collection, label, center, .023, .025, charcoal)
        prop = "rotation_quaternion"
        keys = {v: tuple(Quaternion(Vector((1, 0, 0)), math.radians(v * 90)))
                for v in (-1, 0, 1)}
        pivot, connector_x, scale = center, center[0] - .0045, (.015, .025, .025)
    result = edm_snippets.scaffold_clickable(
        moving, collection, f"CTRL_{label}", f"PNT_{label}",
        argument, label, prop, keys,
        pivot_world=pivot, connector_world=(connector_x, y, z),
        connector_rotation=(0, 0, 0, 1))
    # Display size is viewport-only; make its unit cube show the exported scale.
    connector = bpy.data.objects[result["connector"]]
    connector.empty_display_size = 1.0
    connector.scale = scale
    if kind == "Rotary":
        index_mark = box(collection, f"{label}_Index",
                         (PANEL_FACE_X - .0265, y, z + .0155), (.004, .004, .009), trim)
        world = index_mark.matrix_world.copy()
        index_mark.parent = bpy.data.objects[result["control"]]
        index_mark.matrix_world = world


# Clickable controls below each MFD (args.FRONT_PANEL_BLOCKS):
# block base + 0..2 switches, + 3..11 buttons (row-major), + 12..14 rotaries.
def control_layout():
    """Yield (label, kind, argument, y, z) for every front-panel control."""
    for block, block_y, base in CONTROL_BLOCKS:
        counts = {"Switch": 0, "Button": 0, "Rotary": 0}
        offsets = {"Switch": 0, "Button": 3, "Rotary": 12}
        for kind, z in CONTROL_ROWS:
            for column_y in CONTROL_COLUMNS:
                argument = base + offsets[kind] + counts[kind]
                counts[kind] += 1
                yield f"{block}_{kind}_{counts[kind]}", kind, argument, block_y + column_y, z


def test_controls(collection, charcoal, trim):
    expected = {label: argument for label, _, argument in args.front_panel_controls()}
    if {label: argument for label, _, argument, _, _ in control_layout()} != expected:
        raise RuntimeError("Front panel arguments differ from build_debug_args.py")
    box(collection, "Test_Control_Panel", (1.76, 0, -1.48),
        (.10, 1.65, .58), trim)
    for label, kind, argument, y, z in control_layout():
        test_control(collection, kind, label, argument, y, z, charcoal, trim)


# Two-sided quad with 0..1 UVs; used for glass, mirrors, and the kneeboard.
def pane(collection, name, vertices, mat, mirror_u=False):
    obj = mesh_object(collection, name, vertices, [(0, 1, 2, 3)], mat)
    obj.EDMProps.TWO_SIDED = True
    uv = ((0, 0), (1, 0), (1, 1), (0, 1))
    if mirror_u:
        uv = tuple((1 - u, v) for u, v in uv)
    for polygon in obj.data.polygons:
        for loop_index in polygon.loop_indices:
            vert_index = obj.data.loops[loop_index].vertex_index
            obj.data.uv_layers.active.data[loop_index].uv = uv[vert_index]
    return obj


# Generated canopy textures, saved as PNG.
def uniform_image(path, color):
    assert path.parent.is_dir()
    img = (bpy.data.images.load(str(path), check_existing=True) if path.exists() else
           bpy.data.images.new(path.stem, width=32, height=32, alpha=True))
    if tuple(img.size) != (32, 32):
        raise ValueError(f"Unexpected existing canopy texture size: {path}")
    img.pixels[:] = tuple(color) * (32 * 32)
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    return img


def canopy_normal_image(path):
    """Flat tangent normal: plain glass without scratches. Add (cx, cy, radius, amplitude)
    entries to `bumps` for visible arcs when testing normal sampling."""
    assert path.parent.is_dir()
    side = 256
    img = (bpy.data.images.load(str(path), check_existing=True) if path.exists() else
           bpy.data.images.new(path.stem, width=side, height=side, alpha=True))
    if tuple(img.size) != (side, side):
        raise ValueError(f"Unexpected existing canopy normal texture size: {path}")
    img.colorspace_settings.name = "Non-Color"
    bumps = ()
    heights = []
    for row in range(side):
        y = (row + .5) / side
        for col in range(side):
            x = (col + .5) / side
            height = sum(amplitude * math.exp(-((math.hypot(x - cx, y - cy) - radius) / .018) ** 2)
                         for cx, cy, radius, amplitude in bumps)
            heights.append(height)
    pixels = []
    for row in range(side):
        for col in range(side):
            left = heights[row * side + max(0, col - 1)]
            right = heights[row * side + min(side - 1, col + 1)]
            below = heights[max(0, row - 1) * side + col]
            above = heights[min(side - 1, row + 1) * side + col]
            nx = -(right - left) * side / 2
            ny = -(above - below) * side / 2
            length = math.sqrt(nx * nx + ny * ny + 1)
            pixels.extend((.5 + .5 * nx / length, .5 + .5 * ny / length,
                           .5 + .5 / length, 1))
    img.pixels[:] = pixels
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    return img


# Cockpit glass: image-backed Diffuse Color (Dirt) and Diffuse Alpha*, color filter, normal.
def glass_material():
    mat = bpy.data.materials.new("Canopy_Cockpit_Glass")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat, "EDM_Glass_Material")
    enum = lambda prop, label: next(i.identifier for i in node.bl_rna.properties[prop].enum_items
                                    if i.name.strip().lower() == label.lower())
    node.glass_type = enum("glass_type", "Cockpit")
    node.glass_transparency = enum("glass_transparency", "Alpha Blending")
    node.glass_shadow_caster = enum("glass_shadow_caster", "NO")
    node.inputs["Opacity Value"].default_value = .35

    base = mat.node_tree.nodes.new("ShaderNodeTexImage")
    base.image = uniform_image(BASE, (.035, .055, .075, .12))
    filt = mat.node_tree.nodes.new("ShaderNodeTexImage")
    filt.image = uniform_image(FILTER, (.85, .92, 1.0, 1.0))
    normal = mat.node_tree.nodes.new("ShaderNodeTexImage")
    normal.image = canopy_normal_image(NORMAL)
    mat.node_tree.links.new(base.outputs["Color"], node.inputs["Diffuse Color (Dirt)"])
    mat.node_tree.links.new(base.outputs["Alpha"], node.inputs["Diffuse Alpha*"])
    mat.node_tree.links.new(filt.outputs["Color"], node.inputs["Glass Color (Color Filter)"])
    mat.node_tree.links.new(normal.outputs["Color"], node.inputs["Normal/Scratches (Non-Color)"])
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (.12, .17, .22, .12)
    return mat, (base.image, filt.image, normal.image)


def kneeboard_material():
    # The cockpit livery replaces this diffuse slot with DCS's "mfd3" map.
    mat = bpy.data.materials.new("Kneeboard_Page")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat)
    image_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    image_node.image = uniform_image(KNEEBOARD_BASE, (.17, .18, .16, 1))
    mat.node_tree.links.new(image_node.outputs["Color"], node.inputs["Base Color"])
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
    return mat, image_node.image


def mirror_material(name):
    # The exporter writes mirror_texture; the cockpit livery replaces this
    # material's diffuse slot with a DCS runtime mirrorsN texture.
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat, "EDM_Mirror_Material")
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["Surface"], output.inputs["Surface"])
    mat.diffuse_color = (.55, .60, .65, 1)
    return mat


def silver_mirror_material():
    # Static brushed-metal substitute for the centre mirror when its camera is off.
    size = 128
    base_pixels, roughmet_pixels = [], []
    for row in range(size):
        for col in range(size):
            u, v = col / (size - 1), row / (size - 1)
            # Baked soft highlights keep the inactive surface mirror-like even
            # where cockpit IBL supplies no useful environment reflection.
            sky = .13 * math.exp(-((v - .69) / .22) ** 2)
            band = .24 * math.exp(-((v - (.38 + .10 * u)) / .095) ** 2)
            glint = .32 * math.exp(-((u - (.74 - .22 * v)) / .09) ** 2)
            edge = .12 * (2 * u - 1) ** 2
            silver = .64 + sky + band + glint - edge
            base_pixels.extend((min(silver * .94, 1), min(silver * .98, 1),
                                min(silver * 1.02, 1), 1))
            # DCS RoughMet: R=AO, G=roughness, B=metallic.
            roughmet_pixels.extend((1, .09, .95, 1))

    def texture(path, pixels, color_space=None):
        if path.exists():
            image = bpy.data.images.load(str(path), check_existing=True)
            if tuple(image.size) != (size, size):
                raise ValueError(f"Unexpected existing silver mirror texture size: {path}")
        else:
            image = bpy.data.images.new(path.stem, width=size, height=size, alpha=True)
        if color_space:
            image.colorspace_settings.name = color_space
        image.pixels[:] = pixels
        image.filepath_raw = str(path)
        image.file_format = "PNG"
        image.save()
        return image

    mat = bpy.data.materials.new("DebugCenterMirrorSilver")
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat, "EDM_Default_Material")
    base = mat.node_tree.nodes.new("ShaderNodeTexImage")
    base.image = texture(SILVER_BASE, base_pixels)
    roughmet = mat.node_tree.nodes.new("ShaderNodeTexImage")
    roughmet.image = texture(SILVER_ROUGHMET, roughmet_pixels, "Non-Color")
    mat.node_tree.links.new(base.outputs["Color"], node.inputs["Base Color"])
    mat.node_tree.links.new(roughmet.outputs["Color"], node.inputs["RoughMet (Non-Color)"])
    mat.node_tree.links.new(base.outputs["Color"], node.inputs["Emissive"])
    node.inputs["Emissive Value"].default_value = .32
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
    mat.diffuse_color = (.63, .66, .69, 1)
    return mat, (base.image, roughmet.image)


# Centre mirror tilt (args.MIRROR_TILT), side mirror yaw (args.MIRROR_YAW), camera connectors.
def canopy_mirror(collection, frame, mirrors, silver):
    def face(name, center, width, height, mirror, yaw=0, tilt=0,
             rim=.04, thickness=.055, gap=.006):
        centre = Vector(center)
        orientation = (Quaternion(Vector((0, 0, 1)), math.radians(yaw)) @
                       Quaternion(Vector((0, 1, 0)), math.radians(tilt)))
        normal = orientation @ Vector((-1, 0, 0))
        frame_centre = centre - normal * (thickness / 2 + gap)
        surround = box(collection, f"{name}_Frame", frame_centre,
                       (thickness, width + rim, height + rim), frame)
        surround.data.transform(Matrix.Translation(-frame_centre))
        surround.location = frame_centre
        surround.rotation_mode = "QUATERNION"
        surround.rotation_quaternion = orientation
        points = [centre + orientation @ Vector((0, y, z))
                  for y, z in ((width / 2, -height / 2), (-width / 2, -height / 2),
                               (-width / 2, height / 2), (width / 2, height / 2))]
        # mirrorsN is an unflipped rear-camera image: its left edge shows
        # aircraft right. Flip U so the face reads as a reflection.
        surface = pane(collection, f"{name}_Surface", points, mirror, mirror_u=True)
        surface.EDMProps.TWO_SIDED = False
        surface.data.transform(Matrix.Translation(-centre))
        surface.location = centre
        return surround, surface, normal, orientation

    def camera_connector(name, position, orientation):
        indicator_connector(collection, name, position)
        connector = bpy.data.objects[name]
        connector.rotation_mode = "QUATERNION"
        connector.rotation_quaternion = orientation
        return connector

    # Hinge the complete upper mirror at its lower edge. Both material meshes
    # share the same EDM argument so the reflection cannot clip the surround.
    centre = (1.955, 0, .185)
    rim = .035
    surround, surface, _, orientation = face(
        "Canopy_Centre_Mirror", centre, .72, .24, mirrors["Center"],
        rim=rim, thickness=.04, gap=.005)
    surface.name = "DebugCenterMirrorSurface"
    surface.data.name = surface.name
    silver_surface = surface.copy()
    silver_surface.data = surface.data.copy()
    silver_surface.name = "DebugCenterMirrorSilverSurface"
    silver_surface.data.name = silver_surface.name
    silver_surface.data.materials.clear()
    silver_surface.data.materials.append(silver)
    collection.objects.link(silver_surface)
    centre_connector = camera_connector("DebugCenterMirrorCamera", centre, orientation)
    tilt_keys = {position: tuple(Quaternion(Vector((0, 1, 0)),
                                             math.radians(degrees)))
                 for position, degrees in ((-1, 0), (0, -16), (1, -32))}
    result = edm_snippets.scaffold_argument(
        collection, "CTRL_Canopy_Centre_Mirror_Tilt", args.MIRROR_TILT,
        "Canopy_Centre_Mirror_Tilt", "rotation_quaternion", tilt_keys,
        pivot_world=(centre[0], centre[1], centre[2] - (.24 + rim) / 2))
    control = bpy.data.objects[result["object"]]
    # Parent at the vertical pose (argument -1 / frame 0). The children already
    # have centred mesh coordinates; keep their original world transforms while
    # the pivot rotates. Parenting at an unevaluated pose moves them to (0,0,0).
    scene = bpy.context.scene
    scene.frame_set(0)
    for child in (surround, surface, silver_surface, centre_connector):
        original = child.matrix_world.copy()
        child.parent = control
        child.matrix_parent_inverse = control.matrix_world.inverted()
        bpy.context.view_layer.update()
        if max(abs(child.matrix_world[i][j] - original[i][j])
               for i in range(4) for j in range(4)) > 1e-4:
            raise RuntimeError(f"Mirror parent changed {child.name} at its vertical pose")
    # Silver fallback only near the -1 end stop: the Lua mirror view enables above -0.95.
    edm_snippets.key_argument(surface, args.MIRROR_TILT, "Centre_Mirror_Reflection_Visible",
                              "VISIBLE", {-1: False, -.95: False, -.94: True, 1: True})
    edm_snippets.key_argument(silver_surface, args.MIRROR_TILT, "Centre_Mirror_Silver_Visible",
                              "VISIBLE", {-1: True, -.95: True, -.94: False, 1: False})

    # Side mirrors mount on short braces at the front canopy posts, behind
    # the reflective face. They sit just outside the windshield side rails.
    for name, sign, yaw in (("Left", 1, 25), ("Right", -1, -25)):
        mirror_centre = Vector((1.80, sign * 1.63, -.75))
        surround, surface, normal, orientation = face(
            f"Canopy_{name}_Mirror", mirror_centre, .35, .13, mirrors[name],
            yaw=yaw, tilt=-12, rim=.045)
        surface.name = f"Debug{name}MirrorSurface"
        surface.data.name = surface.name
        connector = camera_connector(f"Debug{name}MirrorCamera", mirror_centre, orientation)
        # Rotary 2 yaws both side mirrors about their own Z axes. The
        # reflective face, frame, and view camera must follow the same pivot.
        scene.frame_set(100)
        yaw_keys = {value: tuple(Quaternion(Vector((0, 0, 1)),
                                            math.radians(sign * value * 18)))
                    for value in (-1, 0, 1)}
        edm_snippets.scaffold_argument(
            collection, f"CTRL_Canopy_{name}_Mirror_Yaw", args.MIRROR_YAW,
            f"Canopy_{name}_Mirror_Yaw", "rotation_quaternion", yaw_keys,
            pivot_world=mirror_centre, children=(surround, surface, connector))
        # The inner frame edge is 0.29 m outside the post. End the brace on
        # its back, not through the reflecting plane.
        post = Vector((2.06, sign * 1.165, -.86))
        frame_back = mirror_centre - normal * .13 + Vector((0, -sign * .21, -.015))
        direction = frame_back - post
        support_centre = (post + frame_back) / 2
        support = box(collection, f"Canopy_{name}_Mirror_Support", support_centre,
                      (.032, direction.length, .032), frame)
        support.data.transform(Matrix.Translation(-support_centre))
        support.location = support_centre
        support.rotation_mode = "QUATERNION"
        support.rotation_quaternion = direction.to_track_quat("Y", "Z")


def kneeboard_page(collection, frame, page):
    # Physical page on the floor aft of the rudder bar, tilted up toward the eye.
    # Its placeholder diffuse texture is replaced with "mfd3" by the cockpit livery.
    # y+ is screen-left from the pilot's seat.
    width, height, tilt = .22, .27, math.radians(38)
    up = Vector((math.cos(tilt), 0, math.sin(tilt)))      # page bottom -> top
    normal = Vector((-math.sin(tilt), 0, math.cos(tilt)))  # toward the pilot
    left = Vector((0, 1, 0))
    bottom = Vector((1.044, 0, -1.78))                     # bottom-edge centre
    corners = [bottom + left * width / 2, bottom - left * width / 2,
               bottom - left * width / 2 + up * height, bottom + left * width / 2 + up * height]
    pane(collection, "Kneeboard_Page", [tuple(v) for v in corners], page)
    # Frame slab behind the page, 12 mm border.
    centre = bottom + up * height / 2 - normal * .013
    half = (up * (height / 2 + .012), left * (width / 2 + .012), normal * .009)
    vertices = [tuple(centre + i * half[0] + j * half[1] + k * half[2])
                for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1),
             (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    # (up, left, normal) is right-handed like (x, y, z), so box() winding applies.
    return mesh_object(collection, "Kneeboard_Frame", vertices, faces, frame)


# Label plates: textured quads 0.5 mm in front of the wall inner faces and the
# front panel face, for hand-painted labels. Textures are 1 px per mm (1000 px/m)
# and are created only when missing; an existing (edited) PNG is never overwritten.
# label_guides/layout.json lists every control/gauge footprint in pixels;
# build_debug_cockpit_label_guides.py turns it into transparent guide overlays.
LABEL_PX_PER_M = 1000
LABEL_GUIDES = SOURCE / "label_guides"


def label_plates(tub_color, panel_color):
    """(name, texture, bottom-left origin, right axis, width, height, linear color).
    Right is the viewer's right when facing the surface; up is +Z."""
    return (
        ("Front_Panel", "cockpit_debug-mod_front-panel", (PANEL_FACE_X - .0005, .825, -1.77),
         (0, -1, 0), 1.65, .58, panel_color),
        # Wall inner faces at |Y| 1.05, from the ILV box front (X .20) to the
        # front tub wall (X 1.9325), floor top (Z -1.815) to wall top (Z -1.09).
        ("Wall_Left", "cockpit_debug-mod_wall-left", (.20, 1.0495, -1.815),
         (1, 0, 0), 1.7325, .725, tub_color),
        ("Wall_Right", "cockpit_debug-mod_wall-right", (1.9325, -1.0495, -1.815),
         (-1, 0, 0), 1.7325, .725, tub_color),
    )


def srgb(linear):
    return linear * 12.92 if linear <= .0031308 else 1.055 * linear ** (1 / 2.4) - .055


def label_texture(path, width_px, height_px, color):
    if path.exists():
        img = bpy.data.images.load(str(path), check_existing=True)
        if tuple(img.size) != (width_px, height_px):
            print(f"Note: {path.name} is {tuple(img.size)}, layout expects "
                  f"{(width_px, height_px)}; UVs still span the whole image")
        return img
    import numpy
    img = bpy.data.images.new(path.stem, width=width_px, height=height_px, alpha=False)
    pixels = numpy.empty((width_px * height_px, 4), dtype=numpy.float32)
    pixels[:] = (*(srgb(c) for c in color), 1)
    img.pixels.foreach_set(pixels.ravel())
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    return img


def label_material(name, image):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.node_tree.nodes.clear()
    node = edm_snippets.create_material_node(mat)
    image_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    image_node.image = image
    mat.node_tree.links.new(image_node.outputs["Color"], node.inputs["Base Color"])
    output = mat.node_tree.nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(node.outputs["BSDF"], output.inputs["Surface"])
    return mat


def label_footprints(name):
    """Footprints on one plate: (label, shape, world centre, size in m)."""
    if name == "Front_Panel":
        for label, kind, argument, y, z in control_layout():
            size = {"Button": (.036, .036), "Rotary": (.046, .046),
                    "Switch": (.047, .0075)}[kind]  # switch: lever tip sweep ±28°
            shape = "rect" if kind == "Switch" else "circle"
            yield f"{label} ({argument})", shape, (PANEL_FACE_X, y, z), size
    else:
        side = name.split("_")[1]
        for gauge, x, y, z, argument, _ in gauge_layout():
            if f"_{side}_" in gauge:
                yield (f"{gauge.removeprefix('Gauge_')} ({argument})", "circle",
                       (x, y, z), (2 * GAUGE_RADIUS, 2 * GAUGE_RADIUS))


def label_surfaces(collection, tub_color, panel_color):
    import json
    layout = {"px_per_m": LABEL_PX_PER_M, "plates": []}
    for name, texture, origin, right, width, height, color in label_plates(tub_color, panel_color):
        origin, right, up = Vector(origin), Vector(right), Vector((0, 0, 1))
        size_px = (round(width * LABEL_PX_PER_M), round(height * LABEL_PX_PER_M))
        image = label_texture(TEXTURES / f"{texture}.png", *size_px, color)
        corners = [origin, origin + right * width,
                   origin + right * width + up * height, origin + up * height]
        plate = pane(collection, f"Label_{name}", [tuple(v) for v in corners],
                     label_material(f"Label_{name}", image))
        plate.EDMProps.TWO_SIDED = False
        items = []
        for label, shape, centre, (w, h) in label_footprints(name):
            offset = Vector(centre) - origin
            items.append({"label": label, "shape": shape,
                          "center": [round(offset.dot(right) * LABEL_PX_PER_M, 1),
                                     round((height - offset.dot(up)) * LABEL_PX_PER_M, 1)],
                          "size": [round(w * LABEL_PX_PER_M, 1), round(h * LABEL_PX_PER_M, 1)]})
        layout["plates"].append({"name": name, "texture": f"{texture}.png",
                                 "size": list(size_px), "items": items})
    LABEL_GUIDES.mkdir(exist_ok=True)
    (LABEL_GUIDES / "layout.json").write_text(json.dumps(layout, indent=1), encoding="utf-8")


# ILV test: open-front Cornell boxes against both tub walls, aft of the gauges.
# White floor, ceiling and back wall; red aft wall, green forward wall. Each
# opens toward the cockpit centre, so low sun from either side lights one box
# and shows baked bounce light, colour bleeding and corner occlusion.
def ilv_test_boxes(collection, white, red, green):
    x0, x1 = -.40, .20          # aft/forward outer faces; gauges start at X=.36
    z0, z1 = -1.815, -1.215     # recess floor top up to the box ceiling top
    inner, outer = .50, 1.045   # |Y| of the open front and of the back wall (tub wall inner face)
    t = .02
    xc, xs = (x0 + x1) / 2, x1 - x0
    zc, zs = (z0 + z1) / 2, z1 - z0
    for side, sign in (("Left", 1), ("Right", -1)):
        yc, ys = sign * (inner + outer) / 2, outer - inner
        name = f"ILV_Test_{side}"
        box(collection, f"{name}_Floor", (xc, yc, z0 + t / 2), (xs, ys, t), white)
        box(collection, f"{name}_Ceiling", (xc, yc, z1 - t / 2), (xs, ys, t), white)
        box(collection, f"{name}_Back", (xc, sign * (outer - t / 2), zc), (xs, t, zs - 2 * t), white)
        box(collection, f"{name}_Aft_Red", (x0 + t / 2, yc, zc), (t, ys - t, zs - 2 * t), red)
        box(collection, f"{name}_Fwd_Green", (x1 - t / 2, yc, zc), (t, ys - t, zs - 2 * t), green)


# Rudder bar (args.RUDDER_PEDALS): one square-section stick across the floor ahead
# of the seat, yawing about its centre (-30 / 0 / +30 degrees at -1 / 0 / 1).
def rudder_bar(collection, mat):
    centre = (1.40, 0, -1.79)  # floor top is Z=-1.815
    stick = box(collection, "Rudder_Bar", centre, (.04, .60, .04), mat)
    keys = {v: tuple(Quaternion(Vector((0, 0, 1)), math.radians(v * 30)))
            for v in (-1, 0, 1)}
    edm_snippets.scaffold_argument(
        collection, "CTRL_Rudder_Bar", args.RUDDER_PEDALS, "Rudder_Bar_Yaw",
        "rotation_quaternion", keys, pivot_world=centre, children=(stick,))


def build():
    if not hasattr(bpy.ops.edm, "export"):
        raise RuntimeError("Enable the official ED Blender EDM exporter")
    staged = os.environ.get("DEBUG_COCKPIT_STAGE_EDM")
    destination = Path(staged) if staged else EDM
    if staged and destination.exists():
        raise FileExistsError(f"Staged EDM already exists: {destination}")
    # Startup handlers can mark a freshly opened file dirty in background mode.
    if bpy.data.is_dirty and not bpy.app.background:
        raise RuntimeError("Save or discard unsaved Blender edits before rebuilding")
    bpy.ops.wm.read_homefile(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Debug_Mod_Cockpit"
    scene.unit_settings.system = "METRIC"
    scene.frame_end = 200
    export = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(export)
    # Materials.
    tub_color, frame_color = (.082, .092, .099), (.18, .19, .19)
    tub = material("Cockpit_Tub_Charcoal", tub_color)
    floor = material("Cockpit_Recess_Dark", (.16, .18, .19))
    frame = material("Canopy_Frame_Graphite", frame_color)
    display_black = material("MFD_Unlit_Black", (.008, .009, .011))
    dial = material("Gauge_Dial_Charcoal", (.028, .032, .036))
    pointer = material("Gauge_Pointer_Ivory", (.86, .85, .71))
    ilv_white = material("ILV_Test_White", (.80, .80, .80))
    ilv_red = material("ILV_Test_Red", (.75, .06, .05))
    ilv_green = material("ILV_Test_Green", (.07, .60, .08))
    glass, _ = glass_material()
    kneeboard, _ = kneeboard_material()
    mirrors = {name: mirror_material(f"Debug{name.replace('_', '')}Mirror")
               for name in ("Left", "Center", "Right")}
    silver, _ = silver_mirror_material()

    # Cockpit eye Z=0. Exterior fuselage top Z=2.13 below a camera at 3.2,
    # so the sill is Z=-1.07. The opaque floor lies a further 0.9 m down.
    # The exterior cavity floor is at cockpit Z=-2.06; keep the interior
    # floor and the inside faces of the tub clear of the exterior geometry.
    box(export, "Recess_Floor", (.28, 0, -1.875), (3.37, 2.20, .12), floor)
    for side, y in (("Left", 1.165), ("Right", -1.165)):
        inner_y = y - math.copysign(.07, y)
        box(export, f"Opaque_{side}_Tub_Wall", (.28, inner_y, -1.55),
             (3.55, .09, .92), tub)
        box(export, f"Lower_{side}_Canopy_Rail", (.28, y, -1.065),
            (3.60, .065, .065), frame)
        box(export, f"Upper_{side}_Canopy_Rail", (.28, y, .315),
            (3.60, .065, .06), frame)
        pane(export, f"Canopy_{side}_Glass",
             [(-1.49, y, -1.055), (2.05, y, -1.055),
              (2.05, y, .305), (-1.49, y, .305)], glass)
    for side, x in (("Front", 2.045), ("Rear", -1.485)):
        inner_x = x - math.copysign(.07, x)
        box(export, f"Opaque_{side}_Tub_Wall", (inner_x, 0, -1.55),
             (.085, 2.38, .92), tub)
        box(export, f"Lower_{side}_Canopy_Rail", (x, 0, -1.065),
            (.065, 2.39, .065), frame)
        box(export, f"Upper_{side}_Canopy_Rail", (x, 0, .315),
            (.065, 2.39, .06), frame)
        pane(export, f"Canopy_{side}_Glass",
             [(x, -1.15, -1.055), (x, 1.15, -1.055),
              (x, 1.15, .305), (x, -1.15, .305)], glass)
        for y in (-1.165, 1.165):
            box(export, f"Canopy_{side}_{'Left' if y > 0 else 'Right'}_Post",
                (x, y, -.37), (.07, .07, 1.44), frame)
    # Flat glass roof on the upper rails; no centre post or roof ridge.
    pane(export, "Canopy_Roof_Glass",
         [(-1.49, -1.165, .325), (2.05, -1.165, .325),
          (2.05, 1.165, .325), (-1.49, 1.165, .325)], glass)
    canopy_mirror(export, frame, mirrors, silver)
    scene.frame_set(100)
    test_controls(export, tub, frame)
    label_surfaces(export, tub_color, frame_color)  # front panel box uses frame
    displays_and_gauges(export, display_black, dial, pointer)
    kneeboard_page(export, frame, kneeboard)
    ilv_test_boxes(export, ilv_white, ilv_red, ilv_green)
    rudder_bar(export, frame)

    bounds = bpy.data.objects.new("Cockpit_Bounds", None)
    export.objects.link(bounds)
    bounds.empty_display_type = "CUBE"
    bounds.location = (.28, 0, -.77)
    bounds.scale = (3.80, 2.62, 2.88)
    bounds.EDMProps.SPECIAL_TYPE = "BOUNDING_BOX"

    # Blender preview camera, in the scene root outside EXPORT.
    camera_data = bpy.data.cameras.new("Cockpit_Eye_Preview")
    camera_data.lens = 18.3
    camera = bpy.data.objects.new("Cockpit_Eye_Preview", camera_data)
    scene.collection.objects.link(camera)
    # Preview the lowered default eye while retaining the original look angle.
    camera.location = (.264, 0, -.564)
    target = Vector((3.0, 0, -.30))
    camera.rotation_euler = (target - camera.location).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = camera
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 750
    scene.world = bpy.data.worlds.new("Preview_Daylight")
    scene.world.color = (.24, .28, .34)
    for screen in bpy.data.screens:
        if screen.name == "Layout":
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    area.spaces.active.region_3d.view_perspective = "CAMERA"
                    area.spaces.active.shading.type = "MATERIAL"

    # Audits and preflight must pass before export.
    material_audit = edm_snippets.audit_materials(objects=list(export.objects))
    texture_audit = edm_snippets.audit_textures(edm_only=True)
    print("Material audit:", material_audit)
    print("Texture audit:", texture_audit)
    if material_audit["counts"]["error"] or texture_audit["counts"]["error"]:
        raise RuntimeError("Cockpit material or texture audit failed")
    animation_audit = edm_snippets.audit_animation(objects=list(export.objects))
    print("Animation audit:", animation_audit)
    expected_nested = {"DebugCenterMirrorSurface", "DebugCenterMirrorSilverSurface"}
    unexpected_animation = [issue for issue in animation_audit["issues"]
                            if issue["level"] in ("error", "warning") and not (
                                issue["code"] == "NESTED_SAME_ARGUMENT_VERIFY_RUNTIME"
                                and issue["object"] in expected_nested
                                and issue["parent"] == "CTRL_Canopy_Centre_Mirror_Tilt"
                                and issue["argument"] == args.MIRROR_TILT)]
    if unexpected_animation:
        raise RuntimeError("Cockpit animation audit failed")
    preflight = edm_snippets.preflight_export(str(destination), overwrite=not staged)
    print("Export preflight:", preflight)
    if not preflight["ready"]:
        raise RuntimeError("Cockpit export preflight failed")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = None
    result = bpy.ops.edm.export(filepath=str(destination), check_existing=False)
    if result != {"FINISHED"} or not destination.is_file() or not destination.stat().st_size:
        raise RuntimeError(f"Cockpit EDM export failed: {result}")
    print(f"Exported {destination} ({destination.stat().st_size} bytes)")
    args.write_lua()


build()
