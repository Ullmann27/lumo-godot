#!/usr/bin/env python3
"""Verify the shipped Meshy LOD family from binary files without Blender.

This check establishes source integrity and geometry/import contracts only.
Godot renderer comparisons and Android acceptance remain separate checks.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import struct
_quality_spec = importlib.util.spec_from_file_location("meshy_lod_independent_quality", Path(__file__).with_name("meshy_lod_quality.py"))
_quality = importlib.util.module_from_spec(_quality_spec)
_quality_spec.loader.exec_module(_quality)
OriginalCharts, topology, final_normal_metrics = _quality.OriginalCharts, _quality.topology, _quality.final_normal_metrics


SOURCE_MANIFEST = "assets/kart/production/meshy/manifest.json"
SOURCE_MANIFEST_SHA256 = "763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31"
LOD_DIRECTORY = "assets/kart/production/meshy_lods"
LOD_BUDGETS = {1: 14000, 2: 12500}
LOD1_FINE_DESIGNS = {"comet", "glider", "phantom", "stella", "turbo"}
COMPONENTS = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class Geometry:
    def __init__(self, path: Path):
        self.path = path
        self.raw = path.read_bytes()
        require(len(self.raw) >= 28, f"Truncated GLB: {path}")
        magic, version, length = struct.unpack_from("<4sII", self.raw)
        require((magic, version, length) == (b"glTF", 2, len(self.raw)), f"GLB header: {path}")
        json_length, json_kind = struct.unpack_from("<II", self.raw, 12)
        require(json_kind == 0x4E4F534A and json_length % 4 == 0, f"JSON chunk: {path}")
        self.document = json.loads(self.raw[20:20 + json_length])
        binary_offset = 20 + json_length
        binary_length, binary_kind = struct.unpack_from("<II", self.raw, binary_offset)
        require(binary_kind == 0x004E4942 and binary_length % 4 == 0, f"BIN chunk: {path}")
        require(binary_offset + 8 + binary_length == length, f"Trailing or missing GLB bytes: {path}")
        self.binary = memoryview(self.raw)[binary_offset + 8:]
        require(len(self.document.get("buffers", [])) == 1, f"Buffer count: {path}")
        buffer = self.document["buffers"][0]
        require("uri" not in buffer and buffer["byteLength"] <= binary_length <= buffer["byteLength"] + 3,
                f"Embedded buffer bounds: {path}")
        meshes = self.document.get("meshes", [])
        require(len(meshes) == 1 and len(meshes[0].get("primitives", [])) == 1, f"Single surface: {path}")
        self.primitive = meshes[0]["primitives"][0]
        require(self.primitive.get("mode", 4) == 4, f"Triangle mode: {path}")
        attributes = self.primitive["attributes"]
        require(set(attributes) == {"POSITION", "NORMAL", "TEXCOORD_0"}, f"Attribute layout: {path}")
        self.positions = self.read_array(attributes["POSITION"], "VEC3", {5126})
        self.normals = self.read_array(attributes["NORMAL"], "VEC3", {5126})
        self.uvs = self.read_array(attributes["TEXCOORD_0"], "VEC2", {5126})
        self.indices = [value[0] for value in self.read_array(self.primitive["indices"], "SCALAR", {5121, 5123, 5125})]
        require(len(self.positions) == len(self.normals) == len(self.uvs) > 0, f"Attribute cardinality: {path}")
        require(len(self.indices) > 0 and len(self.indices) % 3 == 0, f"Triangle cardinality: {path}")
        require(min(self.indices) >= 0 and max(self.indices) < len(self.positions), f"Index range: {path}")
        self.triangles = len(self.indices) // 3
        self.minimum = tuple(min(v[axis] for v in self.positions) for axis in range(3))
        self.maximum = tuple(max(v[axis] for v in self.positions) for axis in range(3))
        self.extent = max(self.maximum[axis] - self.minimum[axis] for axis in range(3))
        require(self.extent > 0, f"Empty source extent: {path}")

    def read_array(self, index: int, expected_type: str, allowed_components: set[int]) -> list[tuple]:
        accessor = self.document["accessors"][index]
        require(accessor["type"] == expected_type and accessor["componentType"] in allowed_components,
                f"Accessor type: {self.path}")
        require("sparse" not in accessor and not accessor.get("normalized", False), f"Accessor encoding: {self.path}")
        view = self.document["bufferViews"][accessor["bufferView"]]
        require(view.get("buffer", 0) == 0, f"Accessor buffer: {self.path}")
        code, size = COMPONENTS[accessor["componentType"]]
        width = WIDTHS[expected_type]
        stride = view.get("byteStride", size * width)
        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        count = accessor["count"]
        require(count > 0 and stride >= size * width, f"Accessor size: {self.path}")
        end = offset + (count - 1) * stride + size * width
        require(end <= view.get("byteOffset", 0) + view["byteLength"] and end <= len(self.binary),
                f"Accessor bounds: {self.path}")
        unpacker = struct.Struct("<" + code * width)
        values = [unpacker.unpack_from(self.binary, offset + i * stride) for i in range(count)]
        require(all(math.isfinite(v) for row in values for v in row), f"Nonfinite attribute: {self.path}")
        return values


def validate_derivative(source: Geometry, path: Path, entry: dict, budget: int,
                        source_topology=None, source_charts=None) -> dict:
    geometry = Geometry(path)
    require(digest(geometry.raw) == entry["sha256"] and len(geometry.raw) == entry["bytes"], f"Export identity: {path}")
    require(0 < geometry.triangles <= budget and geometry.triangles == entry["triangles"], f"Triangle budget: {path}")
    require(geometry.triangles < source.triangles, f"Unreduced derivative: {path}")
    require(len(geometry.positions) < len(source.positions), f"Unreduced vertex buffer: {path}")
    require(entry["vertices"] == len(geometry.positions), f"Declared vertex count: {path}")
    require(entry["triangle_budget_proposal"] == budget, f"Fixed approved budget differs: {path}")
    require(len(set(geometry.indices)) == len(geometry.positions), f"Unreferenced vertices: {path}")
    document = geometry.document
    for key in ("materials", "images", "textures", "animations", "skins", "extensionsRequired", "extensionsUsed"):
        require(not document.get(key), f"Unexpected {key}: {path}")
    require("material" not in geometry.primitive and not geometry.primitive.get("targets"), f"Derivative surface contract: {path}")
    nodes = document.get("nodes", [])
    require(len(nodes) == 1 and nodes[0].get("mesh") == 0, f"Single source node: {path}")
    require(len(document.get("scenes", [])) == 1 and document["scenes"][0].get("nodes") == [0], f"Scene roots: {path}")
    identity = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
    for key, expected in (("matrix", identity), ("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]), ("scale", [1, 1, 1])):
        actual = nodes[0].get(key, expected)
        require(len(actual) == len(expected) and all(abs(a - b) <= 1e-7 for a, b in zip(actual, expected)), f"Source transform: {path}")
    normal_error = max(abs(math.sqrt(sum(c * c for c in normal)) - 1.0) for normal in geometry.normals)
    require(normal_error <= 0.001, f"Invalid normal: {path}")
    uv_min = [min(v[a] for v in source.uvs) for a in range(2)]
    uv_max = [max(v[a] for v in source.uvs) for a in range(2)]
    require(all(uv_min[a] - 1e-5 <= uv[a] <= uv_max[a] + 1e-5 for uv in geometry.uvs for a in range(2)), f"Source UV envelope: {path}")
    bbox_fraction = max(abs(a - b) for a, b in zip(geometry.minimum + geometry.maximum, source.minimum + source.maximum)) / source.extent
    require(geometry.minimum == source.minimum and geometry.maximum == source.maximum,
            f"Exact source bounding anchors: {path}")
    area_epsilon = max(1e-18, source.extent ** 2 * 1e-12)
    minimum_area = math.inf
    for i in range(0, len(geometry.indices), 3):
        a, b, c = (geometry.positions[index] for index in geometry.indices[i:i + 3])
        ab = [b[j] - a[j] for j in range(3)]
        ac = [c[j] - a[j] for j in range(3)]
        cross = (ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0])
        minimum_area = min(minimum_area, math.sqrt(sum(v * v for v in cross)) / 2)
    require(minimum_area > area_epsilon, f"Degenerate triangle: {path}")
    original_topology = source_topology if source_topology is not None else topology(source)
    derived_topology = topology(geometry)
    for key in ("boundary", "nonmanifold", "duplicates"):
        require(original_topology[key] == derived_topology[key], f"Source {key} set changed: {path}")
    require(original_topology["metrics"]["surface_components"] == derived_topology["metrics"]["surface_components"],
            f"Source surface components changed: {path}")
    charts = source_charts if source_charts is not None else OriginalCharts(source)
    chart_metrics = charts.validate(geometry)
    normal_metrics = final_normal_metrics(geometry)
    import_settings = path.with_suffix(path.suffix + ".import").read_text()
    for setting in ("meshes/generate_lods", "animation/import"):
        values = [line.split("=", 1)[1].strip() for line in import_settings.splitlines()
                  if line.strip().startswith(setting + "=")]
        require(values == ["false"], f"Import setting must be explicitly false: {setting}: {path}")
    return {"path": entry["path"], "sha256": entry["sha256"], "bytes": len(geometry.raw),
            "triangles": geometry.triangles, "vertices": len(geometry.positions),
            "maximum_normal_length_error": normal_error, "minimum_triangle_area": minimum_area,
            "bbox_max_fraction": bbox_fraction, "source_uv_envelope": "passed",
            "exact_topology_defect_and_boundary_sets": "preserved",
            "topology": derived_topology["metrics"], "original_chart_coverage": chart_metrics,
            "final_geometry_normals": normal_metrics,
            "material_free": True, "source_transform_identity": True,
            "import_auto_lods_disabled": True, "result": "passed"}


def validate(repo: Path) -> dict:
    source_raw = (repo / SOURCE_MANIFEST).read_bytes()
    require(digest(source_raw) == SOURCE_MANIFEST_SHA256, "Pinned source manifest differs")
    sources = json.loads(source_raw)["vehicles"]
    manifest = json.loads((repo / LOD_DIRECTORY / "manifest.json").read_text())
    require(manifest["contract"]["lod_triangle_budget_proposals"] == {"1": 14000, "2": 12500},
            "Manifest must declare the fixed approved 14000/12500 caps")
    require(manifest["status"] == "geometry_validated_renderer_comparison_pending",
            "Manifest must retain separate renderer acceptance")
    require(len(sources) == len(manifest["vehicles"]) == 14, "Expected fourteen vehicle families")
    families = {entry["id"]: entry for entry in manifest["vehicles"]}
    require(len(families) == 14 and set(families) == {entry["id"] for entry in sources}, "Vehicle identity mismatch")
    require(manifest["generator"]["script_path"] == "tools/art/build_meshy_lods.py", "Generator path differs")
    require(digest((repo / manifest["generator"]["script_path"]).read_bytes()) == manifest["generator"]["script_sha256"], "Generator identity mismatch")
    required_inputs = {
        "tools/art/build_meshy_lods.py", "tools/art/meshy_lod_build_core.py", "tools/art/meshy_lod_normals.py",
        "tools/art/meshy_lod_quality.py", "tools/art/meshy_glider_position_locks.json", "tools/art/validate_meshy_lods.py",
        "tools/art/vendor/meshoptimizer-0.25/meshoptimizer.h", "tools/art/vendor/meshoptimizer-0.25/allocator.cpp",
        "tools/art/vendor/meshoptimizer-0.25/simplifier.cpp", "tools/art/vendor/meshoptimizer-0.25/simplifier.upstream.cpp",
        "tools/art/vendor/meshoptimizer-0.25/LICENSE.md", "tools/art/vendor/meshoptimizer-0.25/PROVENANCE.json",
    }
    bound_inputs = manifest["generator"]["input_files"]
    require(len(bound_inputs) == len(required_inputs) and {item["path"] for item in bound_inputs} == required_inputs,
            "Generator must bind every offline implementation/vendor input")
    for item in bound_inputs:
        raw = (repo / item["path"]).read_bytes()
        require(len(raw) == item["bytes"] and digest(raw) == item["sha256"], f"Generator input differs: {item['path']}")
    glider_locks = json.loads((repo / "tools/art/meshy_glider_position_locks.json").read_text())
    require(glider_locks["count"] == len(set(glider_locks["source_position_indices"])) == 92, "Glider lock cardinality")
    outputs = []
    for source_entry in sources:
        source = Geometry(repo / source_entry["path"])
        require(digest(source.raw) == source_entry["sha256"] and len(source.raw) == source_entry["bytes"], f"Original source differs: {source_entry['id']}")
        lods = families[source_entry["id"]]["lods"]
        require([lod["level"] for lod in lods] == [1, 2], f"LOD levels: {source_entry['id']}")
        source_topology, source_charts = topology(source), OriginalCharts(source)
        for lod, budget in zip(lods, (14000, 12500)):
            expected_path = f"{LOD_DIRECTORY}/{source_entry['id']}_lod{lod['level']}.glb"
            require(lod["path"] == expected_path, f"LOD asset path: {source_entry['id']}")
            expected_error = 0.002 if lod["level"] == 2 else (0.001 if source_entry["id"] in LOD1_FINE_DESIGNS else 0.0018)
            recipe = lod["recipe"]
            require(recipe["combined_qem_cap"] == expected_error and recipe["uv_weight"] == 0.01,
                    f"Fixed level error/UV policy differs: {source_entry['id']}")
            require(math.isfinite(recipe["combined_qem_measured_error"])
                    and 0 <= recipe["combined_qem_measured_error"] <= expected_error,
                    f"Measured simplifier error exceeds level policy: {source_entry['id']}")
            outputs.append(validate_derivative(source, repo / lod["path"], lod, budget, source_topology, source_charts))
            if source_entry["id"] == "glider":
                require(source_entry["sha256"] == glider_locks["source_sha256"], "Glider lock source binding")
                canonical = list(dict.fromkeys(source.positions))
                protected = {canonical[index] for index in glider_locks["source_position_indices"]}
                require(protected <= set(Geometry(repo / lod["path"]).positions), "A protected Glider position was removed")
        require(outputs[-1]["triangles"] < outputs[-2]["triangles"], f"LOD ordering: {source_entry['id']}")
        require(outputs[-1]["vertices"] < outputs[-2]["vertices"], f"LOD vertex ordering: {source_entry['id']}")
    expected_files = {f"{source['id']}_lod{level}.glb" for source in sources for level in (1, 2)}
    require({path.name for path in (repo / LOD_DIRECTORY).glob("*.glb")} == expected_files,
            "The complete shipped directory must contain exactly the 28 declared GLBs")
    return {"schema_version": 1, "result": "passed", "source_manifest_sha256": SOURCE_MANIFEST_SHA256,
            "source_hulls": 14, "derived_glbs": len(outputs), "generated_bytes": sum(o["bytes"] for o in outputs),
            "originals_byte_identical": True, "outputs": outputs,
            "scope": "Independent standard-library verification of exact source corners, chart coverage, topology sets, final normals, fixed budgets, decreasing vertices, hashes and import settings",
            "renderer_acceptance": "separate_required_check", "android_acceptance": "separate_required_check"}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--report", type=Path)
    arguments = parser.parse_args()
    result = validate(arguments.repo.resolve())
    if arguments.report:
        arguments.report.parent.mkdir(parents=True, exist_ok=True)
        arguments.report.write_text(json.dumps(result, indent=2) + "\n")
    print(f"Meshy LOD binary validation passed: {result['source_hulls']} original hulls, {result['derived_glbs']} derivatives, {result['generated_bytes']} bytes")


if __name__ == "__main__":
    main()
