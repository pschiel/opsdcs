"""Build bounding-box sling-cargo collision EDMs with the ED Blender exporter.

Cargo targets are loaded from ``cargo_collision_bounds.json``. Its live
SSE ``getDesc().box`` values use DCS coordinates ``(x forward, y up, z right)``;
this script converts them to Blender ``(X forward, Y left, Z up)``.

Each of the eight required named corner helpers contains three orthogonal edges
extending inward from its corner. Run this file in a separate background Blender
process with the official ED exporter enabled. Existing EDMs are not backed up.
"""

from pathlib import Path
import json
import shutil

import bpy


SOURCE_SHAPES = Path(__file__).resolve().parents[1]
BOUNDS_PATH = Path(__file__).with_name("cargo_collision_bounds.json")
SAVED_GAMES_MODS = Path.home() / "Saved Games" / "DCS" / "Mods" / "tech"
VWV_SHAPES = SAVED_GAMES_MODS / "[VWV] buildings" / "Shapes"
INSTALLED_CARGO_SHAPES = SAVED_GAMES_MODS / "sling-cargo" / "Shapes"

DEFAULT_CONTACT_Z = -0.0245
DEFAULT_LINE_LENGTH = 0.30

# Copy an entry to add a static. box_min/box_max are unmodified DCS descriptor
# coordinates. The first output is exported; any remaining outputs are mirrors.
TARGETS = {
    "conex": {
        "name": "VWV_Conex",
        "outputs": (VWV_SHAPES / "vwv_us_connex_collision.edm",),
        "box_min": (-0.68046396970749, 0.0, -0.92091888189316),
        "box_max": (0.63874095678329, 3.1285638809204, 0.9872938990593),
    },
    "m113": {
        "name": "VWV_M113",
        "outputs": (VWV_SHAPES / "vwv_us_m113_collision.edm",),
        "box_min": (-2.5167143344879, -0.0022796429693699, -1.3715417385101),
        "box_max": (2.4444811344147, 2.5134007930756, 1.3715417385101),
    },
    "m777": {
        "name": "M777",
        "outputs": (
            SOURCE_SHAPES / "oc_ch_usa_m777_collision.edm",
            INSTALLED_CARGO_SHAPES / "oc_ch_usa_m777_collision.edm",
        ),
        "box_min": (-5.7742486000061, -0.23032204806805, -2.8072915077209),
        "box_max": (4.6358337402344, 1.4906295537949, 2.8288345336914),
    },
}


def load_cargo_targets():
    with BOUNDS_PATH.open(encoding="utf-8") as file:
        data = json.load(file)

    rows = data["results"]
    if data["invalidCount"] != 0 or len(rows) != data["sourceTargetCount"]:
        raise ValueError(f"Incomplete cargo bounds inventory: {BOUNDS_PATH}")

    for row in rows:
        if not row["boundsValid"]:
            raise ValueError(f"Invalid bounds for {row['typeName']}")
        key = row["typeName"]
        box = row["box"]
        collision_name = f"{key}_collision.edm"
        TARGETS[key] = {
            "name": key,
            "outputs": (
                SOURCE_SHAPES / collision_name,
                INSTALLED_CARGO_SHAPES / collision_name,
            ),
            "lods": (
                SOURCE_SHAPES / row["lods"],
                INSTALLED_CARGO_SHAPES / row["lods"],
            ),
            "box_min": tuple(box["min"][axis] for axis in ("x", "y", "z")),
            "box_max": tuple(box["max"][axis] for axis in ("x", "y", "z")),
        }


load_cargo_targets()


def clear_scene():
    if bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mesh in tuple(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def add_mesh(name, vertices, edges, faces, kind):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, edges, faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.EDMProps.SPECIAL_TYPE = kind
    return obj


def add_corner_lines(name, corner, directions, line_length):
    x, y, z = corner
    x_direction, y_direction, z_direction = directions
    vertices = [
        corner,
        (x + x_direction * line_length, y, z),
        (x, y + y_direction * line_length, z),
        (x, y, z + z_direction * line_length),
    ]
    add_mesh(name, vertices, [(0, 1), (0, 2), (0, 3)], [], "COLLISION_LINE")


def copy_output(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    try:
        if source.samefile(destination):
            return
    except FileNotFoundError:
        pass
    shutil.copy2(source, destination)


def update_lods_references(spec, collision_name):
    expected = f'collision_shell = "{collision_name}"'
    for path in spec.get("lods", ()):
        if expected not in path.read_text(encoding="utf-8"):
            raise ValueError(f"{path} does not reference {collision_name}")


def build_target(key, overwrite=False):
    spec = TARGETS[key]
    outputs = tuple(Path(path) for path in spec["outputs"])
    output = outputs[0]
    if output.exists() and not overwrite:
        raise FileExistsError(f"Refusing to overwrite an existing EDM: {output}")

    box_min = spec["box_min"]
    box_max = spec["box_max"]
    if any(minimum >= maximum for minimum, maximum in zip(box_min, box_max)):
        raise ValueError(f"Invalid descriptor bounds for {key}: {box_min}, {box_max}")

    clear_scene()
    x_min, x_max = box_min[0], box_max[0]
    y_min, y_max = -box_max[2], -box_min[2]
    collision_bottom = spec.get("contact_z", DEFAULT_CONTACT_Z)
    collision_top = spec.get("collision_top", box_max[1])
    line_length = spec.get("line_length", DEFAULT_LINE_LENGTH)

    vertices = [
        (x, y, z)
        for z in (collision_bottom, collision_top)
        for y in (y_min, y_max)
        for x in (x_min, x_max)
    ]
    faces = [
        (0, 2, 3, 1),
        (4, 5, 7, 6),
        (0, 1, 5, 4),
        (2, 6, 7, 3),
        (0, 4, 6, 2),
        (1, 3, 7, 5),
    ]
    add_mesh(f"{spec['name']}_Collision_Shell", vertices, [], faces, "COLLISION_SHELL")

    for name, x, y in (
        ("ENGINE_R", x_min, y_min),
        ("MTG_L", x_min, y_max),
        ("RIGHT_GEAR_BOX", x_max, y_min),
        ("MTG_L_BOTTOM", x_max, y_max),
    ):
        add_corner_lines(
            name,
            (x, y, collision_bottom),
            (1 if x == x_min else -1, 1 if y == y_min else -1, 1),
            line_length,
        )

    for name, x, y in (
        ("NOSE_RIGHT_SIDE", x_min, y_min),
        ("NOSE_LEFT_SIDE", x_min, y_max),
        ("NOSE_CENTER", x_max, y_min),
        ("PYLONL", x_max, y_max),
    ):
        add_corner_lines(
            name,
            (x, y, collision_top),
            (1 if x == x_min else -1, 1 if y == y_min else -1, -1),
            line_length,
        )

    output.parent.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.edm.export(filepath=str(output), check_existing=not overwrite)
    if "FINISHED" not in result or not output.is_file() or output.stat().st_size == 0:
        raise RuntimeError(f"EDM export failed for {key}: {result}")

    for mirror in outputs[1:]:
        copy_output(output, mirror)
    update_lods_references(spec, output.name)
    print(f"Exported {key}: {output} ({output.stat().st_size} bytes)")
    return outputs


def build(overwrite=False, keys=None):
    selected = tuple(keys) if keys is not None else tuple(TARGETS)
    return {key: build_target(key, overwrite=overwrite) for key in selected}


if __name__ == "__main__":
    build(overwrite=True)
