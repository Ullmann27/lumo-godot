"""Compare actual Godot surface arrays with the identical delivered Float32 GLB.

This diagnostic is separate from skin/contact acceptance. It permits a
compression-only control only after the original closed source is known and
the observed compressed import has changed its closed shared boundaries.
"""
import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB
from mathutils import Vector
from verify_tail_fleet import components


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_vectors(path):
    raw = path.read_bytes()
    count, = struct.unpack_from("<I", raw)
    if len(raw) != 4 + count * 12:
        raise ValueError("Captured surface vector byte count differs")
    points = list(struct.iter_unpack("<fff", raw[4:]))
    if not all(math.isfinite(value) for point in points for value in point):
        raise ValueError("Captured render surface contains nonfinite vertices")
    return points


def read_indices(path, vertices):
    raw = path.read_bytes()
    count, = struct.unpack_from("<I", raw)
    if len(raw) != 4 + count * 4:
        raise ValueError("Captured index byte count differs")
    values = [row[0] for row in struct.iter_unpack("<I", raw[4:])]
    if not values:
        values = list(range(vertices))
    if len(values) % 3 or any(index >= vertices for index in values):
        raise ValueError("Captured render triangle index is invalid")
    return values


def surface_summary(parts):
    edge_counts = Counter()
    surfaces = []
    degenerate = 0
    triangles = 0
    shared_counts = Counter()
    complete_points, complete_faces = [], []
    for points, indices in parts:
        offset_in_mesh = len(complete_points)
        complete_points.extend(Vector(tuple(float(value) for value in point)) for point in points)
        complete_faces.extend(tuple(offset_in_mesh + index for index in indices[offset:offset + 3])
                              for offset in range(0, len(indices), 3))
        unique = {tuple(float(value) for value in point) for point in points}
        shared_counts.update(unique)
        surfaces.append(unique)
        for offset in range(0, len(indices), 3):
            triangle = [tuple(float(value) for value in points[index]) for index in indices[offset:offset + 3]]
            triangles += 1
            if len(set(triangle)) != 3:
                degenerate += 1
                continue
            for a, b in zip(triangle, triangle[1:] + triangle[:1]):
                edge_counts[tuple(sorted((a, b)))] += 1
    shells = components(complete_points, complete_faces)
    return {"triangles": triangles, "degenerate_triangles": degenerate,
            "open_edges": sum(value == 1 for value in edge_counts.values()),
            "nonmanifold_edges": sum(value > 2 for value in edge_counts.values()),
            "component_count": len(shells), "open_components": sum(not shell["closed"] for shell in shells),
            "closed": bool(shells) and all(shell["closed"] for shell in shells),
            "distinct_surface_positions": [len(surface) for surface in surfaces],
            "positions_shared_across_material_surfaces": sum(count > 1 for count in shared_counts.values())}, surfaces


def combined_mesh_summary(summaries):
    """Keep LOD solids separate: different levels never close each other's holes."""
    if len(summaries) == 1:
        return summaries[0]
    sums = ("triangles", "degenerate_triangles", "open_edges", "nonmanifold_edges",
            "component_count", "open_components", "positions_shared_across_material_surfaces")
    result = {key: sum(value[key] for value in summaries) for key in sums}
    result["closed"] = bool(summaries) and all(value["closed"] for value in summaries)
    result["distinct_surface_positions"] = [
        count for value in summaries for count in value["distinct_surface_positions"]]
    return result


def inspect_mesh(source, primitives, captured, capture_dir):
    if len(primitives) != len(captured):
        raise ValueError("Source and imported material surface counts differ")
    original_parts, imported_parts = [], []
    for primitive, surface in zip(primitives, captured):
        if primitive.get("mode", 4) != 4 or not surface["triangle_surface"]:
            raise ValueError("Source/imported production mesh is not triangular")
        points = source.array(primitive["attributes"]["POSITION"])
        indices = [int(value) for value in source.array(primitive["indices"])]
        original_parts.append((points, indices))
        vertex_path = capture_dir / surface["vertex_file"]
        index_path = capture_dir / surface["index_file"]
        if vertex_path.parent != capture_dir or index_path.parent != capture_dir:
            raise ValueError("Captured surface path escaped its directory")
        if sha256(vertex_path) != surface["vertex_sha256"] or sha256(index_path) != surface["index_sha256"]:
            raise ValueError("Actual captured surface bytes differ")
        imported_points = read_vectors(vertex_path)
        imported_indices = read_indices(index_path, len(imported_points))
        imported_parts.append((imported_points, imported_indices))
    original, source_sets = surface_summary(original_parts)
    actual, imported_sets = surface_summary(imported_parts)
    if original["triangles"] != actual["triangles"]:
        raise ValueError("The controlled source and imported base triangle counts differ")
    return {"source": original, "imported": actual,
            "exact_position_sets_preserved_per_surface": [a == b for a, b in zip(source_sets, imported_sets)],
            "compressed_surfaces": [surface["compressed_attributes"] for surface in captured],
            "surface_formats": [surface["format"] for surface in captured],
            "render_buffer_bytes": sum(surface["render_buffer_bytes"] for surface in captured),
            "generated_lod_entries": [surface["generated_lod_entries"] for surface in captured]}


def inspect(capture_dir, root):
    raw = json.loads((capture_dir / "capture.json").read_text())
    if raw["status"] != "PASS" or raw["failures"] or raw["mode"] != "original_imported_render_surfaces":
        raise ValueError("Current imported surface acquisition did not complete")
    if not raw["engine"].startswith("4.6.3"):
        raise ValueError("The current probe did not use the pinned 4.6.3 engine")
    rows = []
    for record in raw["assets"]:
        relative = record["path"].removeprefix("res://")
        if not relative.startswith("assets/kart/production/") or ".." in Path(relative).parts:
            raise ValueError("Unexpected imported source path")
        source = StaticGLB(root / relative)
        if source.sha256 != record["source_sha256"]:
            raise ValueError("The captured imported source differs from the delivered GLB")
        source_nodes = [node for node in source.document["nodes"] if "mesh" in node]
        captured_meshes = record["meshes"]
        selected = []
        if relative.startswith("assets/kart/production/fleet/"):
            # Only the three actually selectable primary hulls are closed-solid
            # gates. Open showroom decals and mechanical extras are still tested
            # for current skin intersections by the independent fleet verifier.
            names = ("LOD0", "LOD1", "LOD2")
            for name in names:
                source_matches = [node for node in source_nodes if node.get("name") == name]
                captured_matches = [mesh for mesh in captured_meshes if mesh.get("source_node_name") == name]
                if len(source_matches) != 1 or len(captured_matches) != 1:
                    raise ValueError("The exact original/current fleet LOD set is incomplete: " + name)
                selected.append((source_matches[0], captured_matches[0]))
            if len(captured_meshes) != len(names):
                raise ValueError("The fleet import probe included an unrelated mesh")
        else:
            if len(source_nodes) != 1 or len(captured_meshes) != 1:
                raise ValueError("The coherent near/derived hull requires one actual mesh")
            selected.append((source_nodes[0], captured_meshes[0]))
        meshes = []
        for node, captured in selected:
            primitives = source.document["meshes"][node["mesh"]]["primitives"]
            measured = inspect_mesh(source, primitives, captured["surfaces"], capture_dir)
            meshes.append({"source_node_name": node.get("name", ""),
                           "captured_node": captured["node"], **measured})
        rows.append({"path": record["path"], "source_sha256": source.sha256,
                     "source": combined_mesh_summary([mesh["source"] for mesh in meshes]),
                     "imported": combined_mesh_summary([mesh["imported"] for mesh in meshes]),
                     "meshes": meshes,
                     "exact_position_sets_preserved_per_surface": [value for mesh in meshes
                         for value in mesh["exact_position_sets_preserved_per_surface"]],
                     "compressed_surfaces": [value for mesh in meshes for value in mesh["compressed_surfaces"]],
                     "surface_formats": [value for mesh in meshes for value in mesh["surface_formats"]],
                     "render_buffer_bytes": sum(mesh["render_buffer_bytes"] for mesh in meshes),
                     "generated_lod_entries": [value for mesh in meshes for value in mesh["generated_lod_entries"]],
                     "import_options": record["import_options"],
                     "import_configuration_sha256": record["import_configuration_sha256"]})
    if not rows or len({row["path"] for row in rows}) != len(rows):
        raise ValueError("The controlled production asset set is empty or duplicated")
    return rows, raw["engine"]


def original_13b_reference(path, current_rows):
    raw = json.loads(path.read_text())
    if raw["source_run_id"] != 46310958944 or raw["artifact_id"] != 15329659668 \
            or raw["source_commit"] != "13b590208a1e588b2ee6808625ea4d914d45761a" \
            or raw["archive_sha256"] != "dc4e4c9013f7b8ee5645f0eda2cab287324bcff637ba69a62216dcc3268f720f" \
            or raw["capture_sha256"] != "4b56c8f6eb571399cf79d81a9c8237f078c31ff16e60447f921fd54e8f7df8ee":
        raise ValueError("The original surface comparison lacks its pinned 13b provenance")
    current = {row["path"]: row for row in current_rows}
    results = []
    for asset in raw["assets"]:
        source_path = path.parent / asset["source_file"]
        geometry_path = path.parent / asset["geometry_file"]
        source = StaticGLB(source_path)
        if source.sha256 != asset["source_sha256"] or sha256(geometry_path) != asset["geometry_sha256"]:
            raise ValueError("Original 13b surface reference bytes differ")
        if asset["path"] not in current or current[asset["path"]]["source_sha256"] != source.sha256:
            raise ValueError("The controlled A/B GLB is not the identical source used by the original 13b capture")
        node = next(node for node in source.document["nodes"] if "mesh" in node)
        parts = []
        for primitive in source.document["meshes"][node["mesh"]]["primitives"]:
            parts.append((source.array(primitive["attributes"]["POSITION"]),
                          [int(value) for value in source.array(primitive["indices"])]))
        original, _ = surface_summary(parts)
        points = read_vectors(geometry_path)
        if len(points) % 3 or len(points) // 3 != asset["triangles"]:
            raise ValueError("Original recorded render triangle count differs")
        captured, _ = surface_summary([(points, list(range(len(points))))])
        if not original["closed"] or captured["closed"]:
            raise ValueError("The assumed original source/import discrepancy is not present in the real 13b arrays")
        if captured != {**current[asset["path"]]["imported"],
                         "distinct_surface_positions": captured["distinct_surface_positions"],
                         "positions_shared_across_material_surfaces": captured["positions_shared_across_material_surfaces"]}:
            raise ValueError("The fresh default import did not reproduce the original captured 13b topology")
        results.append({**asset, "source": original, "captured_render_arrays": captured})
    if sorted(asset["level"] for asset in results) != [0, 1, 2]:
        raise ValueError("Original 13b hull comparison is incomplete")
    return {"provenance": {key: value for key, value in raw.items() if key != "assets"},
            "results": results, "status": "ORIGINAL_RECORDED_IMPORT_DISCREPANCY_REPRODUCED"}


def run(args):
    rows, engine = inspect(args.capture, args.source_root)
    report = {"status": "FAIL", "engine": engine, "source_capture_sha256": sha256(args.capture / "capture.json"),
              "assets": rows, "repair_assets": [], "gameplay_acceptance": False, "device_measurement": False,
              "method": "Exact delivered Float32 positions; the same strict connected-shell closure used by the independent current geometry gate. Separate closed panels touching at an edge stay separate. No snapping or tolerance welding. Global edge counts, material-surface sharing, actual ArrayMesh flags, complete import parameters and GPU buffer bytes are recorded."}
    errors = []
    if args.reference_manifest is not None:
        try:
            report["original_recorded_reference"] = original_13b_reference(args.reference_manifest, rows)
        except Exception as error:
            errors.append("Original reference comparison failed: " + type(error).__name__ + ": " + str(error))
    if args.before is None:
        for row in rows:
            if not row["source"]["closed"]:
                errors.append(row["path"] + ": the delivered source is not closed before import")
            elif not row["imported"]["closed"]:
                if any(row["compressed_surfaces"]) and not row["import_options"].get("meshes/force_disable_compression", False):
                    report["repair_assets"].append(row["path"])
                else:
                    errors.append(row["path"] + ": imported closure changed without an observed compression control")
        report["status"] = "OBSERVED_IMPORT_REQUIRES_COMPRESSION_CONTROL" if report["repair_assets"] else "EXACT_IMPORT_ALREADY_CLOSED"
    else:
        before = json.loads(args.before.read_text())
        previous = {row["path"]: row for row in before["assets"]}
        if set(previous) != {row["path"] for row in rows}:
            errors.append("A/B imported asset sets differ")
        controlled = set(before["repair_assets"])
        if not controlled:
            errors.append("No source-backed import discrepancy was selected for control")
        report["before_report_sha256"] = sha256(args.before)
        for row in rows:
            old = previous.get(row["path"], {})
            if old.get("source_sha256") != row["source_sha256"]:
                errors.append(row["path"] + ": A/B source GLB bytes changed")
                continue
            before_options = dict(old["import_options"])
            expected = dict(before_options)
            if row["path"] in controlled:
                expected["meshes/force_disable_compression"] = True
            if row["import_options"] != expected:
                errors.append(row["path"] + ": a non-compression import setting changed")
            if not row["source"]["closed"] or not row["imported"]["closed"]:
                errors.append(row["path"] + ": actual imported Float32 surface is still not closed")
            if row["path"] in controlled and any(row["compressed_surfaces"]):
                errors.append(row["path"] + ": the renderer still uses compressed attributes")
            if not all(row["exact_position_sets_preserved_per_surface"]):
                errors.append(row["path"] + ": source positions did not survive the controlled import exactly")
        report["status"] = "COMPRESSION_SEAM_CAUSE_CONFIRMED_AND_CONTROLLED_IMPORT_CLOSED"
    report["failures"] = errors
    if errors:
        report["status"] = "FAIL"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print("[DriverImportTopology]", "CAPTURED" if not errors else "FAIL", report["status"], flush=True)
    return not errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--before", type=Path)
    parser.add_argument("--reference-manifest", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    arguments = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raise SystemExit(0 if run(arguments) else 1)
