"""Independent planar area/overlap measurement of the frozen Comet candidate."""
from pathlib import Path
from itertools import combinations
import json
import sys
import time

import numpy as np

ROOT = Path("/workspace/scratch/017f2851f019/native-work")
sys.path.insert(0, str(ROOT / "tools/lumo_kart_art/review"))
from gltf_mesh_geometry import StaticGLB


def clip_halfplanes(polygon, halfplanes):
    """Intersect in source-face barycentric coordinates; never call the cutter."""
    polygon = np.asarray(polygon, dtype=float)
    for a, b, limit in halfplanes:
        signed = polygon @ [a, b] - limit
        if np.all(signed <= 0):
            continue
        if np.all(signed > 0):
            return np.empty((0, 2))
        output = []
        for index, vertex in enumerate(polygon):
            following = (index + 1) % len(polygon)
            first, second = signed[index], signed[following]
            if first <= 0:
                output.append(vertex)
            if (first < 0 < second) or (second < 0 < first):
                output.append(vertex + (polygon[following] - vertex) * first / (first - second))
        polygon = np.asarray(output)
        if len(polygon) < 3:
            return np.empty((0, 2))
    return polygon


def area(polygon):
    if len(polygon) < 3:
        return 0.0
    # Fan summation avoids cancellation between large shoelace terms.
    edges = polygon[1:] - polygon[0]
    return abs(float(np.sum(edges[:-1, 0] * edges[1:, 1] - edges[:-1, 1] * edges[1:, 0]))) * 0.5


def barycentric(source, points):
    a, b = source[1] - source[0], source[2] - source[0]
    dropped = np.abs(np.cross(a, b)).argmax()
    axes = [(dropped + 1) % 3, (dropped + 2) % 3]
    matrix = np.column_stack((a[axes], b[axes]))
    weights = np.linalg.solve(matrix, (points - source[0])[:, axes].T).T
    for corner in range(3):
        weights[np.all(points == source[corner], axis=1)] = [(0, 0), (1, 0), (0, 1)][corner]
    return weights


def intersection_area(first, second):
    constraints = []
    for start, finish in zip(second, np.roll(second, -1, axis=0)):
        axis = finish - start
        normal = np.array([axis[1], -axis[0]])
        constraints.append([*normal, normal @ start])
    return area(clip_halfplanes(first, constraints))


def main():
    started = time.monotonic()
    source = StaticGLB(ROOT / "assets/kart/production/meshy/comet.glb")
    candidate = StaticGLB("/tmp/lumo-driver-clearance/r03-rim-comet-v2/assets/kart/production/driver_clearance/meshy/comet.glb")
    assert candidate.sha256 == "6a98871de941ea9002afe6473b98b314aafc0b0b492c12a3c54cb3d3398c468e"
    spec = json.loads(Path("/tmp/lumo-driver-clearance/r03_driver_clearance.json").read_text())
    transform = np.asarray(spec["meshy_transforms"]["comet"])
    basis, offset = transform[:9].reshape(3, 3).T, transform[9:]
    volumes = [np.asarray(spec["planes"])] + [np.asarray(row["planes"]) for row in spec["platform_volumes"]["comet"]]
    source_part = source.document["meshes"][0]["primitives"][0]
    source_points = source.array(source_part["attributes"]["POSITION"]).astype(float)
    source_faces = source.array(source_part["indices"]).reshape(-1, 3).astype(int)
    local_triangles = source_points[source_faces]
    triangles = local_triangles @ basis.T + offset
    source_area = np.linalg.norm(np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]), axis=1) * 0.5
    groups = {}
    actual = np.zeros(len(triangles))
    for part in candidate.document["meshes"][0]["primitives"]:
        meta = part["extras"]["lumo_surface_clearance"]
        if meta["role"] != "source_exterior":
            continue
        assert meta["source_primitive"] == 0
        points = candidate.array(part["attributes"]["POSITION"]).astype(float)
        faces = candidate.array(part["indices"]).reshape(-1, 3).astype(int)
        world = points @ basis.T + offset
        areas = np.linalg.norm(np.cross(world[faces[:, 1]] - world[faces[:, 0]], world[faces[:, 2]] - world[faces[:, 0]]), axis=1) * 0.5
        for index, reference in enumerate(meta["source_triangles"]):
            actual[reference] += areas[index]
            groups.setdefault(reference, []).append(points[faces[index]])
    full_inside = np.zeros(len(triangles), dtype=bool)
    relevant = []
    for planes in volumes:
        signed = triangles @ planes[:, :3].T - planes[:, 3]
        relevant.append(~np.any(np.all(signed >= 0, axis=1), axis=1))
        full_inside |= np.all(signed <= 0, axis=(1, 2))
    relevant = np.stack(relevant, axis=1)
    expected = source_area.copy()
    expected[full_inside] = 0.0
    clipped = 0
    maximum_pair_overlap = 0.0
    total_pair_overlap = 0.0
    for index in np.flatnonzero(np.any(relevant, axis=1) & ~full_inside):
        tri = triangles[index]
        selected = np.flatnonzero(relevant[index])
        constraints = {}
        for volume_index in selected:
            planes = volumes[volume_index]
            constraints[volume_index] = np.column_stack(((tri[1] - tri[0]) @ planes[:, :3].T,
                (tri[2] - tri[0]) @ planes[:, :3].T, planes[:, 3] - tri[0] @ planes[:, :3].T))
        # Inclusion/exclusion of intersections independently measures the union.
        union_area = 0.0
        for amount in range(1, len(selected) + 1):
            for subset in combinations(selected, amount):
                boundaries = np.concatenate([constraints[value] for value in subset])
                clipped_polygon = clip_halfplanes([[0, 0], [1, 0], [0, 1]], boundaries)
                union_area += (1 if amount % 2 else -1) * area(clipped_polygon)
        expected[index] = max(0.0, 1.0 - 2.0 * union_area) * source_area[index]
        clipped += 1
    for index, output_faces in groups.items():
        if len(output_faces) < 2:
            continue
        coordinates = [barycentric(local_triangles[index], face) for face in output_faces]
        for first, second in combinations(coordinates, 2):
            overlap = intersection_area(first, second) * 2.0 * source_area[index]
            maximum_pair_overlap = max(maximum_pair_overlap, overlap)
            total_pair_overlap += overlap
    delta = actual - expected
    missing = np.flatnonzero((expected > 1e-12) & (actual == 0))
    result = {"candidate_sha256": candidate.sha256, "original_sha256": source.sha256,
        "source_triangles": len(triangles), "fully_removed_source_triangles": int(full_inside.sum()),
        "partially_intersected_source_triangles": clipped, "original_area_m2": float(source_area.sum()),
        "expected_preserved_original_area_m2": float(expected.sum()), "exported_original_area_m2": float(actual.sum()),
        "sum_signed_area_error_m2": float(delta.sum()), "sum_absolute_area_error_m2": float(np.abs(delta).sum()),
        "maximum_per_source_area_error_m2": float(np.abs(delta).max()), "largest_error_source_triangle": int(np.abs(delta).argmax()),
        "missing_positive_area_original_triangles": missing.tolist(),
        "maximum_pair_overlap_m2": maximum_pair_overlap, "total_pair_overlap_m2": total_pair_overlap,
        "seconds": round(time.monotonic() - started, 3), "method": "source-face planar intersection inclusion/exclusion; pairwise output intersection"}
    Path("/workspace/scratch/017f2851f019/host-surface-review/comet-v2-independent-area-proof.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
