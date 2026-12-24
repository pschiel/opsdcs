"""Read the V-Ray materials of Knight_Rider_Vray.zip into kitt_vray_materials.json (next to this script).

Run with system Python. 3ds Max and V-Ray are not needed, and nothing in the .max file is executed:
    uv run --no-project --with olefile python read_vray_materials.py

Only needed again if the .max file changes: build_kitt.py reads the JSON.

The .max file is an OLE container. Its "Scene" stream holds one chunk per object: u16 id, u32 size
(top bit: the chunk contains chunks; size 0: a u64 size follows). An object's id is its index in
"ClassDirectory3". Chunk 2034/2035 lists the objects that it references by position, 100e is one
parameter (u16 id, u16 type, 11 bytes, value), 0962 the name of a node, 4001 the name of a material.
"""

import json
import os
import struct
from pathlib import Path

import olefile

WORK = Path(os.environ.get("KITT_WORK", "D:/Blender/Vehicles/KITT"))
MAX_FILE = WORK / "Knight_Rider_Vray" / "Knight_Rider.max"
OUTPUT = Path(__file__).resolve().with_name("kitt_vray_materials.json")
STUDIO = {"Sky", "geo_floor"}  # not part of the car

# VRayMtl parameters: first block (basic) and second block (BRDF)
BASIC = {0x01: "diffuse", 0x02: "reflection", 0x03: "glossiness", 0x08: "fresnel", 0x3F: "reflection_ior",
         0x41: "lock_ior", 0x5B: "metalness", 0x05: "refraction", 0x09: "refraction_ior",
         0x60: "coat_amount", 0x62: "coat_glossiness", 0x63: "coat_ior"}
USE_ROUGHNESS = 0x59  # glossiness holds the roughness
TEXTURE_SLOTS = {100: "diffuse_map", 103: "bump_map", 113: "diffuse_roughness_map"}


def chunks(data, position=0, end=None):
    end = len(data) if end is None else end
    while position + 6 <= end:
        chunk, size = struct.unpack_from("<HI", data, position)
        header, flag = 6, 1 << 31
        if size == 0:
            size, = struct.unpack_from("<Q", data, position + 6)
            header, flag = 14, 1 << 63
        container, size = bool(size & flag), size & (flag - 1)
        if size < header or position + size > end:
            raise ValueError(f"Invalid chunk {chunk:04x} at {position}")
        yield chunk, container, position + header, position + size
        position += size


class Scene:
    def __init__(self, path):
        with olefile.OleFileIO(str(path)) as ole:
            self.data = ole.openstream("Scene").read()
            directory = ole.openstream("ClassDirectory3").read()
            assets = ole.openstream("FileAssetMetaData3").read()
        self.classes = []
        for chunk, _, start, end in chunks(directory):
            if chunk == 0x2040:
                self.classes.append(next((directory[a:b].decode("utf-16le") for c, _, a, b
                                          in chunks(directory, start, end) if c == 0x2042), ""))
        _, _, start, end = next(chunks(self.data))
        self.objects = list(chunks(self.data, start, end))
        self.assets = {}
        position = 0
        while position + 16 < len(assets):  # id, then three length-prefixed strings: type, name, path
            key = assets[position:position + 16]
            position += 16
            for _ in range(3):
                length, = struct.unpack_from("<I", assets, position)
                text = assets[position + 4:position + 4 + 2 * length].decode("utf-16le")
                position += 4 + 2 * length + 2
            self.assets[key] = text.split("\\")[-1]

    def kind(self, index):
        chunk = self.objects[index][0]
        return self.classes[chunk] if chunk < len(self.classes) else ""

    def parts(self, index):
        _, container, start, end = self.objects[index]
        return list(chunks(self.data, start, end)) if container else []

    def references(self, index):
        for chunk, _, start, end in self.parts(index):
            if chunk not in (0x2034, 0x2035):
                continue
            values = struct.unpack_from(f"<{(end - start) // 4}i", self.data, start)
            pairs = enumerate(values) if chunk == 0x2034 else zip(values[1::2], values[2::2])
            return {slot: target for slot, target in pairs if 0 <= target < len(self.objects)}
        return {}

    def node_name(self, index):
        return next((self.data[a:b].decode("utf-16le") for c, _, a, b in self.parts(index) if c == 0x0962), "")

    def material_name(self, index):
        def find(start, end):
            for chunk, container, a, b in chunks(self.data, start, end):
                if chunk == 0x4001:
                    return self.data[a:b].decode("utf-16le").rstrip("\0")
                if container and chunk in (0x4000, 0x21B0, 0x5431, 0x1000):
                    found = find(a, b)
                    if found:
                        return found
            return ""
        _, container, start, end = self.objects[index]
        return find(start, end) if container else ""

    def parameters(self, index):
        """One dictionary per ParamBlock2 of the object, in order."""
        blocks = []
        for target in self.references(index).values():
            if self.kind(target) != "ParamBlock2":
                continue
            block = {}
            for chunk, _, start, end in self.parts(target):
                if chunk != 0x100E or end - start < 19:
                    continue
                key, kind = struct.unpack_from("<HH", self.data, start)
                size = end - start - 15
                if size in (12, 16) and kind & 0x7FF == 2 or size == 16:
                    block[key] = [round(v, 4) for v in struct.unpack_from(f"<{size // 4}f", self.data, start + 15)][:3]
                elif size == 4:
                    form = "<f" if kind & 0x7FF in (0, 5, 6, 7, 11) else "<i"
                    value, = struct.unpack_from(form, self.data, start + 15)
                    block[key] = round(value, 4) if form == "<f" else value
            blocks.append(block)
        return blocks

    def files(self, index, seen=None):
        """Image files of a texture and everything below it."""
        seen = set() if seen is None else seen
        if index in seen:
            return []
        seen.add(index)
        _, _, start, end = self.objects[index]
        data = self.data[start:end]
        found = [name for key, name in self.assets.items() if key in data] if len(data) < 200000 else []
        for target in self.references(index).values():
            found += self.files(target, seen)
        return list(dict.fromkeys(found))


def texture(scene, index):
    kind = scene.kind(index)
    if kind == "Falloff":
        block = scene.parameters(index)[0]
        return {"kind": kind, "colors": [block[0], block[4]]}
    files = scene.files(index)
    if len(files) != 1:
        raise ValueError(f"Expected one file for {kind} {index}: {files}")
    return {"kind": kind, "file": files[0]}


def read_vray(scene, index):
    blocks = scene.parameters(index)
    result = {name: blocks[0][key] for key, name in BASIC.items()}
    result["use_roughness"] = blocks[1][USE_ROUGHNESS]
    for slot, name in TEXTURE_SLOTS.items():
        target = blocks[3].get(slot, -1)
        if isinstance(target, int) and target >= 0 and blocks[3].get(slot + 50, 1):
            result[name] = {**texture(scene, target), "amount": blocks[3].get(slot + 100)}
    return result


def main():
    scene = Scene(MAX_FILE)
    materials, objects, skipped = {}, {}, {}

    def add(index, prefix=""):
        name = prefix + scene.material_name(index)
        data = read_vray(scene, index)
        if materials.setdefault(name, data) != data:
            raise ValueError(f"Two different materials are called {name}")
        return name

    for node in range(len(scene.objects)):
        if scene.kind(node) != "Node":
            continue
        name, index = scene.node_name(node), scene.references(node).get(3)
        if index is None or name in STUDIO:
            continue
        kind = scene.kind(index)
        if kind == "VRayMtl":
            objects[name] = [add(index)]
        elif kind in ("Multi/Sub-Object", "VRayBlendMtl"):
            # Sub-materials in slot order; a blend has its base first, then its coats
            pending = [scene.references(index)] + [
                scene.references(target) for target in scene.references(index).values()
                if scene.kind(target) == "ParamBlock2"]
            subs = [target for group in pending for _, target in sorted(group.items())
                    if scene.kind(target) == "VRayMtl"]
            prefix = scene.material_name(index) + "_"
            objects[name] = [add(target, prefix) for target in dict.fromkeys(subs)]
        else:
            skipped[name] = f"{kind} {scene.material_name(index)}"
    result = {"objects": dict(sorted(objects.items())), "not_vray": dict(sorted(skipped.items())),
              "materials": dict(sorted(materials.items()))}
    text = json.dumps(result, indent=1)
    OUTPUT.write_text(text + "\n", encoding="utf-8", newline="\n")
    print(f"Wrote {OUTPUT}: {len(objects)} objects, {len(materials)} materials; not V-Ray: {skipped}")


if __name__ == "__main__":
    main()
