#!/usr/bin/env python3
"""Compare every oriented GLB triangle's exact source attribute bytes.

This is a read-only diagnostic: no welding, tolerance, dropped triangles,
topology acceptance, or surface repair is applied.
"""
import argparse
import collections
import hashlib
import json
import pathlib
import struct


def read_glb(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<III", data)
    if (magic, version, length) != (0x46546C67, 2, len(data)):
        raise ValueError("Invalid GLB header")
    chunks = {}
    offset = 12
    while offset < length:
        size, kind = struct.unpack_from("<II", data, offset)
        offset += 8
        if offset + size > length or kind in chunks:
            raise ValueError("Invalid or duplicate GLB chunk")
        chunks[kind] = data[offset:offset + size]
        offset += size
    return json.loads(chunks[0x4E4F534A]), chunks[0x004E4942], hashlib.sha256(data).hexdigest()


def accessor(doc, binary, index):
    spec = doc["accessors"][index]
    if "sparse" in spec:
        raise ValueError("Sparse accessor is outside this exact diagnostic")
    widths = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
    sizes = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    size = widths[spec["componentType"]] * sizes[spec["type"]]
    view = doc["bufferViews"][spec["bufferView"]]
    if view.get("buffer", 0) != 0:
        raise ValueError("External buffer is outside this diagnostic")
    stride = view.get("byteStride", size)
    start = view.get("byteOffset", 0) + spec.get("byteOffset", 0)
    end = view.get("byteOffset", 0) + view["byteLength"]
    if stride < size or start + max(0, spec["count"] - 1) * stride + size > end:
        raise ValueError("Accessor exceeds buffer view")
    rows = [binary[start + i * stride:start + i * stride + size]
            for i in range(spec["count"])]
    return rows, spec


def oriented_min(triangle):
    return min(triangle, triangle[1:] + triangle[:1], triangle[2:] + triangle[:2])


def signature(path):
    doc, binary, sha = read_glb(path)
    meshes = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        name = node["name"]
        if name in meshes:
            raise ValueError("Duplicate mesh node name")
        surfaces = {}
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            if primitive.get("mode", 4) != 4 or "targets" in primitive:
                raise ValueError("Only original TRIANGLES without morph targets are supported")
            material = doc["materials"][primitive["material"]]["name"]
            if material in surfaces:
                raise ValueError("Duplicate material primitive")
            attributes = {k: accessor(doc, binary, i)[0]
                          for k, i in primitive["attributes"].items()}
            counts = {len(rows) for rows in attributes.values()}
            if len(counts) != 1:
                raise ValueError("Attribute counts differ")
            count = counts.pop()
            semantics = tuple(sorted(attributes))
            vertices = [b"".join(attributes[k][i] for k in semantics)
                        for i in range(count)]
            if "indices" in primitive:
                rows, spec = accessor(doc, binary, primitive["indices"])
                if spec["type"] != "SCALAR" or spec["componentType"] not in (5121, 5123, 5125):
                    raise ValueError("Invalid indices")
                indices = [int.from_bytes(v, "little") for v in rows]
            else:
                indices = list(range(count))
            if len(indices) % 3 or any(i >= count for i in indices):
                raise ValueError("Invalid triangle index array")
            triangles = collections.Counter(oriented_min(tuple(vertices[j] for j in indices[i:i+3]))
                                            for i in range(0, len(indices), 3))
            positions = collections.Counter(oriented_min(tuple(attributes["POSITION"][j] for j in indices[i:i+3]))
                                            for i in range(0, len(indices), 3))
            surfaces[material] = {"semantics": semantics, "triangles": triangles,
                                  "positions": positions, "count": len(indices) // 3}
        meshes[name] = {"surfaces": surfaces, "transform": {k: v for k, v in node.items() if k not in ("mesh", "name")}}
    return {"sha256": sha, "meshes": meshes}


def compare(base, other):
    result = {}
    for name in sorted(base["meshes"].keys() | other["meshes"].keys()):
        left = base["meshes"].get(name)
        right = other["meshes"].get(name)
        if left is None or right is None:
            raise ValueError("Missing original mesh")
        result[name] = {"node_transform_identical": left["transform"] == right["transform"],
                        "surfaces": {}}
        for material in sorted(left["surfaces"].keys() | right["surfaces"].keys()):
            a, b = left["surfaces"].get(material), right["surfaces"].get(material)
            if a is None or b is None:
                raise ValueError("Missing original material surface")
            if a["semantics"] != b["semantics"]:
                raise ValueError("Vertex semantic set changed")
            result[name]["surfaces"][material] = {
                "triangles_original": a["count"], "triangles_other": b["count"],
                "identical_oriented_triangle_attributes": a["triangles"] == b["triangles"],
                "identical_oriented_triangle_positions": a["positions"] == b["positions"],
                "original_only_triangles_all_attributes": sum((a["triangles"] - b["triangles"]).values()),
                "other_only_triangles_all_attributes": sum((b["triangles"] - a["triangles"]).values()),
                "original_only_triangles_positions": sum((a["positions"] - b["positions"]).values()),
                "other_only_triangles_positions": sum((b["positions"] - a["positions"]).values()),
            }
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--original", type=pathlib.Path, required=True)
    parser.add_argument("--default", type=pathlib.Path, required=True)
    parser.add_argument("--candidate", type=pathlib.Path, required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    original, default, candidate = map(signature, (args.original, args.default, args.candidate))
    report = {
        "status": "READ_ONLY_EXACT_TRIANGLE_COMPARISON",
        "method": "Counter multiset of all original triangle vertex attribute bytes; cyclic rotation only; winding preserved; no tolerance or filters.",
        "source_commit": "4a9dd3485c441fbeb14559d53f904078d9eebedf",
        "script_sha256": hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "model_sha256": {"original": original["sha256"], "default": default["sha256"], "candidate": candidate["sha256"]},
        "default_against_original": compare(original, default),
        "candidate_against_original": compare(original, candidate),
        "production_registered": False,
    }
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"output": str(args.output), "sha256": hashlib.sha256(args.output.read_bytes()).hexdigest(),
                      "default": {name: {material: data["identical_oriented_triangle_attributes"] for material, data in mesh["surfaces"].items()}
                                  for name, mesh in report["default_against_original"].items()}}))


if __name__ == "__main__":
    main()

