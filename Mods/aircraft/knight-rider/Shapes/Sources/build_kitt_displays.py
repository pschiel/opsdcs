"""The LCD quads and the screens of the two TVs. build_kitt.py calls add_lcds() and add_tv_screens() with the other
cockpit details, before the origin of the cockpit is moved.

LCDs: KITT::ccBakeIndicator draws all four displays into one page, render target 3 (mfd2, Cockpit/Scripts/Displays/
LCD/). add_lcds() puts one quad on the dashboard for each display, along its surface; its UVs show the region of the
display on that page. The material only adds light, so the painted segments stay visible. write_lcd_layout() places
the regions on the page (LCD_ROWS) and writes Displays/LCD/LCD_layout.lua, the same mapping for the page.

TVs: each screen has its own material (TV_Screen_Left, TV_Screen_Right) with images on Base Color and Emissive, UVs
from 0 to 1 across the screen, and three connectors (KITT_TV_<SIDE>_CENTER, _DOWN, _RIGHT) for its indicator in
device_init.lua. The liveries replace both images with the render target of the TV (mfd0, mfd1).
"""

import math
import tempfile
from pathlib import Path

import bmesh
import bpy
import build_kitt_animations as animations
import build_kitt_dash_lights as dash_lights
import build_kitt_dashboard as dashboard
import build_kitt_textures as textures
import edm_snippets as edm
from mathutils import Vector

LCD_LAYOUT = textures.SOURCE.parents[1] / "Cockpit/Scripts/Displays/LCD/LCD_layout.lua"
# Regions of the LCDs in pixels of the dashboard image: left, top, right, bottom, around the cells of
# Displays/LCD/LCD_page.lua with LCD_MARGIN pixels.
LCD_MARGIN = 8
LCD_REGIONS = {
    "text": (1044.65, 778, 1044.65 + 10 * 73.67, 862),
    "number": (313.8, 792, 657.8 + 108, 928),  # number and tenths
    "rpm": (644.8, 1526, 644.8 + 2 * 108, 1662),
    "mph": (1105.8, 431, 1105.8 + 3 * 108, 567),
}
LCD_ROWS = (("text",), ("number", "rpm"), ("mph",))  # on the page, from the top
LCD_HALF = 0.1  # half size of the square page in metres (geometry in Displays/LCD/LCD_init.lua)
LCD_GAP = 24    # pixels of the dashboard image between the regions on the page
LCD_GLOW = 1.0  # Emissive Value of the LCD quads
LCD_OFFSET = 0.0005  # metres in front of the dashboard
# Left, top, right, bottom in the dashboard image, and metres in front of the dashboard
PANELS = {"left": ((270, 420, 1790, 940), 0.0005), "rpm": ((640, 1520, 866, 1668), 0.0008)}
FLAT = 0.0005  # metres: largest distance of the dashboard from the plane
# TV screens that are off: dark gray glass. Degrees between faces at the groove around a screen.
TV_OFF_COLOR, TV_OFF_ROUGHMET, TV_EDGE = (55, 57, 56), (1.0, 0.12, 0.0, 1.0), 12
TV_GLOW = 1.0  # Emissive Value of the screens: the render target glows with this strength
# The picture follows the edges of each screen (fit_roll). Extra roll in degrees, + = counterclockwise seen from the
# driver, if it still looks turned.
TV_ROLL = {"Left": 0.0, "Right": 0.0}


def tv_material(source, name):
    """Material of one screen: the switched-off look, with images on Base Color and Emissive. The liveries replace
    them with the render target (DIFFUSE and SELF_ILLUMINATION)."""
    material = textures.plain_material(source, name, TV_OFF_COLOR, TV_OFF_ROUGHMET)
    node, tree = edm.find_edm_nodes(material)[0], material.node_tree
    for socket, file, color in (("Base Color", "kitt_tv_screen.png", (*(part / 255 for part in TV_OFF_COLOR), 1.0)),
                                ("Emissive", "kitt_tv_screen_glow.png", (0.0, 0.0, 0.0, 1.0))):
        textures.write_color(file, color)
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(textures.TEXTURES / file), check_existing=True)
        tree.links.new(image.outputs["Color"], node.inputs[socket])
    node.inputs["Emissive Value"].default_value = TV_GLOW
    return material


def fit_roll(points, right, up):
    """Degrees (counterclockwise seen from the driver) that turn right and up to the edges of the screen: the
    smallest rectangle around the points in the plane."""
    def area(degrees):
        angle = math.radians(degrees)
        a = right * math.cos(angle) + up * math.sin(angle)
        b = up * math.cos(angle) - right * math.sin(angle)
        us, vs = [p.dot(a) for p in points], [p.dot(b) for p in points]
        return (max(us) - min(us)) * (max(vs) - min(vs))
    return min((step / 20 for step in range(-300, 301)), key=area)


def map_screen(export, screen, side):
    """UVs from 0 to 1 across the screen, seen from the driver (u to the right, v up), and the connectors."""
    mesh, world = screen.data, screen.matrix_world
    points = [world @ vertex.co for vertex in mesh.vertices]
    normal = sum(((world.to_3x3() @ face.normal) * face.area for face in mesh.polygons), Vector()).normalized()
    if normal.x > 0:
        normal = -normal  # to the driver
    right = Vector((0, 0, 1)).cross(normal).normalized()
    up = normal.cross(right)
    fitted = fit_roll(points, right, up)
    angle = math.radians(fitted + TV_ROLL[side])
    right, up = right * math.cos(angle) + up * math.sin(angle), up * math.cos(angle) - right * math.sin(angle)
    us, vs = [point.dot(right) for point in points], [point.dot(up) for point in points]
    left, bottom, width, height = min(us), min(vs), max(us) - min(us), max(vs) - min(vs)
    layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        point = points[loop.vertex_index]
        layer.data[loop.index].uv = ((point.dot(right) - left) / width, (point.dot(up) - bottom) / height)
    depth = max(point.dot(normal) for point in points)
    center = right * (left + width / 2) + up * (bottom + height / 2) + normal * depth
    for suffix, position in (("CENTER", center), ("RIGHT", center + right * width / 2), ("DOWN", center - up * height / 2)):
        connector = bpy.data.objects.new(f"KITT_TV_{side.upper()}_{suffix}", None)
        export.objects.link(connector)
        connector.empty_display_size = 0.01
        connector.EDMProps.SPECIAL_TYPE = "CONNECTOR"
        connector.location = position
    print(f"TV {side}: screen {width * 1000:.0f} x {height * 1000:.0f} mm, roll {fitted:.2f} + {TV_ROLL[side]} degrees")


def add_tv_screens(export):
    """Separate the screens of the two TVs from their frames (INT_Screen), as TV_Screen_Left and TV_Screen_Right. A
    screen is the part inside the groove of its frame: the faces reached from its middle without a bend of TV_EDGE.
    In the download, they are black with almost no reflection. Here they look like a TV that is off (TV_OFF_COLOR,
    TV_OFF_ROUGHMET)."""
    tvs = sorted(animations.split_loose("INT_Screen"), key=lambda piece: -animations.world_center(piece).y)
    source = tvs[0].data.materials[0]
    for side, tv in zip(("Left", "Right"), tvs, strict=True):
        bpy.ops.object.select_all(action="DESELECT")
        tv.select_set(True)
        bpy.context.view_layer.objects.active = tv
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.mesh.select_all(action="DESELECT")
        data = bmesh.from_edit_mesh(tv.data)  # a selection made in Object Mode gets lost
        middle = sum((face.calc_center_median() for face in data.faces), Vector()) / len(data.faces)
        start = min(data.faces, key=lambda face: (face.calc_center_median() - middle).length)
        screen, rest = {start}, [start]
        while rest:
            face = rest.pop()
            for edge in face.edges:
                for other in edge.link_faces:
                    if other not in screen and math.degrees(face.normal.angle(other.normal, 0)) < TV_EDGE:
                        screen.add(other)
                        rest.append(other)
        for face in screen:
            face.select_set(True)
        count, total = len(screen), len(data.faces)
        bmesh.update_edit_mesh(tv.data)
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        if not 0.05 < count / total < 0.3:
            raise RuntimeError(f"TV {side}: {count} of {total} faces are the screen")
        glass = next(obj for obj in bpy.context.selected_objects if obj != tv)
        glass.name = glass.data.name = f"TV_Screen_{side}"
        tv.name = tv.data.name = f"TV_Frame_{side}"
        glass.data.materials[0] = tv_material(source, f"TV_Screen_{side}")
        map_screen(export, glass, side)
        print(f"TV {side}: screen {count} faces, frame {total - count} faces")


def write_lcd_layout():
    """Place the regions on the page, all with the same scale. Return {name: (box, panel)}, panel = x, y, s: the
    pixel of the dashboard image at the middle of the page, and metres per pixel."""
    boxes = {name: (left - LCD_MARGIN, top - LCD_MARGIN, right + LCD_MARGIN, bottom + LCD_MARGIN)
             for name, (left, top, right, bottom) in LCD_REGIONS.items()}
    widths = [sum(boxes[name][2] - boxes[name][0] for name in row) + LCD_GAP * (len(row) - 1) for row in LCD_ROWS]
    heights = [max(boxes[name][3] - boxes[name][1] for name in row) for row in LCD_ROWS]
    size = max(max(widths), sum(heights) + LCD_GAP * (len(LCD_ROWS) - 1)) + 2 * LCD_GAP
    scale = 2 * LCD_HALF / size
    result, top = {}, LCD_HALF - LCD_GAP * scale
    lines = ["-- Written by Shapes/Sources/build_kitt_displays.py: where each LCD is on the page. x, y: the pixel of the",
             "-- dashboard image at the middle of the page, dx, dy: metres per pixel.",
             "return {"]
    for row, width, height in zip(LCD_ROWS, widths, heights):
        left = -width / 2 * scale
        for name in row:
            box = boxes[name]
            # The top left corner of the region goes to (left, top) on the page.
            panel = box[0] - left / scale, box[1] + top / scale, scale
            result[name] = box, panel
            lines.append(f"    {name} = {{ x = {panel[0]:.3f}, y = {panel[1]:.3f}, dx = {scale:.9f}, dy = {scale:.9f} }},")
            left += (box[2] - box[0] + LCD_GAP) * scale
        top -= (height + LCD_GAP) * scale
    LCD_LAYOUT.parent.mkdir(parents=True, exist_ok=True)
    LCD_LAYOUT.write_text("\n".join([*lines, "}", ""]), encoding="utf-8", newline="\n")
    print(f"LCD page: {size:.0f} px of the dashboard image across, {1024 / size:.2f} target px per pixel at 1024 px")
    return result


def lcd_material():
    """Additive material with images on Base Color and Emissive, which the liveries replace with mfd2."""
    material = bpy.data.materials.new("LCD_Displays")
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    shader = edm.create_material_node(material)
    shader.transparency = "SUM_BLENDING_SI"
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    # The EDM keeps only the Emissive image of this additive material: Base Color is read from a temporary folder.
    for socket, file, folder in (("Base Color", "kitt_lcd.png", Path(tempfile.mkdtemp(prefix="kitt-lcd-"))),
                                 ("Emissive", "kitt_lcd_glow.png", textures.TEXTURES)):
        textures.write_color(file, (0.0, 0.0, 0.0, 1.0), folder)
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(str(folder / file), check_existing=True)
        tree.links.new(image.outputs["Color"], shader.inputs[socket])
    shader.inputs["Emissive Value"].default_value = LCD_GLOW
    return material


def add_lcds(export):
    """One quad for each LCD on the dashboard, with the UVs of its region on the page."""
    surface = dashboard.Surface(bpy.data.objects["Dash_Panel"])
    material = lcd_material()
    for name, (box, (x, y, scale)) in write_lcd_layout().items():
        def uv(pixel, x=x, y=y, scale=scale):
            return ((pixel[0] - x) * scale / LCD_HALF + 1) / 2, ((y - pixel[1]) * scale / LCD_HALF + 1) / 2
        obj = dash_lights.add_layer(export, f"LCD_{name}", [(uv, dash_lights.surface_faces(surface, box))],
                                    LCD_OFFSET, material)
        print(f"LCD {name}: {len(obj.data.polygons)} faces")
