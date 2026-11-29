"""Build separate, source-bound driver-clearance families; never replace originals.

blender -b -t 1 --python-exit-code 1 --python \
  tools/lumo_kart_art/review/build_driver_clearance_fleet.py -- \
  --source-root /path/project --output-root /path/staging --only comet

The output is a candidate. Imported skin/BVH, source-surface and rendered
silhouette acceptance must precede registration in the production loader.
"""

import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_tail_passage import build_mesh, captured_transform, node_transforms, tangents, INNER_MATERIAL
from gltf_mesh_geometry import StaticGLB
from meshy_surface_clearance import build_surface, SCHEMA as SURFACE_RECIPE
from meshy_far_clearance import reduce_far_surface, SCHEMA as FAR_RECIPE

ROOT = Path(__file__).resolve().parents[3]
DERIVED = Path("assets/kart/production/driver_clearance")
SOURCE = Path("assets/kart/production")
SPEC = SOURCE / "tail_passage/r02_driver_clearance.json"
BUDGETS = {1: 8000, 2: 3000}
EXTERIOR = {"name": "DriverExterior", "pbrMetallicRoughness": {
    "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}


def digest(path):
    return hashlib.file_digest(Path(path).open("rb"), "sha256").hexdigest()


def geometry_positions(asset, mesh_index):
    return np.concatenate([asset.array(primitive["attributes"]["POSITION"])
                           for primitive in asset.document["meshes"][mesh_index]["primitives"]])


def matrix_values(matrix):
    return [float(matrix[row][column]) for column in range(3) for row in range(3)] + list(matrix.translation)


def original_fit(meshy, fleet):
    source_nodes = [(index, node["mesh"]) for index, node in enumerate(meshy.document["nodes"]) if "mesh" in node]
    if len(source_nodes) != 1:
        raise ValueError("Exactly one original Meshy hull is required")
    source_node, source_mesh = source_nodes[0]
    source_transform = node_transforms(meshy.document)[source_node]
    if max(abs(source_transform[row][column] - Matrix.Identity(4)[row][column])
           for row in range(4) for column in range(4)) > 1e-7:
        raise ValueError("Pinned original Meshy source must use identity scene coordinates")
    target_node, target_mesh = next((index, node["mesh"]) for index, node in enumerate(fleet.document["nodes"])
                                   if node.get("name") == "LOD0" and "mesh" in node)
    source_points, target_points = geometry_positions(meshy, source_mesh), geometry_positions(fleet, target_mesh)
    source_low, source_high = source_points.min(axis=0), source_points.max(axis=0)
    target_low, target_high = target_points.min(axis=0), target_points.max(axis=0)
    source_size, target_size = source_high - source_low, target_high - target_low
    scale = Vector((target_size[2] / source_size[0], target_size[1] / source_size[1], target_size[0] / source_size[2])) * 0.96
    basis = Matrix.Rotation(-np.pi / 2.0, 3, "Y") @ Matrix.Diagonal(scale)
    fitted = basis.to_4x4()
    fitted.translation = Vector((target_low + target_high) * 0.5) - basis @ Vector((source_low + source_high) * 0.5)
    common = node_transforms(fleet.document)[target_node] @ fitted
    return {"transform": matrix_values(common), "target_size": target_size.tolist(),
            "source_size": source_size.tolist(), "scale": list(scale),
            "target_min": target_low.tolist(), "source_min": source_low.tolist()}


def scoped_spec(spec, design):
    tail = {key: spec[key] for key in ("vertices", "faces", "planes")}
    return {**spec, "volumes": [tail] + spec["platform_volumes"][spec["platform_of"][design]]}


def primitive_facts(asset, mesh_index):
    rows = []
    for primitive in asset.document["meshes"][mesh_index]["primitives"]:
        attrs = primitive["attributes"]
        if not {"POSITION", "NORMAL", "TEXCOORD_0"} <= set(attrs):
            raise ValueError("Derived hull has incomplete rendering attributes")
        positions = asset.array(attrs["POSITION"])
        normals = asset.array(attrs["NORMAL"])
        uvs = asset.array(attrs["TEXCOORD_0"])
        indices = asset.array(primitive["indices"]).reshape(-1).astype(int)
        if (len(indices) == 0 or len(indices) % 3 or int(indices.max()) >= len(positions)
                or len(positions) != len(normals) or len(positions) != len(uvs)
                or not all(np.isfinite(values).all() for values in (positions, normals, uvs))):
            raise ValueError("Invalid derived hull attribute/index buffers")
        lengths = np.linalg.norm(normals, axis=1)
        if np.any(np.abs(lengths - 1) > 0.001):
            raise ValueError("Invalid derived hull normal lengths")
        triangles = positions[indices.reshape(-1, 3)]
        areas = np.linalg.norm(np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]), axis=1) * 0.5
        if np.any(areas <= 1e-14):
            raise ValueError("Degenerate exported hull triangles")
        rows.append({"triangles": len(indices) // 3, "vertices": len(positions),
                     "material": primitive["material"], "minimum_area": float(areas.min()),
                     "normal_min": float(lengths.min()), "normal_max": float(lengths.max()),
                     "uv_min": uvs.min(axis=0).tolist(), "uv_max": uvs.max(axis=0).tolist()})
    return rows


def bound_outer_uvs(replacements, source, mesh_index, original):
    reference = np.concatenate([source.array(part["attributes"]["TEXCOORD_0"])
                                for part in source.document["meshes"][mesh_index]["primitives"]])
    image = original.document["images"][0]
    view = original.document["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    header = original.binary[start:start + 24]
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("Pinned Meshy texture is not the expected original PNG")
    dimensions = np.asarray(struct.unpack_from(">II", header, 16), dtype=float)
    low, high = reference.min(axis=0), reference.max(axis=0)
    maximum, changed = 0.0, 0
    for part in replacements:
        if part["material"] != 0:
            continue
        uv = part["attributes"]["TEXCOORD_0"]
        bounded = np.clip(uv, low, high)
        delta = np.abs(bounded - uv)
        maximum = max(maximum, float(np.max(delta * dimensions)))
        changed += int(np.count_nonzero(np.any(delta > 0, axis=1)))
        if maximum > 0.25:
            raise ValueError("Collapse UV extrapolation exceeds 0.25 source texel: %.6f" % maximum)
        part["attributes"]["TEXCOORD_0"] = bounded
        part["attributes"]["TANGENT"] = tangents(part["attributes"]["POSITION"],
            part["attributes"]["NORMAL"], bounded, part["indices"])
    return {"changed_vertices": changed, "maximum_source_texel_delta": maximum,
            "maximum_allowed_source_texel_delta": 0.25, "source_image_dimensions": dimensions.tolist()}


def revision(spec, spec_sha, source, level, recipe):
    return {"revision": spec["revision"], "source_sha256": source.sha256,
            "spec_sha256": spec_sha, "level": level, "recipe": recipe,
            "generator_sha256": digest(__file__),
            "geometry_builder_sha256": digest(Path(__file__).with_name("build_tail_passage.py")),
            "geometry_writer_sha256": digest(Path(__file__).with_name("gltf_mesh_geometry.py")),
            "authoring_engine": "Blender " + bpy.app.version_string}


def emit(asset, output, replacements, additional, metadata, report):
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_suffix(".stage.glb")
    result = asset.write(temporary, replacements, additional, metadata)
    if result.image_hashes() != asset.image_hashes():
        temporary.unlink(missing_ok=True)
        raise ValueError("Original embedded image bytes changed in the candidate")
    originals = asset.document.get("materials", [])
    if result.document.get("materials", [])[:len(originals)] != originals:
        temporary.unlink(missing_ok=True)
        raise ValueError("Original material definitions changed in the candidate")
    if result.document.get("nodes") != asset.document.get("nodes"):
        temporary.unlink(missing_ok=True)
        raise ValueError("Original authored scene transforms changed in the candidate")
    facts = {str(index): primitive_facts(result, index) for index in replacements}
    temporary.replace(output)
    return {"path": str(output), "sha256": result.sha256, "bytes": len(result.raw),
            "source_sha256": asset.sha256, "images_preserved_exactly": True,
            "original_materials_preserved_exactly": True, "original_nodes_preserved_exactly": True,
            "meshes": report, "exported_primitives": facts}


def fleet_family(root, output_root, design, spec, spec_sha):
    relative = SOURCE / "fleet" / (design + ".glb")
    asset = StaticGLB(root / relative)
    if asset.sha256 != spec["asset_sha256"]["res://" + relative.as_posix()]:
        raise ValueError("Original fleet asset differs from the measured source: " + design)
    output = output_root / DERIVED / "fleet" / (design + ".glb")
    if output.resolve() == (root / relative).resolve():
        raise ValueError("Original assets must never be overwritten")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    transforms = node_transforms(asset.document)
    replacements, report = {}, []
    for node_index, node in enumerate(asset.document["nodes"]):
        if "mesh" not in node or node.get("name") not in ("LOD0", "LOD1", "LOD2", "ShowroomDetail"):
            continue
        # Millimetre-scale lip bevels are retained in the close/showroom view.
        # They are below a pixel at distance and needlessly multiply far-LOD faces.
        bevel = 0.002 if node["name"] in ("LOD0", "ShowroomDetail") else 0.0
        replacements[node["mesh"]], facts = build_mesh(asset, node["mesh"], transforms[node_index],
            scoped_spec(spec, design), False, solid_rim_bevel_m=bevel)
        facts["node"] = node["name"]
        report.append(facts)
    if {row["node"] for row in report} != {"LOD0", "LOD1", "LOD2", "ShowroomDetail"}:
        raise ValueError("Incomplete authored fleet geometry")
    return emit(asset, output, replacements, INNER_MATERIAL,
                revision(spec, spec_sha, asset, -1, "indexed solid difference; close lip only"), report)


def meshy_family(root, output_root, design, spec, spec_sha, lod_entry, levels=(0, 1, 2)):
    original = StaticGLB(root / SOURCE / "meshy" / (design + ".glb"))
    if original.sha256 != spec["asset_sha256"]["res://" + (SOURCE / "meshy" / (design + ".glb")).as_posix()]:
        raise ValueError("Original Meshy asset differs from the measured source: " + design)
    fleet = StaticGLB(root / SOURCE / "fleet" / (design + ".glb"))
    fit = original_fit(original, fleet)
    measured = np.asarray(spec["meshy_transforms"][design])
    transform_difference = float(np.max(np.abs(np.asarray(fit["transform"]) - measured)))
    if transform_difference > 3e-6:
        raise ValueError("Original production fit differs from the measured source: " + design)
    preserve_source_surface = spec.get("revision") == "driver_passage_r03"
    if preserve_source_surface:
        # Reconstruct the fit independently first, then keep the precise
        # captured float32 transform shared by the skin and original renderer.
        # No bounds of the cut candidate participate in this choice.
        fit["independently_recomputed_transform"] = fit["transform"]
        fit["maximum_measured_transform_difference"] = transform_difference
        fit["transform"] = measured.tolist()
    transform = captured_transform(fit["transform"])
    outputs = []
    for level in levels:
        source = original if level == 0 else StaticGLB(root / lod_entry["lods"][level - 1]["path"])
        if level > 0 and source.sha256 != lod_entry["lods"][level - 1]["sha256"]:
            raise ValueError("Existing material-free LOD provenance changed")
        indices = {node["mesh"] for node in source.document["nodes"] if "mesh" in node}
        if len(indices) != 1:
            raise ValueError("One exterior mesh is required at each distance")
        mesh_index = next(iter(indices))
        positions = geometry_positions(source, mesh_index)
        extent = float(np.max(positions.max(axis=0) - positions.min(axis=0)))
        triangles = sum(source.array(part["indices"]).size // 3 for part in source.document["meshes"][mesh_index]["primitives"])
        ratio = 1.0 if level == 0 or preserve_source_surface else min(0.95, BUDGETS[level] * 0.40 / triangles)
        last_error = None
        attempts = []
        for attempt in range(1 if preserve_source_surface else 8):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            try:
                if preserve_source_surface:
                    replacement, facts = build_surface(source, mesh_index, fit["transform"],
                                                       scoped_spec(spec, design))
                    if level > 0:
                        replacement, far_facts = reduce_far_surface(replacement, fit["transform"],
                                                                   scoped_spec(spec, design), level)
                        facts["far_reduction"] = far_facts
                        facts["output_triangles"] = sum(len(part["indices"]) // 3 for part in replacement)
                        delivered = np.concatenate([part["attributes"]["POSITION"] for part in replacement])
                        change = np.maximum(np.abs(positions.min(axis=0) - delivered.min(axis=0)),
                                            np.abs(positions.max(axis=0) - delivered.max(axis=0)))
                        basis = np.asarray(fit["transform"][:9], dtype=float).reshape(3, 3).T
                        facts["vehicle_bounds_axis_change_m"] = (np.abs(basis) @ change).tolist()
                    if max(facts["vehicle_bounds_axis_change_m"]) > 0.025:
                        raise ValueError("The source-preserving cut changes the frozen outer envelope by more than 25 mm")
                else:
                    replacement, facts = build_mesh(source, mesh_index, transform, scoped_spec(spec, design), True,
                        precollapse_ratio=ratio, bounds_tolerance=extent * 0.02,
                        # The frozen original fit must never stretch a cut hull.
                        # Limit its envelope change in actual vehicle metres;
                        # exported bounds and native silhouette remain review gates.
                        bounds_tolerance_m=0.025 if level == 0 else None)
                actual = sum(len(part["indices"]) // 3 for part in replacement)
                measured_attempt = {"attempt": attempt + 1, "surface_ratio": ratio,
                                    "exported_triangles": actual, "triangle_budget": BUDGETS.get(level),
                                    "vehicle_bounds_axis_change_m": facts["vehicle_bounds_axis_change_m"]}
                attempts.append(measured_attempt)
                print(json.dumps({"design": design, "lod": level, **measured_attempt}), flush=True)
                if level > 0 and actual > BUDGETS[level]:
                    if preserve_source_surface:
                        raise ValueError("Source-preserving distance hull exceeds its strict triangle budget: %d > %d" %
                                         (actual, BUDGETS[level]))
                    ratio *= BUDGETS[level] * 0.92 / actual
                    last_error = ValueError("Distance triangle budget exceeded")
                    continue
                facts["outer_uv_guard"] = bound_outer_uvs(replacement, source, mesh_index, original)
                category = "meshy" if level == 0 else "meshy_lods"
                name = design + ("" if level == 0 else "_lod%d" % level) + ".glb"
                output = output_root / DERIVED / category / name
                additional = INNER_MATERIAL if level == 0 else [EXTERIOR, INNER_MATERIAL]
                facts["attempt"] = attempt + 1
                metadata = revision(spec, spec_sha, source, level,
                    (FAR_RECIPE if level > 0 else SURFACE_RECIPE) if preserve_source_surface else "source UV surface collapse, measured clipping, closed 4 mm inner wall")
                if preserve_source_surface:
                    metadata["surface_builder_sha256"] = digest(Path(__file__).with_name("meshy_surface_clearance.py"))
                    if level > 0:
                        metadata["far_reducer_sha256"] = digest(Path(__file__).with_name("meshy_far_clearance.py"))
                row = emit(source, output, {mesh_index: replacement}, additional, metadata, [facts])
                row["level"] = level
                row["triangle_budget"] = BUDGETS.get(level)
                row["reduction_attempts"] = attempts
                outputs.append(row)
                break
            except ValueError as error:
                last_error = error
                failed_attempt = {"attempt": attempt + 1, "surface_ratio": ratio, "error": str(error)}
                attempts.append(failed_attempt)
                print(json.dumps({"design": design, "lod": level, **failed_attempt}), flush=True)
                if level == 0 or preserve_source_surface:
                    raise
                ratio = min(0.95, ratio * 1.15)
        else:
            raise ValueError("Could not satisfy measured Meshy LOD contract: %s LOD%d: %s" % (design, level, last_error))
    return {"fit_from_unchanged_originals": fit, "lods": outputs}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output-root", type=Path, required=True)
    parser.add_argument("--spec", type=Path)
    parser.add_argument("--only", action="append")
    parser.add_argument("--close-only", action="store_true",
                        help="Emit only Meshy LOD0 for explicit partial visual diagnostics")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if bpy.app.version != (4, 3, 2):
        raise ValueError("This candidate recipe requires Blender 4.3.2")
    root, output_root = args.source_root.resolve(), args.output_root.resolve()
    spec_path = args.spec or root / SPEC
    spec = json.loads(spec_path.read_text())
    spec_sha = digest(spec_path)
    lod_manifest_path = root / SOURCE / "meshy_lods/manifest.json"
    if spec.get("revision") == "driver_passage_r03" and digest(lod_manifest_path) != "183f3de94d9fbf805cf677b40074169e604081c363e02a885813d989398aca12":
        raise ValueError("Pinned original distance-family manifest changed")
    lod_manifest = json.loads(lod_manifest_path.read_text())
    lods = {entry["id"]: entry for entry in lod_manifest["vehicles"]}
    designs = args.only or spec["designs"]
    if not designs or len(set(designs)) != len(designs) or any(design not in spec["designs"] for design in designs):
        raise ValueError("Invalid design selection")
    report = {"status": "BUILDING_CANDIDATES", "revision": spec["revision"], "spec_sha256": spec_sha,
              "blender": bpy.app.version_string, "vehicles": [], "failures": [],
              "partial_selection": args.close_only or set(designs) != set(spec["designs"]),
              "meshy_levels": [0] if args.close_only else [0, 1, 2],
              "scope": "Separate exported candidates; production loader, actual skin/BVH and visual acceptance are separate gates."}
    manifest_path = output_root / DERIVED / "manifest.json"
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    for design in designs:
        try:
            row = {"id": design, "fleet": fleet_family(root, output_root, design, spec, spec_sha)}
            row["fleet"]["path"] = Path(row["fleet"]["path"]).relative_to(output_root).as_posix()
            row["fleet"]["source_path"] = (SOURCE / "fleet" / (design + ".glb")).as_posix()
            if design in lods:
                row["meshy"] = meshy_family(root, output_root, design, spec, spec_sha, lods[design],
                                             levels=(0,) if args.close_only else (0, 1, 2))
                for level, asset in enumerate(row["meshy"]["lods"]):
                    asset["path"] = Path(asset["path"]).relative_to(output_root).as_posix()
                    asset["source_path"] = ((SOURCE / "meshy" / (design + ".glb")).as_posix()
                                            if level == 0 else lods[design]["lods"][level - 1]["path"])
            report["vehicles"].append(row)
            print(json.dumps({"design": design, "status": "CANDIDATE_AUTHORED"}), flush=True)
        except Exception as error:
            report["failures"].append({"design": design, "error": str(error)})
            print(json.dumps({"design": design, "error": str(error)}), flush=True)
        manifest_path.write_text(json.dumps(report, indent=2) + "\n")
    report["status"] = "FAIL" if report["failures"] else "CANDIDATES_AUTHORED_NOT_RUNTIME_ACCEPTED"
    manifest_path.write_text(json.dumps(report, indent=2) + "\n")
    raise SystemExit(1 if report["failures"] else 0)


if __name__ == "__main__":
    main()
