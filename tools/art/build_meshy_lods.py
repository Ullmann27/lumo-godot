#!/usr/bin/env python3
"""Build the complete 28-file fleet offline from unchanged pinned originals.

Example:
  python3 tools/art/build_meshy_lods.py --source-root /path/to/lumo-godot \
    --output-dir /path/to/empty/staging/meshy_lods

Requires a local C++ compiler and NumPy 2.3.5. No network access, Blender, new
texture, UV unwrap or material generation is used. The independent standard-
library validator and real Godot/render checks remain separate acceptance gates.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import platform
import subprocess
import tempfile

import numpy as np

from meshy_lod_build_core import read_source, simplify, uv_measure, write_glb
from meshy_lod_normals import geometry_normals
from validate_meshy_lods import Geometry, OriginalCharts, topology, validate_derivative

SOURCE_REVISION = "a67345d72a5c055d56fa4447c964a02deddc564e"
SOURCE_MANIFEST = "assets/kart/production/meshy/manifest.json"
SOURCE_MANIFEST_SHA256 = "763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31"
OUTPUT_DIRECTORY = "assets/kart/production/meshy_lods"
LOD_BUDGETS = {1: 14000, 2: 12500}
LOD1_FINE_DESIGNS = {"comet", "glider", "phantom", "stella", "turbo"}
UV_WEIGHT = 0.01
UPSTREAM_COMMIT = "6daea4695c48338363b08022d2fb15deaef6ac09"
ART = Path(__file__).resolve().parent
CODE_ROOT = ART.parents[1]
VENDOR = ART / "vendor/meshoptimizer-0.25"
INPUT_PATHS = (
    "tools/art/build_meshy_lods.py", "tools/art/meshy_lod_build_core.py",
    "tools/art/meshy_lod_normals.py", "tools/art/meshy_lod_quality.py",
    "tools/art/meshy_glider_position_locks.json", "tools/art/validate_meshy_lods.py",
    "tools/art/vendor/meshoptimizer-0.25/meshoptimizer.h",
    "tools/art/vendor/meshoptimizer-0.25/allocator.cpp",
    "tools/art/vendor/meshoptimizer-0.25/simplifier.cpp",
    "tools/art/vendor/meshoptimizer-0.25/simplifier.upstream.cpp",
    "tools/art/vendor/meshoptimizer-0.25/LICENSE.md",
    "tools/art/vendor/meshoptimizer-0.25/PROVENANCE.json",
)

def require(condition, message):
    if not condition:
        raise ValueError(message)

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def git_blob(raw):
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()

def compile_offline(compiler, directory):
    provenance = json.loads((VENDOR / "PROVENANCE.json").read_text())
    require(provenance["upstream_commit"] == UPSTREAM_COMMIT, "Unexpected meshoptimizer source pin")
    for name, expected in provenance["upstream_files"].items():
        raw = (VENDOR / name).read_bytes()
        require(len(raw) == expected["bytes"] and digest(raw) == expected["sha256"]
                and git_blob(raw) == expected["git_blob"], "Changed upstream source/license: " + name)
    patched = provenance["local_simplifier"]
    raw = (VENDOR / "simplifier.cpp").read_bytes()
    require(len(raw) == patched["bytes"] and digest(raw) == patched["sha256"]
            and git_blob(raw) == patched["git_blob"], "Changed local guarded simplifier")
    version = subprocess.run([compiler, "--version"], check=True, capture_output=True, text=True, timeout=20).stdout
    library = directory / "libmeshopt.so"
    flags = ["-std=c++11", "-O2", "-fPIC", "-shared"]
    command = [compiler, *flags, str(VENDOR / "simplifier.cpp"), str(VENDOR / "allocator.cpp"), "-o", str(library)]
    build = subprocess.run(command, check=True, capture_output=True, text=True, timeout=120)
    require(library.is_file() and library.stat().st_size > 0, "Offline compiler did not create a library")
    return library, {
        "compiler_version": version.strip(), "compiler_flags": flags,
        "library_sha256": digest(library.read_bytes()), "library_bytes": library.stat().st_size,
        "compiler_stdout": build.stdout, "compiler_stderr": build.stderr,
        "upstream_commit": UPSTREAM_COMMIT, "numpy_version": np.__version__,
        "python_version": platform.python_version(), "runtime_dependency": False,
    }

def level_error(model, level):
    return 0.002 if level == 2 else (0.001 if model in LOD1_FINE_DESIGNS else 0.0018)

def copy_import_profile(source_root, model, level, destination):
    source = source_root / OUTPUT_DIRECTORY / f"{model}_lod{level}.glb.import"
    text = source.read_text()
    for key in ("meshes/generate_lods", "animation/import"):
        values = [line.split("=", 1)[1].strip() for line in text.splitlines()
                  if line.strip().startswith(key + "=")]
        require(values == ["false"], f"Existing pinned import profile is not manual: {source}: {key}")
    destination.with_suffix(".glb.import").write_bytes(source.read_bytes())

def build_vehicle(entry, source_root, output_dir, library, glider_locks):
    source_path = source_root / entry["path"]
    source, positions, uvs, indices, locks = read_source(source_path)
    require(len(source.raw) == entry["bytes"] and digest(source.raw) == entry["sha256"],
            "Pinned original differs: " + entry["id"])
    source_uv = uv_measure(uvs, indices)
    require(source_uv["positive"] == source_uv["zero"] == 0, "Unexpected pinned source UV orientation")
    protected_positions = protected_wedges = 0
    if entry["id"] == "glider":
        require(entry["sha256"] == glider_locks["source_sha256"], "Glider local lock source differs")
        canonical = list(dict.fromkeys(tuple(float(v) for v in point) for point in source.positions))
        protected = {canonical[index] for index in glider_locks["source_position_indices"]}
        require(len(protected) == glider_locks["count"] == 92, "Expected exactly 92 measured Glider positions")
        protected_positions = len(protected)
        for index, point in enumerate(positions):
            if tuple(float(v) for v in point) in protected:
                locks[index] = 1
                protected_wedges += 1
    independent_source = Geometry(source_path)
    source_topology = topology(independent_source)
    source_charts = OriginalCharts(independent_source)
    area_epsilon = max(1e-18, source.extent**2*1e-12)
    source_facts = source.facts(area_epsilon)
    source_facts.update(path=entry["path"], source_revision=SOURCE_REVISION)
    lods = []
    validations = []
    for level, maximum in LOD_BUDGETS.items():
        max_error = level_error(entry["id"], level)
        # Target zero measures the deterministic stop under the strict recipe.
        # The approved product cap remains a hard independent postcondition.
        result, error = simplify(positions, uvs, indices, locks, 0, UV_WEIGHT, library, max_error=max_error)
        require(0 < len(result)//3 <= maximum, f"Fixed triangle cap unreachable: {entry['id']} LOD{level}")
        final_uv = uv_measure(uvs, result)
        require(final_uv["positive"] == final_uv["zero"] == 0, "Invalid final UV orientation")
        op, on, ou, oi, normals = geometry_normals(positions, uvs, result)
        require(len(op) < len(source.positions), f"No source vertex reduction: {entry['id']} LOD{level}")
        destination = output_dir / f"{entry['id']}_lod{level}.glb"
        facts = write_glb(destination, op, on, ou, oi)
        copy_import_profile(source_root, entry["id"], level, destination)
        facts.update({
            "level": level, "path": f"{OUTPUT_DIRECTORY}/{destination.name}",
            "triangle_budget_proposal": maximum,
            "recipe": {
                "combined_qem_cap": max_error, "combined_qem_measured_error": error,
                "uv_weight": UV_WEIGHT, "target_indices": 0,
                "observed_stop_not_global_optimum": True, "lock_border": True,
                "geometric_flip_guard": True, "geometric_link_guard": True,
                "uv_orientation_guard": True, "uv_chart_boundary_guard": True,
                "protected_glider_positions": protected_positions,
                "protected_glider_uv_wedges": protected_wedges,
            },
            "normal_generation": normals, "normals_valid": True,
            "uv0_present": True, "material_count": 0, "texture_count": 0, "image_count": 0,
            "mesh_count": 1, "primitive_count": 1, "node_count": 1,
            "node_transform_identity": True, "new_textures": 0,
        })
        check = validate_derivative(independent_source, destination, facts, maximum, source_topology, source_charts)
        facts["independent_geometry_checks"] = check
        lods.append(facts)
        validations.append(check)
        print(f"[MeshyLOD] PASS {entry['id']} LOD{level}: {facts['triangles']} triangles, "
              f"{facts['vertices']} vertices, {facts['bytes']} bytes", flush=True)
    require(source.triangles > lods[0]["triangles"] > lods[1]["triangles"], "Nondecreasing triangle family")
    require(len(source.positions) > lods[0]["vertices"] > lods[1]["vertices"], "Nondecreasing vertex family")
    require(digest(source_path.read_bytes()) == entry["sha256"], "Original changed during build")
    return {"id": entry["id"], "source": source_facts, "lods": lods,
            "original_source_unchanged": True, "status": "geometry_validated_renderer_comparison_pending"}, validations

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    arguments = parser.parse_args()
    require(np.__version__ == "2.3.5", "The recorded offline build requires NumPy 2.3.5")
    source_root, output_dir = arguments.source_root.resolve(), arguments.output_dir.resolve()
    require(output_dir != (source_root / SOURCE_MANIFEST).parent, "Output must not overwrite original hulls")
    output_dir.mkdir(parents=True, exist_ok=True)
    require(not any(output_dir.iterdir()), "Use an empty output staging directory")
    source_raw = (source_root / SOURCE_MANIFEST).read_bytes()
    require(digest(source_raw) == SOURCE_MANIFEST_SHA256, "Pinned source manifest differs")
    entries = json.loads(source_raw)["vehicles"]
    require(len(entries) == len({entry["id"] for entry in entries}) == 14, "Expected the complete fourteen-source fleet")
    glider_locks = json.loads((ART / "meshy_glider_position_locks.json").read_text())
    input_files = [{"path": path, "bytes": len((CODE_ROOT / path).read_bytes()),
                    "sha256": digest((CODE_ROOT / path).read_bytes())} for path in INPUT_PATHS]
    manifest = {
        "schema_version": 1, "source_revision": SOURCE_REVISION,
        "source_manifest": {"path": SOURCE_MANIFEST, "sha256": SOURCE_MANIFEST_SHA256, "bytes": len(source_raw)},
        "generator": {"script_path": "tools/art/build_meshy_lods.py", "script_sha256": digest(Path(__file__).read_bytes()),
                      "input_files": input_files,
                      "algorithm": "Pinned offline meshoptimizer0.25 with strict UV/chart/link guards and bounded final-geometry normal fans",
                      "draco_or_gltfpack_compression": False, "network_access": False},
        "contract": {
            "single_surface": True, "node_transform_identity": True,
            "coordinates": "Exact original GLB POSITION values; unchanged bounds and no per-level transform",
            "materials": "Material/image/texture-free derivatives; runtime shares the original Surface0 material within each family",
            "uv0": "Exact original POSITION+UV corner pairs; no unwrap, bake or UV extrapolation",
            "normals": "Derived from final geometry in disjoint connected fans; face-corner dot at least cos45 minus1e-6 for float32 output",
            "lod_triangle_budget_proposals": LOD_BUDGETS,
            "lod1_combined_qem_caps": {entry["id"]: level_error(entry["id"], 1) for entry in entries},
            "lod2_combined_qem_cap": 0.002, "uv_attribute_weight": UV_WEIGHT,
            "strict_triangle_and_vertex_order": "source > LOD1 > LOD2",
            "bbox_max_fraction_of_source_max_extent": 0.0,
            "family_policy": "Accept the complete source+LOD1+LOD2 family atomically or preserve the authored fallback",
        },
        "status": "building", "vehicles": [],
        "limitations": [
            "The historical8000/3000 family was visually rejected; these are explicitly revised fixed14000/12500 caps.",
            "QEM is not a Hausdorff distance, global skin-clearance or self-intersection guarantee.",
            "The original fourteen GLBs, materials, textures and known source defects remain unchanged.",
            "Pinned Phantom has one certified1.5537027920685385e-10 original UV overlap; chart intersection sums retain this bounded limitation.",
            "Binary checks and local Glider spatial samples do not imply full fleet visual or Android performance acceptance.",
        ],
    }
    validations = []
    with tempfile.TemporaryDirectory(prefix="lumo-meshopt-offline-") as build_directory:
        library, toolchain = compile_offline(arguments.compiler, Path(build_directory))
        manifest["generator"]["toolchain"] = toolchain
        for entry in entries:
            family, checks = build_vehicle(entry, source_root, output_dir, library, glider_locks)
            manifest["vehicles"].append(family)
            validations.extend(checks)
            (output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
        repeated_directory = Path(build_directory) / "repeat-glider"
        repeated_directory.mkdir()
        glider = next(entry for entry in entries if entry["id"] == "glider")
        repeated, _ = build_vehicle(glider, source_root, repeated_directory, library, glider_locks)
        first = next(entry for entry in manifest["vehicles"] if entry["id"] == "glider")
        require([row["sha256"] for row in first["lods"]] == [row["sha256"] for row in repeated["lods"]],
                "Independent repeated Glider build is not byte-identical")
    require(len(manifest["vehicles"]) == 14 and len(validations) == 28, "Incomplete production family")
    actual_files = {path.name for path in output_dir.glob("*.glb")}
    expected_files = {f"{entry['id']}_lod{level}.glb" for entry in entries for level in (1, 2)}
    require(actual_files == expected_files, "Production output does not contain exactly28 declared GLBs")
    manifest["determinism_check"] = {"design_id": "glider", "levels": [1, 2], "byte_identical": True,
                                     "scope": "Repeated independent build from the original in the recorded offline toolchain"}
    manifest["summary"] = {"vehicles": 14, "generated_glbs": 28,
        "generated_bytes": sum(row["bytes"] for row in validations),
        "triangles_lod1": sum(family["lods"][0]["triangles"] for family in manifest["vehicles"]),
        "triangles_lod2": sum(family["lods"][1]["triangles"] for family in manifest["vehicles"]),
        "all_exported_normals_valid": True, "strict_triangle_and_vertex_ordering": True,
        "source_referenced_zero_normals_unchanged": sum(family["source"]["referenced_zero_normal_vertices"] for family in manifest["vehicles"])}
    manifest["status"] = "geometry_validated_renderer_comparison_pending"
    (output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print("[MeshyLOD] COMPLETE " + json.dumps(manifest["summary"]), flush=True)

if __name__ == "__main__":
    main()
