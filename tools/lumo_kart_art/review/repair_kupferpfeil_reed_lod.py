#!/usr/bin/env python3
"""Repair only the seven pinned Kupferpfeil LOD2 radiator reeds.

Original LOD1 triangle attributes are transplanted without re-export, remeshing,
normal generation, UV projection, or global decimation. This authors a separate
candidate; the unchanged canonical BVH and engine round trip remain mandatory.
"""
from __future__ import annotations
import argparse
import collections
import copy
import hashlib
import json
import os
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare_triangle_attributes import accessor, oriented_min, read_glb, signature
from inspect_component_lods import inventory

SPEC_SHA256 = "b3285180ba3ca730c6a50fbdbdac4f3f203ea4c5d39a39525ec0a3eca993c44d"
SOURCE_SHA256 = "87cc667ba9049fc58132876f34762d793447d8e2b2864ce45cfafb8365ec92ee"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def require_fresh_root(output, source):
    output = output.absolute()
    for part in (output, *output.parents):
        if part.is_symlink():
            raise ValueError("Candidate output may not traverse symlinks")
    if output.exists():
        raise ValueError("Candidate output root must be new")
    output = output.resolve(strict=False)
    protected = [source.resolve().parent]
    for ancestor in source.resolve().parents:
        if (ancestor / "project.godot").is_file() or (ancestor / ".git").exists():
            protected.append(ancestor)
            break
    if any(output == path or path in output.parents for path in protected):
        raise ValueError("Candidate output overlaps source model directory or repository")
    output.mkdir(parents=True, exist_ok=False)
    return output


def find_primitive(doc, node_name, material):
    nodes = [n for n in doc["nodes"] if n.get("name") == node_name and "mesh" in n]
    if len(nodes) != 1:
        raise ValueError("Expected exactly one named mesh node")
    node = nodes[0]
    if any(k in node for k in ("skin", "weights")):
        raise ValueError("Skinned or morphed source is outside this operation")
    offset = 0
    found = []
    for primitive in doc["meshes"][node["mesh"]]["primitives"]:
        if primitive.get("mode", 4) != 4 or "targets" in primitive or "extensions" in primitive:
            raise ValueError("Unsupported primitive representation")
        if "indices" not in primitive:
            raise ValueError("Pinned source must be indexed")
        count = doc["accessors"][primitive["indices"]]["count"]
        if count % 3:
            raise ValueError("Incomplete source triangle")
        if doc["materials"][primitive["material"]]["name"] == material:
            found.append((node, primitive, offset))
        offset += count // 3
    if len(found) != 1:
        raise ValueError("Expected exactly one source material primitive")
    return found[0]


def read_primitive(doc, binary, primitive):
    attributes = {k: accessor(doc, binary, i)[0] for k, i in primitive["attributes"].items()}
    counts = {len(v) for v in attributes.values()}
    if len(counts) != 1:
        raise ValueError("Mismatched source attribute counts")
    rows, spec = accessor(doc, binary, primitive["indices"])
    if spec["componentType"] not in (5121, 5123, 5125) or spec["type"] != "SCALAR":
        raise ValueError("Unsupported index encoding")
    indices = [int.from_bytes(row, "little") for row in rows]
    if any(i >= next(iter(counts)) for i in indices):
        raise ValueError("Out of range source index")
    return attributes, indices, spec


def triangle_counter(attributes, indices, triangles):
    semantics = tuple(sorted(attributes))
    result = collections.Counter()
    for i in triangles:
        if i < 0 or i * 3 + 3 > len(indices):
            raise ValueError("Selected triangle exceeds pinned primitive")
        rows = tuple(b"".join(attributes[k][vertex] for k in semantics)
                     for vertex in indices[i * 3:i * 3 + 3])
        result[oriented_min(rows)] += 1
    return result


def append_accessor(doc, binary, original_spec, rows, target):
    data = b"".join(rows)
    binary += b"\0" * (-len(binary) % 4)
    offset = len(binary)
    binary += data
    view = len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer": 0, "byteOffset": offset, "byteLength": len(data), "target": target})
    spec = copy.deepcopy(original_spec)
    for key in ("byteOffset", "sparse"):
        spec.pop(key, None)
    spec.update(bufferView=view, count=len(rows))
    if "min" in spec or "max" in spec:
        component = spec["componentType"]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[spec["type"]]
        fmt = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}[component]
        values = [struct.unpack("<" + fmt * width, row) for row in rows]
        spec["min"] = [min(v[i] for v in values) for i in range(width)]
        spec["max"] = [max(v[i] for v in values) for i in range(width)]
    index = len(doc["accessors"])
    doc["accessors"].append(spec)
    return index


def encode_glb(doc, binary):
    doc["buffers"][0]["byteLength"] = len(binary)
    binary += b"\0" * (-len(binary) % 4)
    encoded = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    total = 12 + 8 + len(encoded) + 8 + len(binary)
    return (struct.pack("<III", 0x46546C67, 2, total) +
            struct.pack("<II", len(encoded), 0x4E4F534A) + encoded +
            struct.pack("<II", len(binary), 0x004E4942) + binary)


def repair(source, spec_path, output_root):
    source_bytes = source.read_bytes()
    if digest(source_bytes) != SOURCE_SHA256:
        raise ValueError("Source GLB hash does not match the immutable original")
    spec_bytes = spec_path.read_bytes()
    if digest(spec_bytes) != SPEC_SHA256:
        raise ValueError("Transfer selection is not the verified seven-part specification")
    plan = json.loads(spec_bytes)
    if plan["source_sha256"] != SOURCE_SHA256:
        raise ValueError("Transfer source binding differs")
    original_doc, original_binary, _ = read_glb(source)
    if len(original_doc["buffers"]) != 1 or "uri" in original_doc["buffers"][0]:
        raise ValueError("Only one embedded binary buffer is supported")
    donor_node, donor, donor_offset = find_primitive(original_doc, plan["donor_node"], plan["material"])
    target_node, target, target_offset = find_primitive(original_doc, plan["target_node"], plan["material"])
    transform = lambda n: {k: v for k, v in n.items() if k not in ("mesh", "name")}
    if transform(donor_node) != transform(target_node):
        raise ValueError("Donor and target mesh frames differ")
    donor_attributes, donor_indices, _ = read_primitive(original_doc, original_binary, donor)
    target_attributes, target_indices, index_spec = read_primitive(original_doc, original_binary, target)
    if set(donor_attributes) != set(target_attributes):
        raise ValueError("Donor and target vertex semantics differ")
    removed = [i - target_offset for part in plan["parts"] for i in part["target_source_triangle_indices"]]
    donated = [i - donor_offset for part in plan["parts"] for i in part["donor_source_triangle_indices"]]
    if len(set(removed)) != 14 or len(set(donated)) != 84:
        raise ValueError("The exact seven-part transfer count differs")
    if len(removed) != len(set(removed)) or len(donated) != len(set(donated)):
        raise ValueError("Duplicate transfer triangles")
    removed_counter = triangle_counter(target_attributes, target_indices, removed)
    donor_counter = triangle_counter(donor_attributes, donor_indices, donated)

    copied = {k: list(rows) for k, rows in target_attributes.items()}
    kept_indices = [v for i in range(len(target_indices) // 3) if i not in set(removed)
                    for v in target_indices[i * 3:i * 3 + 3]]
    donor_vertices = {}
    for triangle in donated:
        for old_vertex in donor_indices[triangle * 3:triangle * 3 + 3]:
            if old_vertex not in donor_vertices:
                donor_vertices[old_vertex] = len(copied["POSITION"])
                for semantic in copied:
                    copied[semantic].append(donor_attributes[semantic][old_vertex])
            kept_indices.append(donor_vertices[old_vertex])
    index_width = {5121: 1, 5123: 2, 5125: 4}[index_spec["componentType"]]
    if max(kept_indices) >= 1 << (8 * index_width):
        raise ValueError("Transfer exceeds the original index encoding")
    doc, binary = copy.deepcopy(original_doc), bytearray(original_binary)
    _, new_target, _ = find_primitive(doc, plan["target_node"], plan["material"])
    for semantic, rows in copied.items():
        new_target["attributes"][semantic] = append_accessor(
            doc, binary, original_doc["accessors"][target["attributes"][semantic]], rows, 34962)
    new_target["indices"] = append_accessor(
        doc, binary, index_spec, [i.to_bytes(index_width, "little") for i in kept_indices], 34963)
    output_bytes = encode_glb(doc, binary)
    root = require_fresh_root(output_root, source)
    model_path, receipt_path = root / "kupferpfeil-reed-lod2-candidate.glb", root / "repair-receipt.json"
    running = {"status": "RUNNING_NOT_ACCEPTED", "production_registered": False}
    receipt_path.write_text(json.dumps(running, indent=2) + "\n")
    try:
        with model_path.open("xb") as stream:
            stream.write(output_bytes)
        before, after = signature(source), signature(model_path)
        preservation = []
        for node_name, mesh in before["meshes"].items():
            other = after["meshes"][node_name]
            if mesh["transform"] != other["transform"]:
                raise ValueError("An original node transform changed")
            for material, surface in mesh["surfaces"].items():
                expected = surface["triangles"]
                if node_name == plan["target_node"] and material == plan["material"]:
                    expected = expected - removed_counter + donor_counter
                if other["surfaces"][material]["triangles"] != expected:
                    raise ValueError("Unexpected triangle or attribute mutation")
                preservation.append({"node": node_name, "material": material,
                                     "exact_triangle_attributes_match_expected": True,
                                     "original_surface_unchanged": not (node_name == plan["target_node"] and material == plan["material"])})
        actual_doc, actual_binary, _ = read_glb(model_path)
        if actual_binary[:len(original_binary)] != original_binary:
            raise ValueError("Original binary buffer prefix changed")
        if actual_doc["materials"] != original_doc["materials"] or actual_doc["nodes"] != original_doc["nodes"]:
            raise ValueError("Original materials or nodes changed")
        components = inventory(model_path)
        lods = {name: {"triangles": value["triangles"], "open_components": value["open_components"],
                      "components": len(value["components"])} for name, value in components["meshes"].items()}
        if lods["LOD2"]["triangles"] != 2624 or lods["LOD2"]["open_components"] != 0:
            raise ValueError("The repaired raw component diagnostic is not closed")
        receipt = {
            "status": "AUTHORED_REED_CANDIDATE_CANONICAL_AND_ENGINE_QA_PENDING",
            "source_sha256": digest(source_bytes), "source_spec_sha256": digest(spec_bytes),
            "candidate_sha256": digest(output_bytes), "candidate_bytes": len(output_bytes),
            "script_sha256": digest(Path(__file__).read_bytes()),
            "source_commit": plan["source_commit"], "removed_target_triangles": 14,
            "copied_original_donor_triangles": 84, "lod2_triangle_delta": 70,
            "original_binary_prefix_unchanged": True, "materials_and_nodes_unchanged": True,
            "preservation": preservation, "scalar_component_diagnostic": lods,
            "budget_scope": "Authored counts reported explicitly; no inherited Meshy budget or threshold is introduced or changed.",
            "canonical_verifier_executed": False, "godot_import_executed": False,
            "complete_skin_bvh_executed": False, "seat_geometry_repaired": False,
            "production_registered": False,
        }
        receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
        return receipt
    except Exception as error:
        receipt_path.write_text(json.dumps({"status": "FAIL", "error": str(error), "production_registered": False}, indent=2) + "\n")
        raise


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--selection", type=Path, default=Path(__file__).with_name("kupferpfeil_reed_lod2_transfer.json"))
    parser.add_argument("--output-root", type=Path, required=True)
    args = parser.parse_args()
    report = repair(args.source, args.selection, args.output_root)
    print(json.dumps({k: v for k, v in report.items() if k not in ("preservation",)}))


if __name__ == "__main__":
    main()

