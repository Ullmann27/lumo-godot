#!/usr/bin/env python3
"""Inspect every unchanged original Root/Pelvis channel using only GLB bytes."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

EXPECTED = "e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524"


def inspect(path):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != EXPECTED:
        raise ValueError("Original facial GLB changed")
    if raw[:4] != b"glTF" or struct.unpack_from("<II", raw, 4) != (2, len(raw)):
        raise ValueError("Invalid GLB")
    offset, gltf, binary = 12, None, None
    while offset < len(raw):
        length, kind = struct.unpack_from("<II", raw, offset)
        chunk = raw[offset + 8:offset + 8 + length]
        if len(chunk) != length:
            raise ValueError("Incomplete original GLB chunk")
        offset += 8 + length
        if kind == 0x4E4F534A:
            gltf = json.loads(chunk)
        elif kind == 0x004E4942:
            binary = chunk
    if gltf is None or binary is None:
        raise ValueError("Missing original GLB chunk")

    def values(index):
        accessor = gltf["accessors"][index]
        if "sparse" in accessor or accessor["componentType"] != 5126:
            raise ValueError("Unsupported original channel accessor")
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[accessor["type"]]
        view = gltf["bufferViews"][accessor["bufferView"]]
        if view["buffer"] != 0:
            raise ValueError("Unexpected external channel buffer")
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = view.get("byteStride", width * 4)
        return [list(struct.unpack_from("<" + "f" * width, binary, start + i * stride))
                for i in range(accessor["count"])]

    tracks = []
    for animation in gltf["animations"]:
        for channel in animation["channels"]:
            target = channel["target"]
            node = gltf["nodes"][target["node"]]
            if node.get("name") not in ("Root", "Pelvis"):
                continue
            sampler = animation["samplers"][channel["sampler"]]
            tracks.append({"animation": animation["name"], "node": node["name"],
                           "node_index": target["node"], "target": target["path"],
                           "interpolation": sampler.get("interpolation", "LINEAR"),
                           "times": [v[0] for v in values(sampler["input"])],
                           "values": values(sampler["output"])})
    return {"status": "READ_ONLY_ALL_ORIGINAL_ROOT_CHANNELS", "source_glb_sha256": EXPECTED,
            "source_glb_bytes": len(raw), "animation_names": [a["name"] for a in gltf["animations"]],
            "tracks": tracks, "engine_run": False, "models_or_poses_changed": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result = inspect(args.source)
    with args.output.open("x", encoding="utf-8") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")
    print(json.dumps({"source_glb_sha256": result["source_glb_sha256"],
                     "output_sha256": hashlib.sha256(args.output.read_bytes()).hexdigest(),
                     "root_translations": [{"animation": t["animation"], "interpolation": t["interpolation"],
                                            "keys": len(t["times"]), "first": t["values"][0],
                                            "minimum": [min(v[i] for v in t["values"]) for i in range(3)],
                                            "maximum": [max(v[i] for v in t["values"]) for i in range(3)]}
                                           for t in result["tracks"] if t["node"] == "Root" and t["target"] == "translation"]}, indent=2))
