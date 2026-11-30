"""Verify actual Godot skin against visible selected vehicle surfaces and solids.

blender -b -t 1 --python-exit-code 1 --python verify_tail_fleet.py -- \
    --samples /tmp/lumo-tail-fleet --output /tmp/lumo-tail-fleet/report.json

Geometry is captured once per live Mesh resource; each pose records its exact
transform. No authored Blender source is substituted for the selected GLB.
"""

import argparse
import json
import math
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

EPSILON = 0.000001
RAY_DIRECTIONS = tuple(Vector(v).normalized() for v in (
    (1.0, 0.3713907, 0.2171331), (-0.319117, 1.0, 0.482371),
    (0.173319, -0.293117, 1.0)))


def read_vectors(path: Path) -> list[Vector]:
    data = path.read_bytes()
    count, = struct.unpack_from("<I", data)
    if len(data) != 4 + 12 * count:
        raise ValueError(f"Invalid geometry length: {path}")
    points = [Vector(value) for value in struct.iter_unpack("<fff", data[4:])]
    if any(not all(math.isfinite(coordinate) for coordinate in point) for point in points):
        raise ValueError(f"Non-finite captured geometry: {path}")
    return points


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

    Render UV/normal seams are welded geometrically. Separate closed panels
    may touch at a four-face edge; that edge must not merge their interiors.
    An open or internally non-manifold connected shell remains rejected.
    """
    unique = {}
    welded = []
    for point in points:
        key = tuple(round(value, 7) for value in point)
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
        # Tiny positive float32 lip triangles still close real exported edges.
        # Dropping them by an area cutoff fabricated openings in the proven
        # authored hull. Only a truly collapsed triangle has no surface.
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


def driver_hull_clearance(skin, driver, driver_vertices, pieces, geometry):
    """Whole original driver versus actual exterior/seat/feedback geometry.

    Hands touching their mechanical grips and soles on pedals remain covered
    by the independent contact-error gate. They are not exterior-shell solids.
    The anatomical tail attachment is included in this whole-skin check.
    """
    driver_bounds = point_bounds([skin[index] for index in driver_vertices])
    crossings, contained, open_parts = Counter(), Counter(), Counter()
    hull_count = 0
    for piece in pieces:
        if not piece.get("driver_hull", False):
            continue
        hull_count += 1
        local, faces, shells = geometry[piece["geometry"]]
        points = transformed(local, piece["transform"])
        open_parts[piece["node"]] += sum(not shell["closed"] for shell in shells)
        if not bounds_overlap(point_bounds(points), driver_bounds):
            continue
        obstacle = BVHTree.FromPolygons(points, faces, all_triangles=True)
        crossings[piece["node"]] += len(obstacle.overlap(driver))
        for shell in shells:
            if not shell["closed"]:
                continue
            bounds = point_bounds([points[index] for index in shell["vertices"]])
            candidates = [index for index in driver_vertices if in_bounds(skin[index], bounds, -EPSILON)]
            if not candidates:
                continue
            solid = BVHTree.FromPolygons(points, shell["faces"], all_triangles=True)
            contained[piece["node"]] += sum(strictly_inside(skin[index], solid, bounds) for index in candidates)
    return {"driver_hull_count": hull_count,
            "driver_hull_intersections": sum(crossings.values()),
            "driver_hull_parts": {key: count for key, count in crossings.items() if count},
            "contained_driver_vertices": sum(contained.values()),
            "containing_driver_hulls": {key: count for key, count in contained.items() if count},
            "open_driver_hull_components": sum(open_parts.values()),
            "open_driver_hulls": {key: count for key, count in open_parts.items() if count}}


def run(samples_path: Path, output_path: Path) -> bool:
    capture = json.loads((samples_path / "captures.json").read_text())
    failures = list(capture["failures"])
    if not capture["topology"]:
        raise ValueError("The capture contains no original Lumo skin")
    topology = capture["topology"][0]
    if capture.get("status") != "PASS":
        failures.append("The actual runtime capture did not pass acquisition")
    if not topology.get("full_faces"):
        raise ValueError("Full original skin topology is required, including anatomical transition triangles")
    if len(capture["samples"]) != capture["expected_samples"]:
        failures.append("The captured pose matrix is incomplete")
    tail_faces = topology["tail_faces"]
    body_faces = topology["body_faces"]
    full_faces = topology["full_faces"]
    driver_vertices = sorted({index for face in full_faces for index in face})
    weights = topology["weights"]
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
        driver = BVHTree.FromPolygons(skin, full_faces, all_triangles=True)
        driver_result = driver_hull_clearance(skin, driver, driver_vertices, sample["pieces"], geometry)
        tail_bounds = point_bounds([skin[index] for index in tail_vertices])
        parts = Counter()
        contained = Counter()
        minimum_gap = None
        closed_count = 0
        open_count = 0
        for piece in sample["pieces"]:
            local, faces, shells = geometry[piece["geometry"]]
            points = transformed(local, piece["transform"])
            bounds = point_bounds(points)
            if not bounds_overlap(bounds, tail_bounds, 0.12):
                continue
            obstacle = BVHTree.FromPolygons(points, faces, all_triangles=True)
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
                if not candidates:
                    continue
                solid = BVHTree.FromPolygons(points, shell["faces"], all_triangles=True)
                inside = sum(strictly_inside(skin[index], solid, shell_bounds) for index in candidates)
                if inside:
                    contained[piece["node"]] += inside
        free_hits = [(a, b) for a, b in body.overlap(tail) if b in free_tail_faces]
        if parts:
            failures.append(f"{sample['key']}: {sum(parts.values())} tail/vehicle surface intersections")
        if contained:
            failures.append(f"{sample['key']}: {sum(contained.values())} tail vertices inside closed vehicle solids")
        if free_hits:
            failures.append(f"{sample['key']}: {len(free_hits)} free-tail/body surface intersections")
        if not driver_result["driver_hull_count"]:
            failures.append(f"{sample['key']}: missing actual visible driver hull geometry")
        for field in ("driver_hull_intersections", "contained_driver_vertices", "open_driver_hull_components"):
            if driver_result[field]:
                failures.append(f"{sample['key']}: {driver_result[field]} {field}")
        result = {**sample, **driver_result, "tail_vehicle_intersections": sum(parts.values()), "vehicle_parts": dict(parts),
                  "contained_tail_vertices": sum(contained.values()), "containing_vehicle_parts": dict(contained),
                  "closed_vehicle_components_near_tail": closed_count, "open_vehicle_components_near_tail": open_count,
                  "free_tail_body_intersections": len(free_hits), "minimum_sampled_vertex_gap_m": minimum_gap}
        results.append(result)
        print(json.dumps({"key": sample["key"], "vehicle_intersections": sum(parts.values()),
                          "contained_vertices": sum(contained.values()), "free_tail_body": len(free_hits),
                          "driver_hull_intersections": driver_result["driver_hull_intersections"],
                          "contained_driver_vertices": driver_result["contained_driver_vertices"],
                          "open_driver_hulls": driver_result["open_driver_hull_components"],
                          "parts": dict(parts), "vertex_gap_m": minimum_gap}), flush=True)
    report = {"status": "PASS" if not failures and results else "FAIL", "failures": failures,
              "method": "Blender triangle BVH overlap on current visible Godot vehicle surfaces and evaluated original skinned tail, plus three-direction parity for tail vertices inside closed components. Additionally every original skinned triangle, including anatomical transition faces, is checked against all actual visible exterior/seat/feedback hulls; open hulls fail. Split render vertices are welded geometrically to 1e-7 metres. Only the separate free-tail/body self-contact test excludes the anatomical TailBase attachment.",
              "limits": "Mechanical hand/grip and sole/pedal contacts use independent error gates. Other open artistic mechanical meshes have no asserted solid interior, but tail surface crossings are checked. A vehicle component entirely enclosed by an open skin patch without crossed surfaces is not a certified solid-volume test. Sampled vertex gap is not a conservative triangle-to-triangle clearance. Device performance and visible-animation review remain separate checks.",
              "full_original_skin_triangles": len(full_faces),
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
    arguments = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raise SystemExit(0 if run(arguments.samples, arguments.output) else 1)
