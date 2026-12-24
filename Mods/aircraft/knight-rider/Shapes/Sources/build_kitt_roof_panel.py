"""Sharper image for the two small panels at the front of the roof console (Console_Roof_Sub). build_kitt.py calls
add_roof_panel() after add_roof_lamps(), which needs the old UVs.

In the image of the consoles, they have less than 5 pixels per mm, the dashboard has more than 6. Their own image has
19, and shows only them:
- The bars are drawn again, with exact cells in the unlit gray of the dashboard (BARS, cell_boxes()). Use the same cells
  for the lights: build_kitt_dash_lights.py.
- Text, lines and buttons have only one color on black. They are enlarged smoothly, then their edges are made sharp.
  The shapes stay the same, also the simple font.
- The orange labels get an unlit color. Their lit color: build_kitt_dash_lights.py.
- The painted lamps are left out, build_kitt_roof_lamps.py adds real ones.
"""

import bpy
import build_kitt_textures as textures
import edm_snippets as edm
import numpy as np

PANEL = "Console_Roof_Sub"
IMAGE = "kitt_roof_panel.png"
SOURCE_SIZE = 2048
LEFT, TOP, WIDTH, HEIGHT = 888, 476, 1024, 256  # part of the console image that both panels use, in its pixels
ENLARGE = 4
SIZE = WIDTH * ENLARGE, HEIGHT * ENLARGE
MIDDLE = 1350  # in the console image: orange buttons on the left, white text and bars on the right
SHARPNESS = 3  # 1 = only enlarged; an edge is then about 4 pixels wide

# Everything below is in pixels of the new image, like BARS in build_kitt_dashboard.py. Low values are on the left.
CELL_WIDTH, CELL_HEIGHT, CELL_PITCH, CELLS = 56, 24, 64, 12  # one group
LABEL_COLUMNS, LABEL_ROWS = ((252, 892), (1040, 1680)), ((272, 404), (480, 612), (688, 820))  # orange labels
GROUPS = 2064, 2904  # left edges: green, red
BARS = {"Structural_Integrity": 356, "CPU_Temp": 536, "Laser_Charge": 716}  # top edges


def cell_boxes(name):
    """Left, top, right and bottom of all cells of a bar, from the lowest value to the highest."""
    top = BARS[name]
    return [(left + i * CELL_PITCH, top, left + i * CELL_PITCH + CELL_WIDTH, top + CELL_HEIGHT)
            for left in GROUPS for i in range(CELLS)]


def enlarge(values, axis):
    """Enlarge one axis by ENLARGE, with cubic interpolation (Catmull-Rom)."""
    values = np.moveaxis(values, axis, 0)
    count = len(values)
    position = (np.arange(count * ENLARGE) + 0.5) / ENLARGE - 0.5
    first = np.floor(position).astype(int)
    t = (position - first)[:, None]
    weights = ((-t + 2 * t ** 2 - t ** 3) / 2, (2 - 5 * t ** 2 + 3 * t ** 3) / 2,
               (t + 4 * t ** 2 - 3 * t ** 3) / 2, (t ** 3 - t ** 2) / 2)
    result = sum(weight * values[np.clip(first + offset, 0, count - 1)]
                 for offset, weight in zip((-1, 0, 1, 2), weights))
    return np.moveaxis(result, 0, axis)


def write_image():
    source = textures.read_image(textures.LAMP_IMAGE)[..., :3]
    textures.remove_painted_lamps(source)
    part = source[TOP:TOP + HEIGHT, LEFT:LEFT + WIDTH]
    middle = MIDDLE - LEFT
    # Share of the color: the orange buttons have a strong red. On the right, only white has a strong weakest channel,
    # so the old bars disappear.
    amount = np.concatenate([part[:, :middle, 0], part[:, middle:].min(axis=2)], axis=1)
    amount = enlarge(enlarge(amount, 0), 1)
    amount = np.clip((amount - 0.5) * SHARPNESS + 0.5, 0, 1)[..., None]

    pixels = np.ones((SIZE[1], SIZE[0], 4), dtype=np.float32)
    pixels[..., :3] = amount
    pixels[:, :middle * ENLARGE, :3] *= np.array(textures.DARK_YELLOW) / 255
    for name in BARS:
        for left, top, right, bottom in cell_boxes(name):
            if pixels[top:bottom, left:right, :3].max() > 0.1:
                raise RuntimeError(f"{name}: something else is in the cell {left, top, right, bottom}")
            pixels[top:bottom, left:right, :3] = textures.UNLIT_GRAY
    textures.write_pixels(IMAGE, pixels)


def add_roof_panel():
    write_image()
    obj = bpy.data.objects[PANEL]
    material = obj.data.materials[0].copy()
    material.name = "Roof_Panel"
    node = edm.find_edm_nodes(material)[0].inputs["Base Color"].links[0].from_node
    node.image = bpy.data.images.load(str(textures.TEXTURES / IMAGE))
    obj.data.materials[0] = material
    for item in obj.data.uv_layers.active.data:
        x = (item.uv.x * SOURCE_SIZE - LEFT) / WIDTH
        y = ((1 - item.uv.y) * SOURCE_SIZE - TOP) / HEIGHT
        if not (0 <= x <= 1 and 0 <= y <= 1):
            raise RuntimeError(f"{PANEL} uses more of the image of the consoles: {x:.3f}, {y:.3f}")
        item.uv = x, 1 - y
    print(f"Roof panel: {IMAGE} {SIZE[0]} x {SIZE[1]}, {len(BARS)} bars with {len(GROUPS) * CELLS} cells")
