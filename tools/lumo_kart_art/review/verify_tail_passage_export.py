"""Check exported candidate hulls against original, captured Godot driver skin.

This is an offline asset check. It does not replace re-import, a new engine
capture, visual review or device measurement. Existing source-part checks are
not silently promoted to a new full-vehicle runtime acceptance.
"""

import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys
import zipfile

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB
from build_tail_passage import captured_transform, node_transforms
import verify_tail_fleet as geometry


def mesh_node(asset, name):
    for index, node in enumerate(asset.document["nodes"]):
        if node.get("name") == name and "mesh" in node:
            return index, node["mesh"]
    raise ValueError("Missing selected production node: " + name)


def mesh_surface(asset, index):
    points, faces = [], []
    for primitive in asset.document["meshes"][index]["primitives"]:
        start = len(points)
        points.extend(Vector(p) for p in asset.array(primitive["attributes"]["POSITION"]))
        faces.extend(tuple(start + int(v) for v in face)
                     for face in asset.array(primitive["indices"]).reshape(-1, 3))
    return points, faces


def box(points):
    low, high = geometry.point_bounds(points)
    return low, high - low


def mesh_y_fit(source, fleet):
    node_index, source_index = next((i, n["mesh"]) for i, n in enumerate(source.document["nodes"]) if "mesh" in n)
    target_node, target_index = mesh_node(fleet, "LOD0")
    points, faces = mesh_surface(source, source_index)
    source_transform = node_transforms(source.document)[node_index]
    low, size = box(points)
    # Godot's transformed AABB uses all eight box corners, not transformed
    # vertex extrema. Reproduce that exact production-fit contract.
    corners = [source_transform @ (low + Vector((size.x * x, size.y * y, size.z * z)))
               for x in (0, 1) for y in (0, 1) for z in (0, 1)]
    source_low, source_size = box(corners)
    target_low, target_size = box(mesh_surface(fleet, target_index)[0])
    calibrated = source.document.get("asset", {}).get("extras", {}).get("lumo_tail_passage", {}).get("runtime_fit")
    if calibrated is not None:
        source_low, source_size = Vector(calibrated["source_min"]), Vector(calibrated["source_size"])
        target_low, target_size = Vector(calibrated["target_min"]), Vector(calibrated["target_size"])
    scale = Vector((target_size.z / source_size.x, target_size.y / source_size.y,
                    target_size.x / source_size.z)) * 0.96
    yaw = Matrix.Rotation(-np.pi / 2.0, 3, "Y")
    basis = yaw @ Matrix.Diagonal(scale)
    fitted = basis.to_4x4()
    fitted.translation = target_low + target_size * 0.5 - basis @ (source_low + source_size * 0.5)
    transform = node_transforms(fleet.document)[target_node] @ fitted @ source_transform
    return points, faces, transform


def coherent_meshy_level(root, design, near, fleet, level, family):
    """Read the exact delivered child geometry under the one measured near fit."""
    if family["near_sha256"] != near.sha256 or family["near_image_sha256"] != near.image_hashes():
        raise ValueError("LOD family differs from the opened near source: " + design)
    rows = [row for row in family["levels"] if row["level"] == level]
    if len(rows) != 1:
        raise ValueError("Incomplete coherent LOD level: " + design)
    row = rows[0]
    expected_path = "assets/kart/production/tail_passage/lods/%s_lod%d.glb" % (design, level)
    if row["path"] != expected_path:
        raise ValueError("Unexpected derived LOD path: " + row["path"])
    child = StaticGLB(root / row["path"])
    if child.sha256 != row["sha256"] or len(child.raw) != row["bytes"] or child.image_hashes():
        raise ValueError("Derived LOD bytes do not match their manifest: " + design)
    lineage = child.document.get("asset", {}).get("extras", {}).get("lumo_lod_family", {})
    material_hash = hashlib.sha256(json.dumps(
        near.document["materials"], sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    if lineage.get("source_near_sha256") != near.sha256 \
            or lineage.get("source_image_sha256") != near.image_hashes() \
            or lineage.get("source_materials_sha256") != material_hash \
            or lineage.get("shared_near_materials_required") is not True:
        raise ValueError("Derived LOD material/source lineage changed: " + design)
    node, mesh = next((i, n["mesh"]) for i, n in enumerate(child.document["nodes"]) if "mesh" in n)
    near_node, _ = next((i, n["mesh"]) for i, n in enumerate(near.document["nodes"]) if "mesh" in n)
    source_transform = node_transforms(near.document)[near_node]
    child_transform = node_transforms(child.document)[node]
    if max(abs(source_transform[i][j] - child_transform[i][j]) for i in range(4) for j in range(4)) > 1e-7:
        raise ValueError("Derived LOD introduced a different source transform: " + design)
    slots = [p["material"] for p in child.document["meshes"][mesh]["primitives"]]
    if slots != family["material_slots"]:
        raise ValueError("Derived LOD material surfaces were reordered: " + design)
    points, faces = mesh_surface(child, mesh)
    budget = {1: 10000, 2: 6000}[level]
    preferred = {1: 10000, 2: 5000}[level]
    if len(faces) != row.get("triangles") or len(faces) > budget:
        raise ValueError("Actual delivered coherent LOD exceeds its fixed triangle ceiling: " + design)
    if row.get("triangle_budget") != budget or lineage.get("triangle_budget") != budget \
            or row.get("triangle_target") != preferred \
            or row.get("preferred_triangle_target_met") != (len(faces) <= preferred):
        raise ValueError("LOD target/budget provenance differs from actual geometry: " + design)
    _, _, transform = mesh_y_fit(near, fleet)
    return points, faces, transform, row["path"], child.sha256


def vectors(raw):
    count, = struct.unpack_from("<I", raw)
    if len(raw) != 4 + 12 * count:
        raise ValueError("Invalid captured skin byte count")
    return [Vector(p) for p in struct.iter_unpack("<fff", raw[4:])]


def run(args):
    with zipfile.ZipFile(args.capture) as archive:
        capture = json.loads(archive.read("tail/captures.json"))
        index = {row["key"]: row for row in json.loads(archive.read("skin_index.json"))}
        if capture["status"] != "PASS" or capture["failures"]:
            raise ValueError("Source driver capture did not pass its acquisition checks")
        topology = capture["topology"][0]
        tail_faces = topology["tail_faces"]
        tail_ids = sorted({i for face in tail_faces for i in face})
        body_faces = topology["body_faces"]
        body_ids = sorted({i for face in body_faces for i in face})
        designs = args.designs.split(",") if args.designs else capture["designs"]
        if not designs or len(set(designs)) != len(designs) or any(design not in capture["designs"] for design in designs):
            raise ValueError("Invalid or repeated design selection")
        failures, rows, assets = [], [], {}
        registry_path = args.candidate_root / "assets/kart/production/tail_passage/lod_families.json"
        families = json.loads(registry_path.read_text())["families"] if registry_path.exists() else {}
        checked_skins = set()
        source_hashes = capture["asset_sha256"]
        for design in designs:
            relative = Path("assets/kart/production/fleet") / (design + ".glb")
            fleet = StaticGLB(args.candidate_root / relative)
            original_fleet = StaticGLB(args.original_root / relative)
            if original_fleet.sha256 != source_hashes["res://" + relative.as_posix()]:
                raise ValueError("Source fleet differs from the measured capture: " + design)
            original_transforms = node_transforms(original_fleet.document)
            fleet_transforms = node_transforms(fleet.document)
            assets[relative.as_posix()] = fleet.sha256
            if "lumo_tail_passage" not in fleet.document.get("asset", {}).get("extras", {}):
                raise ValueError("Candidate fleet has no authored passage revision: " + design)
            revision = fleet.document["asset"]["extras"]["lumo_tail_passage"]["revision"]
            inspect_body = revision.startswith("driver_passage_")
            meshy_path = Path("assets/kart/production/meshy") / (design + ".glb")
            has_meshy = "res://" + meshy_path.as_posix() in source_hashes
            if has_meshy:
                original_meshy = StaticGLB(args.original_root / meshy_path)
                if original_meshy.sha256 != source_hashes["res://" + meshy_path.as_posix()]:
                    raise ValueError("Source Meshy hull differs from the measured capture: " + design)
            meshy = StaticGLB(args.candidate_root / meshy_path) if has_meshy else None
            if meshy is not None:
                assets[meshy_path.as_posix()] = meshy.sha256
                if inspect_body:
                    registry_path = args.candidate_root / "assets/kart/production/tail_passage/runtime_fit.json"
                    fit_record = json.loads(registry_path.read_text())["fits"][design]
                    expected_fit = {**meshy.document["asset"]["extras"]["lumo_tail_passage"]["runtime_fit"],
                                    "authored_meshy_sha256": meshy.sha256}
                    if fit_record != expected_fit:
                        raise ValueError("Runtime fit registry differs from the authored candidate: " + design)
            if args.require_coherent_lods and meshy is not None and design not in families:
                raise ValueError("Missing required coherent Meshy LOD family: " + design)
            for level in range(3):
                if level > 0 and meshy is not None and design in families:
                    points, faces, transform, child_path, child_hash = coherent_meshy_level(
                        args.candidate_root, design, meshy, fleet, level, families[design])
                    assets[child_path] = child_hash
                elif level == 0 and meshy is not None:
                    points, faces, transform = mesh_y_fit(meshy, fleet)
                else:
                    node_index, mesh_index = mesh_node(fleet, "LOD%d" % level)
                    points, faces = mesh_surface(fleet, mesh_index)
                    transform = fleet_transforms[node_index]
                points = [transform @ p for p in points]
                hull = BVHTree.FromPolygons(points, faces, all_triangles=True)
                shells = geometry.components(points, faces)
                solids = [(BVHTree.FromPolygons(points, shell["faces"], all_triangles=True),
                           geometry.point_bounds([points[i] for i in shell["vertices"]]))
                          for shell in shells if shell["closed"]]
                for phase in capture["phases"]:
                    sample = next(row for row in capture["samples"] if row["key"] == "%s_%s_lod1" % (design, phase))
                    original_node, _ = mesh_node(original_fleet, "LOD1")
                    piece = next(p for p in sample["pieces"] if p["node"].endswith("/LOD1"))
                    body = captured_transform(piece["transform"]) @ original_transforms[original_node].inverted()
                    pose_key = "%s_%s_lod0" % (design, phase)
                    skin_row = index[pose_key]
                    raw_skin = archive.read(skin_row["file"])
                    if skin_row["file"] not in checked_skins:
                        if hashlib.sha256(raw_skin).hexdigest() != skin_row["sha256"]:
                            raise ValueError("Captured skin byte hash mismatch: " + pose_key)
                        checked_skins.add(skin_row["file"])
                    skin = [body.inverted() @ p for p in vectors(raw_skin)]
                    if len(skin) != topology["vertex_count"]:
                        raise ValueError("Original skin topology mismatch: " + pose_key)
                    tail = BVHTree.FromPolygons(skin, tail_faces, all_triangles=True)
                    crossings = len(hull.overlap(tail))
                    body_crossings = 0
                    body_inside = 0
                    if inspect_body:
                        driver_body = BVHTree.FromPolygons(skin, body_faces, all_triangles=True)
                        body_crossings = len(hull.overlap(driver_body))
                        body_inside = sum(geometry.strictly_inside(skin[i], tree, bounds)
                                          for tree, bounds in solids for i in body_ids
                                          if geometry.in_bounds(skin[i], bounds, -geometry.EPSILON))
                    inside = sum(geometry.strictly_inside(skin[i], tree, bounds)
                                 for tree, bounds in solids for i in tail_ids
                                 if geometry.in_bounds(skin[i], bounds, -geometry.EPSILON))
                    gap = min(hull.find_nearest(skin[i])[3] for i in tail_ids)
                    key = "%s_%s_lod%d" % (design, phase, level)
                    if crossings or inside or body_crossings or body_inside:
                        failures.append({"key": key, "crossings": crossings, "inside_vertices": inside,
                                         "body_crossings": body_crossings, "contained_body_vertices": body_inside})
                    rows.append({"key": key, "crossings": crossings, "inside_vertices": inside,
                                 "body_surface_checked": inspect_body, "body_crossings": body_crossings,
                                 "contained_body_vertices": body_inside,
                                 "minimum_sampled_vertex_gap_m": gap,
                                 "closed_components": len(solids), "open_or_nonmanifold_components": len(shells) - len(solids)})
                print(json.dumps({"design": design, "lod": level,
                                  "crossings": sum(row["crossings"] for row in rows[-len(capture["phases"]):]),
                                  "body_crossings": sum(row["body_crossings"] for row in rows[-len(capture["phases"]):]),
                                  "contained_body_vertices": sum(row["contained_body_vertices"] for row in rows[-len(capture["phases"]):]),
                                  "inside_vertices": sum(row["inside_vertices"] for row in rows[-len(capture["phases"]):])}), flush=True)
    expected_samples = len(designs) * len(capture["phases"]) * 3
    if len(rows) != expected_samples:
        failures.append({"incomplete_matrix": {"expected": expected_samples, "actual": len(rows)}})
    result = {"status": "OFFLINE_CANDIDATE_PASS" if not failures and rows else "FAIL", "samples": rows,
              "sample_count": len(rows), "failures": failures, "candidate_asset_sha256": assets,
              "expected_samples": expected_samples, "coherent_lod_families_required": args.require_coherent_lods,
              "source_skin_archive_sha256": hashlib.sha256(args.capture.read_bytes()).hexdigest(),
              "verifier_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "geometry_gate_sha256": hashlib.sha256(Path(geometry.__file__).read_bytes()).hexdigest(),
              "source_capture_engine": capture["engine"], "source_capture_seat_sha256": capture["seat_sha256"],
              "method": "Exported float32 GLB primitives evaluated with the existing production fit, compared against actually captured original Godot tail skin in the measured sprung-body frame. Triangle overlap and closed-component interior parity are independent Blender BVH checks.",
              "limits": "Offline candidate hull check only. It does not re-import or render the candidate, re-evaluate the current driver, certify unmeasured animation times, test equipped parts or measure device performance. Open/nonmanifold components have no asserted solid interior. Sampled vertex gap is not a conservative triangle-to-triangle distance."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print("[TailPassageExport]", result["status"], len(rows), flush=True)
    return not failures and bool(rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--candidate-root", type=Path, required=True)
    parser.add_argument("--original-root", type=Path, required=True)
    parser.add_argument("--designs")
    parser.add_argument("--require-coherent-lods", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raise SystemExit(0 if run(args) else 1)

