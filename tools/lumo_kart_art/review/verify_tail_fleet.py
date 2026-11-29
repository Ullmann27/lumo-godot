"""Verify actual Godot skin against visible selected vehicle surfaces and solids.

blender -b -t 1 --python-exit-code 1 --python verify_tail_fleet.py -- \
    --samples /tmp/lumo-tail-fleet --output /tmp/lumo-tail-fleet/report.json

Geometry is captured once per live Mesh resource; each pose records its exact
transform. No authored Blender source is substituted for the selected GLB.
"""

import argparse
import json
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
import math

EPSILON = 0.000001
RAY_DIRECTIONS = tuple(Vector(v).normalized() for v in (
    (1.0, 0.3713907, 0.2171331), (-0.319117, 1.0, 0.482371),
    (0.173319, -0.293117, 1.0)))


def read_vectors(path: Path) -> list[Vector]:
    data = path.read_bytes()
    count, = struct.unpack_from("<I", data)
    if len(data) != 4 + 12 * count:
        raise ValueError(f"Invalid geometry length: {path}")
    return [Vector(value) for value in struct.iter_unpack("<fff", data[4:])]


def point_bounds(points):
    if not points:
        return None
    return tuple(Vector(value) for value in (
        [min(point[axis] for point in points) for axis in range(3)],
        [max(point[axis] for point in points) for axis in range(3)]))


def in_bounds(point, bounds, margin=EPSILON):
    return bounds is not None and all(
        bounds[0][axis] - margin <= point[axis] <= bounds[1][axis] + margin
        for axis in range(3))


def bounds_overlap(a, b, margin=EPSILON):
    return a is not None and b is not None and all(
        a[1][axis] + margin >= b[0][axis] and b[1][axis] + margin >= a[0][axis]
        for axis in range(3))


def components(points, faces):
    """Recover shells through two-face edges, then check each shell's edges.

    Render UV/normal seams use identical delivered Float32 positions. Do not\n    round distinct vertices together: sub-micrometre inner-wall fans can otherwise\n    become a false four-face edge. Separate closed panels
    may touch at a four-face edge; that edge must not merge their interiors.
    An open or internally non-manifold connected shell remains rejected.
    """
    unique = {}
    welded = []
    for point in points:
        key = tuple(float(value) for value in point)
        welded.append(unique.setdefault(key, len(unique)))
    parent = list(range(len(faces)))

    def root(index):
        while parent[index] != index:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    edges = defaultdict(list)
    valid = set()
    for index, face in enumerate(faces):
        ids = [welded[v] for v in face]
        if len(set(ids)) != 3:
            continue
        if (points[face[1]] - points[face[0]]).cross(points[face[2]] - points[face[0]]).length_squared <= 0.0:
            continue
        valid.add(index)
        for a, b in zip(ids, ids[1:] + ids[:1]):
            edges[tuple(sorted((a, b)))].append(index)
    for linked in edges.values():
        if len(linked) == 2:
            parent[root(linked[1])] = root(linked[0])
    groups = defaultdict(list)
    for index in valid:
        groups[root(index)].append(index)
    bad_groups = set()
    for linked in edges.values():
        local_counts = Counter(root(index) for index in linked)
        bad_groups.update(group for group, count in local_counts.items() if count != 2)
    return [{"faces": [faces[index] for index in indices], "closed": group not in bad_groups,
             "vertices": sorted({v for index in indices for v in faces[index]})}
            for group, indices in groups.items()]


def strictly_inside(point, tree, bounds):
    """Three-direction parity on a topologically closed component, away from skin."""
    if not in_bounds(point, bounds, -EPSILON):
        return False
    nearest = tree.find_nearest(point)
    if nearest[0] is None or nearest[3] <= EPSILON:
        return False
    maximum_distance = (bounds[1] - bounds[0]).length * 4.0 + 1.0
    votes = 0
    for direction in RAY_DIRECTIONS:
        origin = point.copy()
        remaining = maximum_distance
        crossings = 0
        for _ in range(2048):
            location, normal, face, distance = tree.ray_cast(origin, direction, remaining)
            if location is None:
                break
            if abs(normal.dot(direction)) > EPSILON:
                crossings += 1
            step = max(distance, 0.0) + EPSILON * 4.0
            remaining -= step
            origin += direction * step
            if remaining <= 0.0:
                break
        else:
            raise ValueError("Closed-component ray exceeded its traversal bound")
        votes += crossings % 2
    return votes >= 2


def transformed(points, values):
    if len(values) != 12:
        raise ValueError("Invalid captured Transform3D")
    basis = Matrix((values[0:3], values[3:6], values[6:9])).transposed()
    origin = Vector(values[9:12])
    return [basis @ point + origin for point in points]



def verify_physical_support(sample, skin, geometry):
    """Independently ray-test sampled skin vertices against the visible seat/pads."""
    evidence = sample.get("physical_support", {})
    errors = []
    output = {"checked": True, "contacts": []}
    if not evidence.get("active"):
        return {**output, "failures": ["missing physical support capture"]}
    heel = evidence.get("sole_skin", {})
    if not heel.get("active") or heel.get("changed_vertices", 0) <= 0:
        errors.append("original heel skin repair was not active")
    if not heel.get("original_surface_data_preserved"):
        errors.append("heel repair did not preserve source surface data")
    if heel.get("maximum_weight_sum_error", 1.0) > 1e-6:
        errors.append("heel repair changed source influence totals")
    up = Vector(evidence.get("up", (0, 0, 0)))
    if not all(math.isfinite(v) for v in up) or abs(up.length - 1.0) > 1e-4:
        return {**output, "failures": errors + ["invalid support normal"]}
    nearest_skin = KDTree(len(skin))
    for index, point in enumerate(skin):
        nearest_skin.insert(point, index)
    nearest_skin.balance()
    surfaces = {}
    floor_present = False
    for piece in sample["pieces"]:
        if "/DriverCockpit/" not in piece["node"]:
            continue
        name = piece["node"].rsplit("/", 1)[-1]
        floor_present |= name == "FootwellFloor"
        if name in {"FootwellFloor", "Pedal_L", "Pedal_R", "SeatCushion"}:
            _, _, closed_parts = geometry[piece["geometry"]]
            if not closed_parts or any(not part["closed"] for part in closed_parts):
                errors.append("visible support has an open or non-manifold boundary: " + name)
        if name not in {"Pedal_L", "Pedal_R", "SeatCushion"}:
            continue
        local, faces, _ = geometry[piece["geometry"]]
        points = transformed(local, piece["transform"])
        if name in surfaces:
            errors.append("duplicate visible support: " + name)
        surfaces[name] = BVHTree.FromPolygons(points, faces, all_triangles=True)
    if not floor_present:
        errors.append("no visible closed footwell floor was captured")
    entries = evidence.get("feet", []) + [evidence.get("seat", {})]
    if {e.get("part") for e in entries} != {"Pedal_L", "Pedal_R", "SeatCushion"} or len(entries) != 3:
        return {**output, "failures": errors + ["incomplete actual support matrix"]}
    for entry in entries:
        name = entry["part"]
        points = entry.get("points", [])
        distances = []
        unsupported = 0
        if name not in surfaces or not points:
            errors.append("missing visible surface or skin samples: " + name)
            continue
        for values in points:
            point = Vector(values)
            if not all(math.isfinite(v) for v in point):
                errors.append("non-finite support sample: " + name)
                continue
            _, _, skin_distance = nearest_skin.find(point)
            if skin_distance > 1e-5:
                errors.append("support point is not an actual evaluated skin vertex: " + name)
                continue
            location, _, _, distance = surfaces[name].ray_cast(point, -up, 0.15)
            if location is None:
                unsupported += 1
            else:
                distances.append(float(distance))
        minimum = min(distances, default=None)
        seat = name == "SeatCushion"
        lower = 0.004 if seat else 0.001
        upper = (0.055 if sample["phase"] == "celebrate" else 0.018) if seat else 0.006
        if minimum is None or not lower <= minimum <= upper:
            errors.append(f"{name} skin/surface gap outside [{lower}, {upper}] m: {minimum}")
        reported = entry.get("distance_m", -1.0)
        if minimum is not None and (not math.isfinite(reported) or abs(minimum - reported) > 1e-4):
            errors.append("runtime support ray disagrees with captured triangles: " + name)
        output["contacts"].append({"part": name, "skin_sample_count": len(points),
            "supported_samples": len(distances), "unsupported_samples": unsupported,
            "minimum_gap_m": minimum, "runtime_gap_m": reported,
            "allowed_minimum_m": lower, "allowed_maximum_m": upper})
    output["failures"] = errors
    return output


def run(samples_path: Path, output_path: Path, require_body_clearance: bool = False,
        require_physical_support: bool = False, require_closed_hulls: bool = False) -> bool:
    capture = json.loads((samples_path / "captures.json").read_text())
    failures = list(capture["failures"])
    if require_closed_hulls and capture.get("vehicle_geometry_contract") != "unsnapped_gpu_triangles_v1":
        raise ValueError("Closed visible hull validation requires actual unsnapped render vertices")
    if not capture["topology"]:
        raise ValueError("The capture contains no original Lumo skin")
    topology = capture["topology"][0]
    tail_faces = topology["tail_faces"]
    body_faces = topology["body_faces"]
    weights = topology["weights"]
    if require_body_clearance and "attachment_faces" not in topology:
        raise ValueError("Full body clearance requires captured attachment transition faces")
    complete_body_faces = body_faces + topology.get("attachment_faces", [])
    body_vertices = sorted({i for face in complete_body_faces for i in face})
    # Grasping the real steering rim intentionally brings fingers/palms into
    # contact. Only those hand faces are exempt for that one mechanical part.
    wheel_body_faces = [face for face in complete_body_faces if not any(
        weights[i]["dominant_bone"].startswith(("Hand.", "Wrist.", "Finger_")) for i in face)]
    wheel_body_vertices = sorted({i for face in wheel_body_faces for i in face})
    free_tail_faces = {
        index for index, face in enumerate(tail_faces)
        if any(weights[v]["dominant_bone"] in ("Tail1", "Tail2", "Tail3", "TailTip") for v in face)}
    tail_vertices = sorted({index for face in tail_faces for index in face})
    geometry = {}
    for key, resource in capture["vehicle_geometries"].items():
        points = read_vectors(samples_path / resource["file"])
        if len(points) % 3:
            raise ValueError("Vehicle geometry is not triangular: " + key)
        faces = [(i, i + 1, i + 2) for i in range(0, len(points), 3)]
        geometry[key] = (points, faces, components(points, faces))
    results = []
    for sample in capture["samples"]:
        skin = read_vectors(samples_path / sample["skin"])
        if len(skin) != topology["vertex_count"]:
            raise ValueError("Skin topology changed: " + sample["key"])
        tail = BVHTree.FromPolygons(skin, tail_faces, all_triangles=True)
        body = BVHTree.FromPolygons(skin, body_faces, all_triangles=True)
        tail_bounds = point_bounds([skin[index] for index in tail_vertices])
        complete_body = BVHTree.FromPolygons(skin, complete_body_faces, all_triangles=True) if require_body_clearance else None
        wheel_body = BVHTree.FromPolygons(skin, wheel_body_faces, all_triangles=True) if require_body_clearance else None
        body_bounds = point_bounds([skin[index] for index in body_vertices]) if require_body_clearance else None
        body_parts = Counter()
        body_contained = Counter()
        body_hit_bones = {}
        body_inside_bones = {}
        body_contact_examples = {}
        selected_hulls = 0
        parts = Counter()
        contained = Counter()
        minimum_gap = None
        closed_count = 0
        open_count = 0
        for piece in sample["pieces"]:
            local, faces, shells = geometry[piece["geometry"]]
            points = transformed(local, piece["transform"])
            bounds = point_bounds(points)
            name = piece["node"].rsplit("/", 1)[-1]
            selected_hull = (name.startswith(("MeshyLOD0_", "MeshyLOD1_", "MeshyLOD2_"))
                             or (name in ("LOD0", "LOD1", "LOD2") and "/Shell_" in piece["node"]))
            if selected_hull:
                selected_hulls += 1
                if require_closed_hulls and (not shells or any(not shell["closed"] for shell in shells)):
                    failures.append(sample["key"] + ": opened production hull is not a closed Float32 surface: "
                                    + piece["node"])
            check_body = require_body_clearance and bounds_overlap(bounds, body_bounds, 0.02)
            if not bounds_overlap(bounds, tail_bounds, 0.12) and not check_body:
                continue
            obstacle = BVHTree.FromPolygons(points, faces, all_triangles=True)
            permitted_hand_contact = "/SteeringWheel/" in piece["node"]
            tested_body = wheel_body if permitted_hand_contact else complete_body
            tested_body_faces = wheel_body_faces if permitted_hand_contact else complete_body_faces
            tested_body_vertices = wheel_body_vertices if permitted_hand_contact else body_vertices
            if check_body:
                body_hits = obstacle.overlap(tested_body)
                if body_hits:
                    body_parts[piece["node"]] += len(body_hits)
                    hit_face_ids = {pair[1] for pair in body_hits}
                    body_hit_bones[piece["node"]] = dict(Counter(
                        weights[index]["dominant_bone"] for face in hit_face_ids
                        for index in tested_body_faces[face]))
                    body_contact_examples[piece["node"]] = [
                        {"driver_indices": list(tested_body_faces[b]),
                         "driver_positions": [list(skin[index]) for index in tested_body_faces[b]],
                         "driver_bones": [weights[index]["dominant_bone"] for index in tested_body_faces[b]],
                         "vehicle_positions": [list(points[index]) for index in faces[a]]}
                        for a, b in body_hits[:6]]
            hits = obstacle.overlap(tail)
            if hits:
                parts[piece["node"]] += len(hits)
            for index in tail_vertices:
                nearest = obstacle.find_nearest(skin[index])
                if nearest[0] is not None:
                    minimum_gap = nearest[3] if minimum_gap is None else min(minimum_gap, nearest[3])
            for shell in shells:
                if not shell["closed"]:
                    open_count += 1
                    continue
                closed_count += 1
                shell_bounds = point_bounds([points[index] for index in shell["vertices"]])
                candidates = [index for index in tail_vertices if in_bounds(skin[index], shell_bounds, -EPSILON)]
                body_candidates = [index for index in tested_body_vertices if in_bounds(skin[index], shell_bounds, -EPSILON)] if check_body else []
                if not candidates and not body_candidates:
                    continue
                solid = BVHTree.FromPolygons(points, shell["faces"], all_triangles=True)
                inside = sum(strictly_inside(skin[index], solid, shell_bounds) for index in candidates)
                if inside:
                    contained[piece["node"]] += inside
                body_inside_ids = [index for index in body_candidates if strictly_inside(skin[index], solid, shell_bounds)]
                if body_inside_ids:
                    body_contained[piece["node"]] += len(body_inside_ids)
                    counter = Counter(body_inside_bones.get(piece["node"], {}))
                    counter.update(weights[index]["dominant_bone"] for index in body_inside_ids)
                    body_inside_bones[piece["node"]] = dict(counter)
        physical_support = verify_physical_support(sample, skin, geometry) if require_physical_support else {"checked": False}
        for error in physical_support.get("failures", []):
            failures.append(sample["key"] + ": " + error)
        free_hits = [(a, b) for a, b in body.overlap(tail) if b in free_tail_faces]
        if require_body_clearance and selected_hulls == 0:
            failures.append(sample["key"] + ": no actual selected production hull was captured")
        if body_parts:
            failures.append(f"{sample['key']}: {sum(body_parts.values())} body/vehicle surface intersections")
        if body_contained:
            failures.append(f"{sample['key']}: {sum(body_contained.values())} body vertices inside vehicle solids")
        if parts:
            failures.append(f"{sample['key']}: {sum(parts.values())} tail/vehicle surface intersections")
        if contained:
            failures.append(f"{sample['key']}: {sum(contained.values())} tail vertices inside closed vehicle solids")
        if free_hits:
            failures.append(f"{sample['key']}: {len(free_hits)} free-tail/body surface intersections")
        result = {**sample, "tail_vehicle_intersections": sum(parts.values()), "vehicle_parts": dict(parts),
                  "contained_tail_vertices": sum(contained.values()), "containing_vehicle_parts": dict(contained),
                  "closed_vehicle_components_near_tail": closed_count, "open_vehicle_components_near_tail": open_count,
                  "free_tail_body_intersections": len(free_hits), "minimum_sampled_vertex_gap_m": minimum_gap,
                  "full_body_clearance_checked": require_body_clearance, "body_vehicle_intersections": sum(body_parts.values()),
                  "body_vehicle_parts": dict(body_parts), "contained_body_vertices": sum(body_contained.values()),
                  "containing_body_parts": dict(body_contained), "selected_production_hulls": selected_hulls,
                  "body_hit_bones": body_hit_bones, "body_inside_bones": body_inside_bones,
                  "body_contact_examples": body_contact_examples,
                  "physical_support_result": physical_support}
        results.append(result)
        print(json.dumps({"key": sample["key"], "vehicle_intersections": sum(parts.values()),
                          "contained_vertices": sum(contained.values()), "free_tail_body": len(free_hits),
                          "parts": dict(parts), "vertex_gap_m": minimum_gap,
                          "body_intersections": sum(body_parts.values()), "contained_body_vertices": sum(body_contained.values()),
                          "body_parts": dict(body_parts)}), flush=True)
    report = {"status": "PASS" if not failures and results else "FAIL", "failures": failures,
              "method": "Blender triangle BVH overlap on current visible Godot vehicle surfaces and evaluated original skinned tail, plus three-direction parity for tail vertices inside edge-connected closed vehicle components. Split render vertices are welded only when their delivered Float32 positions are identical; distinct inner-wall fans are never quantized together. Self-check includes distal-tail triangles; the anatomical TailBase attachment is excluded from the free-tail/body test.",
              "limits": "Open/non-manifold artistic meshes have no asserted solid interior; surface crossings are still checked. A vehicle component entirely enclosed by an open tail patch without any crossed surfaces is not a certified solid-volume test. Sampled vertex gap is not a conservative triangle-to-triangle clearance. Device performance and visible-animation review remain separate checks.",
              "full_body_clearance_checked": require_body_clearance,
              "physical_support_checked": require_physical_support,
              "closed_production_hulls_required": require_closed_hulls,
              "vehicle_geometry_contract": capture.get("vehicle_geometry_contract", "legacy_collision_triangles"),
              "physical_support_method": "When required, evaluated skin vertices are independently matched within 1e-5 m, then ray-tested along the actual sprung-body normal against captured visible cushion and pedal triangles. All intersections remain forbidden by the separate full-body test.",
              "body_contact_rule": "When enabled, all captured body and attachment surfaces are checked against every visible vehicle piece. Only hand/wrist/finger faces may grasp the mechanical SteeringWheel mesh. This does not exempt head, torso or limbs from that wheel.",
              "engine": capture["engine"], "designs": capture["designs"], "phases": capture["phases"],
              "lods": capture["lods"], "sample_count": len(results), "samples": results,
              "seat_sha256": capture["seat_sha256"], "vehicle_sha256": capture["vehicle_sha256"],
              "asset_sha256": capture.get("asset_sha256", {})}
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(f"[TailFleetBVH] {report['status']}: {len(results)} actual runtime poses", flush=True)
    return report["status"] == "PASS"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=Path, default=Path("/tmp/lumo-tail-fleet"))
    parser.add_argument("--output", type=Path, default=Path("/tmp/lumo-tail-fleet/report.json"))
    parser.add_argument("--require-body-clearance", action="store_true")
    parser.add_argument("--require-physical-support", action="store_true")
    parser.add_argument("--require-closed-production-hulls", action="store_true")
    arguments = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raise SystemExit(0 if run(arguments.samples, arguments.output, arguments.require_body_clearance,
                             arguments.require_physical_support, arguments.require_closed_production_hulls) else 1)
