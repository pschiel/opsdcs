"""Convert the V-Ray materials to EDM settings and write the textures of kitt.edm.

build_kitt.py calls build(). Alone, it only writes the textures:
    blender -b --python-exit-code 1 --python build_kitt_textures.py

Input: kitt_vray_materials.json (read_vray_materials.py) and the images of Knight_Rider_Vray.zip.

How V-Ray settings become DCS settings (DCS: Bazar/shaders/deferred/shading.hlsl, model/functions):
- Roughness = 1 - glossiness, or the value itself if the material uses roughness. DCS allows 0.02..0.99.
- V-Ray metals: metallic 1, the diffuse color is the base color.
- Other materials reflect F = reflection color * ((ior - 1) / (ior + 1))^2, or the reflection color
  itself without Fresnel. DCS always uses 0.04, multiplied by the alpha of RoughMet ("cavity"),
  so alpha = F / 0.04. A stronger reflection than DCS can show (F above 0.1) becomes a metal.
- Coat: DCS has only one reflection layer. If the coat reflects more than the base (car paint), the coat
  sets the roughness and the strength, and the base reflection is added to the base color.
  Otherwise (chrome, scanner) the base is used and the coat is lost.
- Glass: V-Ray's refraction color is the DCS color filter, multiplied once for each surface that the
  light passes: twice in a closed pane, because DCS draws only the side that faces the camera.
- DCS has no diffuse roughness, so V-Ray's *_Roughness.png images are not used.
- The dashboard uses the image with the displays off instead of the two lit ones (REPLACED_IMAGES). The consoles
  have no such image. On the roof console, the labels are turned (TURNED_LABELS), and the painted lamps become black
  (PAINTED_LAMPS), because build_kitt_roof_lamps.py adds real ones. build_kitt_roof_panel.py makes the unlit bars.
- DCS needs DirectX normal maps (green = down). The exporter's normal encoding is only a preview.
"""

import json
import os
import shutil
import struct
import zlib
from pathlib import Path

import build_kitt_keypad as keypad
import bpy
import numpy as np

WORK = Path(os.environ.get("KITT_WORK", "D:/Blender/Vehicles/KITT"))
IMAGES = WORK / "Knight_Rider_Vray"
SOURCE = Path(__file__).resolve().parent
TEXTURES = SOURCE.parents[1] / "Textures"
VRAY = json.loads((SOURCE / "kitt_vray_materials.json").read_text(encoding="utf-8"))

GLASS = {"Glass", "Glass_Red", "Glass_Tinted_Black", "Dash_Red", "Dash_Red_Glass", "Light_Glass"}
# Tested: only a correct green direction gives a surface without contradictions. The seat and roof maps
# are almost flat: the seats slightly prefer OpenGL, the roof has no measurable direction.
OPENGL_NORMALS = {"Leather_Normal.png", "Pedals_Normal.png", "Seats_Normal.png"}
# Height of the raised tire lettering in pixels. V-Ray's bump amount (30) has no DCS equivalent.
SIDEWALL_HEIGHT = 1.5

# All three have the same layout. In the lit ones, the light of the displays is painted in.
REPLACED_IMAGES = {"Dash_ON_Diffuse.png": "Dashboard_OFF.jpg", "Dashboard_ON.jpg": "Dashboard_OFF.jpg"}
DASHBOARD = "Dashboard_OFF.jpg"
# Buttons and startup lights look lit in the download: left, top, right, bottom of the colored area in pixels, and the
# unlit color (sRGB 0-255). Their text is black. build_kitt_dash_lights.py uses the same areas for the lit buttons.
WINDOW_RED, DARK_YELLOW, STARTUP_GRAY = (133, 9, 9), (133, 100, 45), (170, 170, 170)  # number windows, like them, cells
DASH_LABELS = {
    "Startup_Power": ((1349, 2490, 1593, 2537), STARTUP_GRAY), "Startup_Min_RPM": ((1349, 2563, 1593, 2610), STARTUP_GRAY),
    "Startup_Fuel_On": ((1349, 2636, 1593, 2683), STARTUP_GRAY),
    "Startup_Ignitors": ((1349, 2709, 1593, 2756), STARTUP_GRAY),
    "Voice_Air": ((246, 2329, 396, 2433), DARK_YELLOW), "Voice_Oil": ((246, 2504, 396, 2608), DARK_YELLOW),
    "Voice_P1": ((246, 2679, 396, 2783), WINDOW_RED), "Voice_P2": ((246, 2853, 396, 2957), WINDOW_RED),
    "Voice_S1": ((792, 2329, 942, 2433), DARK_YELLOW), "Voice_S2": ((792, 2504, 942, 2608), DARK_YELLOW),
    "Voice_P3": ((792, 2679, 942, 2783), WINDOW_RED), "Voice_P4": ((792, 2853, 942, 2957), WINDOW_RED),
    "Cruise_Auto": ((466, 2678, 722, 2770), (70, 8, 8)), "Cruise_Normal": ((466, 2791, 722, 2883), (64, 50, 24)),
    "Cruise_Pursuit": ((466, 2904, 722, 2996), (8, 24, 72)),
}
# Unlit colors of the buttons on the center and roof consoles: left, top, right, bottom in pixels of their image, color
# (sRGB 0-255), and if the text is white (it stays white). Around these areas is only background that no part uses.
CONSOLE = "Consol_Roof_Diffuse.png"
CONSOLE_AREAS = {
    "white": ((308, 245, 446, 388), STARTUP_GRAY, False),
    "green": ((447, 151, 524, 481), (9, 100, 9), True), "red": ((525, 151, 601, 481), WINDOW_RED, True),
    "roof_left": ((1588, 833, 1679, 1178), WINDOW_RED, False), "roof_right": ((1748, 833, 1858, 1178), WINDOW_RED, False),
    "roof_white": ((1679, 1302, 1760, 1385), STARTUP_GRAY, False),
    "roof_red": ((1679, 1516, 1760, 1599), WINDOW_RED, False),
}
# Coding Spacemap: one colored bar above every key, 8 rows with 4 bars, in the color of the key's group
# (build_kitt_keypad.py). They are darker than in the download. The keys get new labels (paint_keypad()).
BAR_LEFTS, BAR_TOPS, BAR_SIZE = (139, 181, 223, 265), tuple(719 + 38 * row for row in range(8)), (30, 9)
BAR_COLORS = {keypad.GREEN: (9, 100, 9), keypad.RED: WINDOW_RED, keypad.BLUE: (40, 40, 130)}
BARS = {name: (BAR_LEFTS[index % 4], BAR_TOPS[index // 4]) for index, name in enumerate(keypad.KEYPAD)}
for _name, (_left, _top) in BARS.items():
    CONSOLE_AREAS[f"bar_{_name}"] = ((_left - 2, _top - 2, _left + BAR_SIZE[0] + 2, _top + BAR_SIZE[1] + 2),
                                     BAR_COLORS[keypad.KEYPAD[_name][2]], False)
# Displays. Their lit characters are drawn by Cockpit/Scripts/Displays/LCD, with fonts of the same shapes. The segments
# that are off are painted, so that they are as bright as their surroundings: a bit lighter than the red windows, and
# gray-turquoise in the text display. Windows: left and top of every cell, and if it has a decimal point.
DISPLAY_CELLS = [*((1106 + 108 * i, 431, False) for i in range(3)), *((645 + 108 * i, 1526, False) for i in range(2)),
                 *((314 + 108 * i, 792, i == 2) for i in range(3)), (658, 792, False)]
DISPLAY_MASK = SOURCE.parents[1] / "Cockpit/Resources/Fonts/segment7_unlit.png"
UNLIT_NUMBERS, UNLIT_TEXT = (142, 18, 16), (62, 92, 90)  # numbers: a bit lighter than the window, as LED diffusers
TEXT_BOX = (1046, 780, 1782, 862)  # inside the frame of the text display
# Labels that light up (build_kitt_dash_lights.py, LABELS): left, top, right, bottom in the dashboard image. They are
# painted darker (LABEL_UNLIT) for the unlit look; their glow layer shows them as in the download.
DASH_LABEL_BOXES = {
    "MPH": (1552, 480, 1772, 570), "kRPM": (932, 1574, 1053, 1640),
    "Guidance": (460, 489, 813, 524), "Syst_Rdy": (460, 543, 813, 578),
}
LABEL_UNLIT = 0.3
LABEL_EDGE = 3  # pixels, for the soft edges of the colored areas
# The voice box has 14 cells in the middle, but only 8 in the columns beside it. These are the other 3 + 3.
VOICE_CELLS = [(x, y, x + 60, y + 26) for x in (466, 662) for y in (2232, 2262, 2292, 2562, 2592, 2622)]
# POWER, AUTO, NORM and PURSUIT below the TVs get the red of the number windows. The sides of the red buttons on the
# steering wheel use the same red field, up to y = 2398, and keep their color.
PAINTED_BOXES = {DASHBOARD: [((2095, 2402, 2215, 2513), WINDOW_RED), *((box, STARTUP_GRAY) for box in VOICE_CELLS)]}
# Labels that are upside down when the driver looks up. Each one is turned by 180 degrees in its place: left, top,
# right, bottom of the text in pixels. The two panels at the front of the roof console are already correct.
TURNED_LABELS = {"Consol_Roof_Diffuse.png": (
    (1082, 1656, 1153, 1676), (1066, 1769, 1168, 1777),  # TRAJECTORY GUIDE (not its lamp), VOICE PROJECTION
    (1614, 870, 1652, 880), (1775, 870, 1830, 880),      # SCAN, SELECT
    (1615, 936, 1652, 946), (1780, 936, 1826, 946),      # STOP, RESET
    (1617, 1002, 1649, 1012), (1787, 1001, 1818, 1011),  # REW, FWD
    (1611, 1068, 1654, 1078), (1785, 1068, 1821, 1078),  # COMM, DATA
    (1615, 1134, 1651, 1144), (1787, 1134, 1816, 1144),  # TEST, RUN
)}
LABEL_MARGIN = 3  # pixels, for the soft edges of the text
# Lamps that become black: object that shows them, then left, top, right, bottom in pixels.
LAMP_IMAGE = "Consol_Roof_Diffuse.png"
PAINTED_LAMPS = (
    *(("Console_Roof_Sub", x, y, x + 11, y + 11) for y in (545, 590, 635) for x in (1402, 1415, 1428)),  # three bars
    ("Console_Roof", 1112, 1643, 1121, 1652),  # TRAJECTORY GUIDE
)
LAMP_EDGE = 1  # pixels around them: the next line starts 2 pixels away
UNLIT_GRAY = 170 / 255  # unlit bars and lamps in Dashboard_OFF.jpg, for the bars of the roof console

DCS_REFLECTION = 0.04
METAL_REFLECTION = 0.1


def file_name(source):
    """Unique texture name in the mod, for example kitt_seats_diffuse.png."""
    name = source.lower()
    return name if name.startswith("kitt_") else f"kitt_{name}"


def fresnel(ior):
    return ((ior - 1) / (ior + 1)) ** 2


def convert(material):
    """Return base color, roughness, metallic and cavity of one V-Ray material."""
    diffuse = material["diffuse"]
    falloff = material.get("diffuse_map", {}).get("colors")
    if falloff:  # V-Ray blends two colors by the viewing angle: use the middle
        diffuse = [sum(pair) / 2 for pair in zip(*falloff)]
    gloss = material["glossiness"]
    roughness = gloss if material["use_roughness"] else 1 - gloss
    if material["metalness"] >= 0.5:
        return diffuse, max(roughness, 0.02), 1.0, 1.0

    ior = material["refraction_ior"] if material["lock_ior"] else material["reflection_ior"]
    factor = fresnel(ior) if material["fresnel"] else 1.0
    base = [value * factor for value in material["reflection"]]
    coat = material["coat_amount"] * fresnel(material["coat_ior"])
    metallic, reflection = 0.0, sum(base) / 3
    if coat > max(base):
        diffuse = [d + b for d, b in zip(diffuse, base)]
        roughness, reflection = 1 - material["coat_glossiness"], coat
    elif max(base) > METAL_REFLECTION and not material.get("diffuse_map"):
        diffuse = [b + d * (1 - b) for d, b in zip(diffuse, base)]
        metallic, reflection = 1.0, DCS_REFLECTION
    cavity = min(1.0, reflection / DCS_REFLECTION)
    if cavity < 0.01:
        roughness = 0.9  # not visible; avoids a mirror if a shader ignores the cavity
    return diffuse, max(roughness, 0.02), metallic, cavity


def srgb(value):
    value = min(max(value, 0.0), 1.0)
    return value * 12.92 if value <= 0.0031308 else 1.055 * value ** (1 / 2.4) - 0.055


def write_png(name, pixels, folder=None):
    """Write uint8 RGBA rows (top row first) exactly to folder (default TEXTURES): Blender changes colors below a low
    alpha."""
    height, width, _ = pixels.shape
    rows = b"".join(b"\0" + row.tobytes() for row in pixels)

    def block(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    ((folder or TEXTURES) / name).write_bytes(
        b"\x89PNG\r\n\x1a\n" + block(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + block(b"IDAT", zlib.compress(rows, 9)) + block(b"IEND", b""))


def write_color(name, values, folder=None):
    color = np.array([round(min(max(value, 0.0), 1.0) * 255) for value in values], dtype=np.uint8)
    write_png(name, np.tile(color, (4, 4, 1)), folder)


def read_image(source, size=None):
    """Return the file's RGBA values in 0..1, top row first."""
    image = bpy.data.images.load(str(IMAGES / source), check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "CHANNEL_PACKED"
    if size:
        image.scale(size, size)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1].copy()


def write_pixels(name, pixels):
    write_png(name, (np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8))


def copy_image(source):
    """Copy one more image of the download to the mod and return its name there."""
    shutil.copyfile(IMAGES / source, TEXTURES / file_name(source))
    return file_name(source)


def remove_painted_lamps(pixels):
    for _, left, top, right, bottom in PAINTED_LAMPS:
        part = pixels[top - LAMP_EDGE:bottom + LAMP_EDGE, left - LAMP_EDGE:right + LAMP_EDGE, :3]
        border = np.concatenate([part[0], part[-1], part[:, 0], part[:, -1]])
        if border.max() > 0.35:  # soft edges of the lamp are darker, text and lines are white
            raise RuntimeError(f"{LAMP_IMAGE}: something else is at the edge of the lamp {left, top, right, bottom}")
        part[:] = 0


def recolor_label(pixels, box, color):
    """Replace the color of an area with black text, and keep the soft edges."""
    left, top, right, bottom = box
    part = pixels[top - LABEL_EDGE:bottom + LABEL_EDGE, left - LABEL_EDGE:right + LABEL_EDGE, :3]
    amount = part.max(axis=2, keepdims=True)
    part[:] = np.minimum(amount / np.percentile(amount, 90), 1) * np.array(color) / 255


def tint(pixels, box, color, white_text, level=90):
    """Replace the color of an area with black or white text, and keep the text and its soft edges. level: percentile
    of the brightness that becomes the full color."""
    left, top, right, bottom = box
    part = pixels[top:bottom, left:right, :3]
    white = np.clip((part.min(axis=2, keepdims=True) - 0.1) / 0.9, 0, 1) if white_text else 0.0
    amount = part.max(axis=2, keepdims=True) - white
    part[:] = np.minimum(amount / np.percentile(amount, level), 1) * np.array(color) / 255 + white


def paint_displays(pixels):
    masks = read_image(DISPLAY_MASK)[..., :1]
    height, width = masks.shape[0], masks.shape[1] // 2
    for left, top, point in DISPLAY_CELLS:
        part = pixels[top:top + height, left:left + width, :3]
        window = np.array(WINDOW_RED) / 255
        if (np.abs(part - window).max(axis=2) > 0.1).mean() > 0.001:  # one window has a speck of 6 pixels
            raise RuntimeError(f"The cell {left, top} is not inside a red window")
        mask = masks[:, width:] if point else masks[:, :width]
        part[:] = window * (1 - mask) + np.array(UNLIT_NUMBERS) / 255 * mask
    tint(pixels, TEXT_BOX, UNLIT_TEXT, False, 99)
    for left, top, right, bottom in DASH_LABEL_BOXES.values():
        pixels[top:bottom, left:right, :3] *= LABEL_UNLIT


def paint_keypad(pixels):
    """Replace the labels of the keys with the ones of build_kitt_keypad.py."""
    labels = read_image(keypad.LABELS)[..., :1]
    left, top, _, _ = keypad.key_box(0)
    for index in range(len(keypad.KEYPAD)):
        x0, y0, x1, y1 = keypad.key_box(index)
        if pixels[y0:y1, x0:x1, :3].max(axis=2).mean() > 0.3:
            raise RuntimeError(f"Keypad: no black key at {x0, y0}")
        pixels[y0:y1, x0:x1, :3] = labels[y0 - top:y1 - top, x0 - left:x1 - left]


def plain_material(source, name, color, roughmet):
    """Return a copy of an EDM Default material with an image, in one color (sRGB) and with its own RoughMet values.
    Used where the download has black with almost no reflection."""
    from edm_snippets import find_edm_nodes  # only in the full build

    material = source.copy()
    material.name = name
    node = find_edm_nodes(material)[0]
    tree = material.node_tree
    for link in list(node.inputs["Base Color"].links):
        tree.links.remove(link)
    linear = [(value / 255) ** 2.2 for value in color]
    node.inputs["Base Color"].default_value = (*linear, 1.0)
    file = f"kitt_rm_{name.lower()}.png"
    write_color(file, roughmet)
    node.inputs["RoughMet (Non-Color)"].links[0].from_node.image = bpy.data.images.load(str(TEXTURES / file))
    return material


def write_diffuse(source):
    """Write a color image of the download to the mod and return its name there."""
    source = REPLACED_IMAGES.get(source, source)
    if source not in TURNED_LABELS and source not in PAINTED_BOXES:
        return copy_image(source)
    name = str(Path(file_name(source)).with_suffix(".png"))
    if (TEXTURES / name).exists():  # used by more than one material
        return name
    pixels = read_image(source)
    for (left, top, right, bottom), color in PAINTED_BOXES.get(source, ()):
        pixels[top:bottom, left:right, :3] = np.array(color) / 255
    for box, color in DASH_LABELS.values() if source == DASHBOARD else ():
        recolor_label(pixels, box, color)
    if source == DASHBOARD:
        paint_displays(pixels)
    if source == CONSOLE:
        paint_keypad(pixels)
    for area in CONSOLE_AREAS.values() if source == CONSOLE else ():
        tint(pixels, *area)
    for left, top, right, bottom in TURNED_LABELS.get(source, ()):
        part = (slice(top - LABEL_MARGIN, bottom + LABEL_MARGIN), slice(left - LABEL_MARGIN, right + LABEL_MARGIN))
        label = pixels[part].copy()
        border = np.concatenate([label[0], label[-1], label[:, 0], label[:, -1]])
        if np.ptp(border, axis=0).max() > 0.05:
            raise RuntimeError(f"{source}: something is cut off at the edge of the label {left, top, right, bottom}")
        pixels[part] = label[::-1, ::-1]
    if source == LAMP_IMAGE:
        remove_painted_lamps(pixels)
    write_pixels(name, pixels)
    return name


def write_normal(source):
    name = Path(file_name(source))
    if source not in OPENGL_NORMALS:
        shutil.copyfile(IMAGES / source, TEXTURES / name)
        return name.name
    pixels = read_image(source)
    pixels[..., 1] = 1 - pixels[..., 1]
    write_pixels(name.name, pixels)
    return name.name


def write_height_normal(source):
    """Convert a bump map (white = raised) to a DirectX normal map."""
    height = read_image(source, 2048)[..., :3].mean(axis=2)
    for axis in (0, 1):  # soften the hard edges of the lettering
        height = (np.roll(height, 1, axis) + 2 * height + np.roll(height, -1, axis)) / 4
    down, right = np.gradient(height * SIDEWALL_HEIGHT)
    normal = np.stack([-right, -down, np.ones_like(height)], axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    pixels = np.ones((*height.shape, 4))
    pixels[..., :3] = normal * 0.5 + 128 / 255
    name = f"{Path(file_name(source)).stem}_normal.png"
    write_pixels(name, pixels)
    return name


def default_material(name, material):
    color, roughness, metallic, cavity = convert(material)
    roughmet = f"kitt_rm_{name.lower()}.png"
    write_color(roughmet, (1.0, roughness, metallic, cavity))
    spec = {"family": "EDM_Default_Material", "textures": {"RoughMet (Non-Color)": roughmet}}
    image = material.get("diffuse_map", {}).get("file")
    if image:
        image = write_diffuse(image)
        spec["textures"]["Base Color"] = image
    else:
        # V-Ray and EDM colors are both linear. Exact black makes the export fail.
        spec["base_color"] = tuple(max(value, 0.001) for value in color)
    print(f"{name}: color {image or [round(v, 3) for v in color]}, roughness {roughness:.2f}, "
          f"metallic {metallic:.0f}, cavity {cavity:.2f}")
    return spec


def glass_material(name, material, surfaces):
    roughness = max(1 - material["glossiness"], 0.02)
    write_color(f"kitt_rm_{name.lower()}.png", (1.0, roughness, 0.0, 1.0))
    image, filters = f"kitt_glass_{name.lower()}.png", f"kitt_glass_{name.lower()}_filter.png"
    refraction = material["refraction"]
    source = material.get("diffuse_map", {}).get("file")
    if source:
        # Like V-Ray, show the part of the image that the refraction leaves; alpha already dims the rest.
        alpha = 1 - sum(refraction) / 3
        pixels = read_image(source)
        pixels[..., 3] = alpha
        write_pixels(image, pixels)
    else:
        alpha = 5 / 255
        write_color(image, (5 / 255, 5 / 255, 5 / 255, alpha))
    color = [min(1.0, value ** surfaces / (1 - alpha)) for value in refraction]
    write_color(filters, [srgb(value) for value in color] + [1.0])
    print(f"{name}: glass, alpha {alpha:.2f}, filter {[round(v, 3) for v in color]}, {surfaces} surface(s)")
    return {"family": "EDM_Glass_Material",
            "controls": {"glass_type": "GLASS_INSTRUMENTAL", "glass_transparency": "ALPHA_BLENDING",
                         "glass_shadow_caster": "SHADOW_CASTER_NO"},
            "textures": {"Diffuse Color (Dirt)": image,
                         "Diffuse Alpha*": {"path": image, "output": "Alpha"},
                         # The shader reads the filter only from a texture.
                         "Glass Color (Color Filter)": {"path": filters, "colorspace": "sRGB"},
                         "RoughMet (Non-Color)": f"kitt_rm_{name.lower()}.png"}}


def build(surfaces=None):
    """Write all textures and return the specifications for plan_edm_material_conversion().

    surfaces: number of surfaces that the light passes in each glass material (default 2).
    """
    if not IMAGES.is_dir():
        raise FileNotFoundError(f"Unzip Knight_Rider_Vray.zip to {IMAGES}, or set KITT_WORK")
    TEXTURES.mkdir(exist_ok=True)
    for old in TEXTURES.glob("kitt_*"):
        old.unlink()
    specs = {}
    for name, material in VRAY["materials"].items():
        if name in GLASS:
            spec = glass_material(name, material, (surfaces or {}).get(name, 2))
            normal_input = "Normal/Scratches (Non-Color)"
        else:
            spec = default_material(name, material)
            normal_input = "Normal (Non-Color)"
        bump = material.get("bump_map")
        if bump:
            write = write_normal if bump["kind"] == "VRayNormalMap" else write_height_normal
            spec["textures"][normal_input] = write(bump["file"])
        specs[name] = spec
    print(f"Wrote {len(list(TEXTURES.glob('kitt_*')))} textures to {TEXTURES}")
    return specs


if __name__ == "__main__":
    build()
