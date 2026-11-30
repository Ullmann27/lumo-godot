#!/usr/bin/env python3
"""Count original authored light components directly from immutable GLB buffers."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import struct
import sys

DESIGNS = (
    "comet", "gecko_velo", "boru_rally", "glider", "nala_comet", "noa_tide",
    "iva_aurora", "turbo", "zuri_volt", "blitz", "terra", "koloss", "phantom", "stella",
)
MATERIALS = ("RearBrakeLens", "InsetCyanLens")


def read_glb(path: Path):
    data = path.read_bytes()
    magic, version, size = struct.unpack_from("<III", data)
    assert magic == 0x46546C67 and version == 2 and size == len(data)
    cursor, document, binary = 12, None, None
    while cursor < len(data):
        length, kind = struct.unpack_from("<II", data, cursor)
        payload = data[cursor + 8:cursor + 8 + length]
        if kind == 0x4E4F534A:
            document = json.loads(payload)
        elif kind == 0x004E4942:
            binary = payload
        cursor += 8 + length
    assert document is not None and binary is not None
    return document, binary, hashlib.sha256(data).hexdigest()


def accessor(document, binary, index):
    item = document["accessors"][index]
    assert "sparse" not in item
    view = document["bufferViews"][item["bufferView"]]
    code = {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[item["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[item["type"]]
    layout = struct.Struct("<" + code * width)
    stride = view.get("byteStride", layout.size)
    start = view.get("byteOffset", 0) + item.get("byteOffset", 0)
    return [layout.unpack_from(binary, start + vertex * stride)
            for vertex in range(item["count"])]


def components(points, indices):
    # Weld coincident vertices across normal/UV seams, then follow triangle edges.
    parents = list(range(len(points)))
    def root(index):
        while parents[index] != index:
            parents[index] = parents[parents[index]]
            index = parents[index]
        return index
    def join(a, b):
        a, b = root(a), root(b)
        if a != b:
            parents[b] = a
    positions = {}
    for index, point in enumerate(points):
        key = tuple(round(value, 5) for value in point)
        if key in positions:
            join(index, positions[key])
        else:
            positions[key] = index
    assert len(indices) % 3 == 0
    for offset in range(0, len(indices), 3):
        a, b, c = indices[offset:offset + 3]
        join(a, b)
        join(a, c)
    groups = {}
    for index in set(indices):
        groups.setdefault(root(index), []).append(points[index])
    boxes = []
    for group in groups.values():
        lower = [min(point[axis] for point in group) for axis in range(3)]
        upper = [max(point[axis] for point in group) for axis in range(3)]
        boxes.append({"minimum": lower, "maximum": upper,
                      "center": [(a + b) / 2 for a, b in zip(lower, upper)]})
    return sorted(boxes, key=lambda box: box["center"])


def main():
    project = Path(sys.argv[1])
    rows = []
    for design in DESIGNS:
        relative = f"assets/kart/production/fleet/{design}.glb"
        document, binary, digest = read_glb(project / relative)
        node = next(node for node in document["nodes"] if node.get("name") == "LOD0")
        result = {}
        for primitive in document["meshes"][node["mesh"]]["primitives"]:
            name = document["materials"][primitive["material"]].get("name")
            if name not in MATERIALS:
                continue
            assert primitive.get("mode", 4) == 4
            points = accessor(document, binary, primitive["attributes"]["POSITION"])
            indices = ([item[0] for item in accessor(document, binary, primitive["indices"])]
                       if "indices" in primitive else list(range(len(points))))
            boxes = components(points, indices)
            assert name not in result
            result[name] = {"count": len(boxes), "source_local_bounds": boxes}
        rows.append({"id": design, "path": relative, "sha256": digest, "materials": result})
    print(json.dumps({"method": "raw GLB LOD0 triangle connectivity; coincident positions welded at 1e-5",
                      "vehicles": rows}, indent=2))


if __name__ == "__main__":
    main()
