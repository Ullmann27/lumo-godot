#!/usr/bin/env python3
"""Author a closed, continuous seat cushion below nine immutable LUMO poses.

No Boolean subtraction, driver mutation, runtime activation or QA threshold
change. The conservative triangle bounds are authoring proofs only; canonical
BVH, actual ResourceLoader capture and model review are still required.
"""
from __future__ import annotations
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np

CAPTURE_SHA = "955fbe1687a05b5e091f7355bf39ab1829acfbfa68364b29226a459fa4dc1aa7"
SPEC_SHA = "1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00"
PHASES = ("seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate")
BODY_RESERVE = 0.008
BODY_SIDE_RESERVE = 0.025
TAIL_RESERVE = 0.055
ROUNDING_ALLOWANCE = 0.0001
CONTACT_ERROR_LIMIT = 0.012


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def sources(capture_dir, spec_path):
    raw = (capture_dir / "captures.json").read_bytes()
    spec_raw = spec_path.read_bytes()
    if sha(raw) != CAPTURE_SHA or sha(spec_raw) != SPEC_SHA:
        raise ValueError("Original full-skin capture or R03 pin changed")
    doc, spec = json.loads(raw), json.loads(spec_raw)
    if doc["status"] != "PASS" or doc["failures"] or len(doc["samples"]) != 27:
        raise ValueError("Original acquisition coverage is incomplete")
    seat_region = next(v for v in spec["platform_volumes"]["comet"] if v["id"] == "seat_and_controls")
    if seat_region["side_gap_m"] != BODY_SIDE_RESERVE or seat_region["downward_gap_m"] != BODY_RESERVE or spec["minimum_support_offset_m"] != TAIL_RESERVE:
        raise ValueError("Original measured authoring reserves differ")
    if doc["seat_sha256"] != "0be5254fbaab1909bfd2f9a69367d883ccf10b61fed9fbce29c7e370c4712498":
        raise ValueError("Original contact-constant source binding differs")
    topology = doc["topology"][0]
    if topology["vertex_count"] != 24027 or len(topology["full_faces"]) != 34320:
        raise ValueError("Complete original topology differs")
    faces = np.asarray(topology["full_faces"], dtype=np.int32)
    weights = topology["weights"]
    if len(weights) != 24027 or faces.min() < 0 or faces.max() >= 24027:
        raise ValueError("Original topology metadata differs")
    tail_faces = np.asarray([any(weights[int(i)]["dominant_bone"].startswith("Tail") for i in face) for face in faces])
    if not tail_faces.any():
        raise ValueError("Original tail transition faces absent")
    clouds, pins, airborne = [], {}, {}
    for phase in PHASES:
        matches = [r for r in doc["samples"] if r["phase"] == phase and r["lod"] == 0]
        if len(matches) != 1:
            raise ValueError("Missing or duplicate source phase")
        row = matches[0]
        if Path(row["skin"]).name != row["skin"]:
            raise ValueError("Unsafe source member name")
        skin = (capture_dir / row["skin"]).read_bytes()
        if sha(skin) != spec["source_skin_sha256"][row["key"]]:
            raise ValueError("Actual source skin changed: " + row["key"])
        if len(skin) != 4 + 12 * 24027 or int.from_bytes(skin[:4], "little") != 24027:
            raise ValueError("Truncated full source skin")
        points = np.frombuffer(skin, dtype="<f4", offset=4).reshape(24027, 3)
        transform = np.asarray(row["sprung_transform"], dtype=float)
        basis = transform[:9].reshape(3, 3).T
        if transform.shape != (12,) or not np.isfinite(points).all() or np.max(np.abs(basis.T @ basis - np.eye(3))) > 1e-5:
            raise ValueError("Invalid source coordinates")
        inverse = np.linalg.inv(basis)
        resting = (points - transform[9:]) @ inverse.T
        clouds.append(resting)
        pins[row["key"]] = sha(skin)
        airborne[phase] = row["driver_airborne"]
    return np.asarray(clouds), faces, tail_faces, weights, pins, airborne


def polar_top(level):
    if level not in (0, 1, 2):
        raise ValueError("Unknown candidate distance level")
    center_z, radius_x, radius_z = 0.065, 0.30, 0.18
    rings = list(range(1, 13)) if level == 0 else ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12] if level == 1 else [2, 3, 4, 5, 6, 7, 8, 9, 12])
    def angles(ring):
        step = (1, 2, 4)[level]
        selected = set(range(0, 96, step))
        if 3 <= ring <= 9:
            # Keep complete local stars around the two observed thigh supports.
            selected.update(i % 96 for origin in (0, 48) for i in range(origin - 8, origin + 9))
        return sorted(selected)
    vertices = [(0.0, 0.318, center_z)]
    loops = []
    for ring in rings:
        r = ring / 12.0
        loop = []
        for index in angles(ring):
            angle = math.tau * index / 96.0
            x, z = radius_x * r * math.cos(angle), center_z + radius_z * r * math.sin(angle)
            y = 0.318 - 0.018 * r ** 6 - 0.005 * ((z - center_z) / radius_z) ** 2
            loop.append((index, len(vertices)))
            vertices.append((x, y, z))
        loops.append(loop)
    faces = []
    for i, (_, index) in enumerate(loops[0]):
        faces.append((0, loops[0][(i+1) % len(loops[0])][1], index))
    for inner, outer in zip(loops, loops[1:]):
        i = j = 0
        while i < len(inner) or j < len(outer):
            ai = inner[i % len(inner)][1]
            bj = outer[j % len(outer)][1]
            na = inner[(i+1) % len(inner)][0] + (96 if i+1 >= len(inner) else 0) if i < len(inner) else math.inf
            nb = outer[(j+1) % len(outer)][0] + (96 if j+1 >= len(outer) else 0) if j < len(outer) else math.inf
            an = inner[(i+1) % len(inner)][1]
            bn = outer[(j+1) % len(outer)][1]
            if na == nb:
                faces.extend(((ai, an, bn), (ai, bn, bj)))
                i += 1; j += 1
            elif na < nb:
                faces.append((ai, an, bj)); i += 1
            else:
                faces.append((ai, bn, bj)); j += 1
    return np.asarray(vertices, dtype=float), np.asarray(faces, dtype=np.int32), [i for _, i in loops[-1]]


def bounds(all_triangles, tail_triangles):
    return [(all_triangles.min(axis=1), all_triangles.max(axis=1), BODY_SIDE_RESERVE, BODY_RESERVE, "complete_original_skin", all_triangles),
            (tail_triangles.min(axis=1), tail_triangles.max(axis=1), TAIL_RESERVE, TAIL_RESERVE, "all_R03_tail_transition_triangles", tail_triangles)]


def projected_offset_polygon(points, radius):
    # Projection of the unchanged axis/diagonal R03 side-support planes.
    bevel = radius * (math.sqrt(2.0) - 1.0)
    offsets = [(radius, bevel), (bevel, radius), (-bevel, radius), (-radius, bevel),
               (-radius, -bevel), (-bevel, -radius), (bevel, -radius), (radius, -bevel)]
    candidates = sorted({(float(point[0] + dx), float(point[2] + dz)) for point in points for dx, dz in offsets})
    def cross(a, b, c):
        return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
    lower, upper = [], []
    for point in candidates:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], point) <= 0:
            lower.pop()
        lower.append(point)
    for point in reversed(candidates):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], point) <= 0:
            upper.pop()
        upper.append(point)
    return lower[:-1] + upper[:-1]


def clip_projected(polygon, start, end):
    result = []
    dx, dz = end[0]-start[0], end[1]-start[1]
    for a, b in zip(polygon, polygon[1:] + polygon[:1]):
        da = dx*(float(a[2])-start[1])-dz*(float(a[0])-start[0])
        db = dx*(float(b[2])-start[1])-dz*(float(b[0])-start[0])
        ia, ib = da >= 0.0, db >= 0.0
        if ia:
            result.append(a)
        if ia != ib:
            result.append(a + (b-a)*(da/(da-db)))
    return result


def face_ceiling(points, group_bounds):
    lo, hi = points.min(axis=0), points.max(axis=0)
    limit = math.inf
    reason = None
    for lower, upper, radius, downward_reserve, label, triangles in group_bounds:
        intersects = ((lower[:, 0] <= hi[0] + radius) & (upper[:, 0] >= lo[0] - radius) &
                      (lower[:, 2] <= hi[2] + radius) & (upper[:, 2] >= lo[2] - radius))
        candidates = np.flatnonzero(intersects)
        candidates = candidates[np.argsort(lower[candidates, 1], kind="stable")]
        footprint = projected_offset_polygon(points, radius)
        minimum = math.inf
        for index in candidates:
            # A later triangle cannot improve an already attained minimum.
            if lower[index, 1] >= minimum:
                break
            polygon = list(triangles[index])
            for start, end in zip(footprint, footprint[1:] + footprint[:1]):
                polygon = clip_projected(polygon, start, end)
                if not polygon:
                    break
            if polygon:
                minimum = min(minimum, min(float(point[1]) for point in polygon))
        value = minimum - downward_reserve - ROUNDING_ALLOWANCE
        if value < limit:
            limit, reason = value, label
    return limit, reason


def cushion(level, group_bounds):
    vertices, top, outer = polar_top(level)
    segments = len(outer)
    ceilings = np.full(len(vertices), math.inf)
    limiters = {}
    for face in top:
        limit, reason = face_ceiling(vertices[face], group_bounds)
        ceilings[face] = np.minimum(ceilings[face], limit)
        limiters[reason] = limiters.get(reason, 0) + 1
    vertices[:, 1] = np.minimum(vertices[:, 1], ceilings)
    # Low, closed underside; a deep channel remains padded rather than a hole.
    bottom_y = 0.201
    if float(vertices[:, 1].min()) - bottom_y < 0.018:
        raise ValueError("The actual full-skin envelope leaves insufficient cushion thickness")
    bottom_start = len(vertices)
    bottom = vertices[outer].copy()
    bottom[:, 1] = bottom_y
    vertices = np.concatenate((vertices, bottom, np.asarray([[0.0, bottom_y, 0.065]])))
    bottom_center = len(vertices) - 1
    faces = list(map(tuple, top.tolist()))
    materials = ["WovenSeatUpholstery"] * len(faces)
    for index in range(segments):
        nxt = (index + 1) % segments
        a, b = outer[index], outer[nxt]
        c, d = bottom_start + index, bottom_start + nxt
        faces.extend(((a, b, d), (a, d, c), (bottom_center, c, d)))
        materials.extend(("GraphiteComposite",) * 3)
    faces = np.asarray(faces, dtype=np.int32)
    # Actual serialized authoring coordinates are Float32, not ideal doubles.
    vertices = vertices.astype("<f4").astype(float)
    minimum_clearance_to_bound = math.inf
    for face in faces:
        ceiling, _ = face_ceiling(vertices[face], group_bounds)
        difference = ceiling - float(vertices[face, 1].max())
        if difference < -1e-7:
            raise ValueError("Float32 authored face exceeds the conservative source envelope")
        minimum_clearance_to_bound = min(minimum_clearance_to_bound, difference)
    edge_counts = {}
    for face in faces:
        for a, b in zip(face, np.roll(face, -1)):
            edge = tuple(sorted((int(a), int(b))))
            edge_counts[edge] = edge_counts.get(edge, 0) + 1
    if any(v != 2 for v in edge_counts.values()):
        raise ValueError("Authored cushion is not a closed indexed surface")
    cross = np.cross(vertices[faces[:, 1]] - vertices[faces[:, 0]], vertices[faces[:, 2]] - vertices[faces[:, 0]])
    if np.any(np.einsum("ij,ij->i", cross, cross) <= 0):
        raise ValueError("Degenerate authored triangle")
    normals = np.zeros_like(vertices)
    for corner in range(3):
        np.add.at(normals, faces[:, corner], cross)
    lengths = np.linalg.norm(normals, axis=1)
    if np.any(lengths <= 0):
        raise ValueError("Invalid authored vertex normal")
    normals /= lengths[:, None]
    uv = np.column_stack((vertices[:, 0] / 0.60 + 0.5, (vertices[:, 2] + 0.115) / 0.36))
    return {"vertices": vertices.tolist(), "faces": faces.tolist(), "normals": normals.tolist(), "uv": uv.tolist(),
            "materials": materials, "top_face_count": len(top), "lower_surface_y": bottom_y,
            "top_height_min": float(vertices[:bottom_start, 1].min()), "top_height_max": float(vertices[:bottom_start, 1].max()),
            "conservative_bound_slack_min": minimum_clearance_to_bound, "triangle_count": len(faces),
            "source_bound_limiter_counts": limiters, "closed_indexed_surface": True}


def contact_observations(mesh, clouds, weights, airborne):
    # Explicit anatomical proposal: real low Root/Thigh vertices, no high Pelvis
    # weight assumption. This is an observation subset, never a full-BVH filter.
    labels = np.asarray([r["dominant_bone"] for r in weights])
    vertices, faces = np.asarray(mesh["vertices"]), np.asarray(mesh["faces"][:mesh["top_face_count"]])
    triangles = vertices[faces]
    p0, u, v = triangles[:, 0], triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
    determinant = u[:, 0] * v[:, 2] - u[:, 2] * v[:, 0]
    if np.any(determinant == 0):
        raise ValueError("Seat top cannot be sampled vertically")
    observations = []
    for phase, skin in zip(PHASES, clouds):
        selected = (np.isin(labels, ["Root", "Thigh.L", "Thigh.R"]) &
                    (skin[:, 1] <= 0.42) & (skin[:, 2] >= -0.10) & (skin[:, 2] <= 0.22))
        rows = []
        for index in np.flatnonzero(selected):
            point = skin[index]
            w = point - p0
            a = (w[:, 0] * v[:, 2] - w[:, 2] * v[:, 0]) / determinant
            b = (u[:, 0] * w[:, 2] - u[:, 2] * w[:, 0]) / determinant
            inside = (a >= -1e-10) & (b >= -1e-10) & (a + b <= 1 + 1e-10)
            if not inside.any():
                continue
            height = p0[inside, 1] + a[inside] * u[inside, 1] + b[inside] * v[inside, 1]
            support = float(height.max())
            gap = float(point[1] - support)
            rows.append({"source_vertex": int(index), "dominant_bone": str(labels[index]), "x_m": float(point[0]),
                         "gap_m": gap, "error_from_existing_8mm_target_m": abs(gap - BODY_RESERVE)})
        gaps = [r["gap_m"] for r in rows]
        near = [r for r in rows if r["error_from_existing_8mm_target_m"] < CONTACT_ERROR_LIMIT]
        observations.append({"phase": phase, "driver_airborne": airborne[phase], "sampled_points": len(rows),
                             "minimum_gap_m": min(gaps) if gaps else None, "maximum_gap_m": max(gaps) if gaps else None,
                             "points_within_existing_12mm_error": len(near),
                             "left_near_points": sum(r["x_m"] < 0 for r in near), "right_near_points": sum(r["x_m"] >= 0 for r in near),
                             "samples": rows})
    return observations


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--captures", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists() or args.output.is_symlink():
        raise ValueError("Authoring output must be fresh")
    clouds, faces, tails, weights, pins, airborne = sources(args.captures, args.spec)
    all_triangles = clouds[:, faces, :].reshape(-1, 3, 3)
    tail_triangles = clouds[:, faces[tails], :].reshape(-1, 3, 3)
    group_bounds = bounds(all_triangles, tail_triangles)
    lods = {str(i): cushion(i, group_bounds) for i in range(3)}
    contact = {level: contact_observations(mesh, clouds, weights, airborne) for level, mesh in lods.items()}
    result = {"status": "CLOSED_CUSHION_AUTHORING_DRAFT_NO_MODEL_ACCEPTANCE",
              "source_capture_sha256": CAPTURE_SHA, "source_spec_sha256": SPEC_SHA, "source_skin_sha256": pins,
              "script_sha256": sha(Path(__file__).read_bytes()), "full_original_triangles_per_pose": len(faces),
              "source_poses": list(PHASES), "body_downward_reserve_m": BODY_RESERVE, "body_side_reserve_m": BODY_SIDE_RESERVE, "tail_reserve_m": TAIL_RESERVE,
              "rounding_allowance_m": ROUNDING_ALLOWANCE,
              "proof": "Each actual candidate triangle stays below the minimum Y of every original source triangle clipped to the Minkowski sum of its exact projected triangle and the original R03 octagonal side-support projection. Body XZ bounds use the original 25-mm side reserve and 8-mm downward reserve; tail uses 55 mm in both. Disjoint footprints are separated laterally; overlapping footprints are separated vertically by their respective unchanged reserve. No original source triangle is omitted.",
              "lods": lods, "contact_observations": contact,
              "contact_status": "DRAFT_ANATOMICAL_SUBSET_MEASURED_AGAINST_ACTUAL_GENERATED_TOP_TRIANGLES; runtime and independent anatomical review still required",
              "backrest_or_engine_cover_repaired": False, "canonical_bvh_executed": False,
              "godot_import_executed": False, "production_registered": False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as output:json.dump(result, output, indent=2);output.write("\n")
    print(json.dumps({"output": str(args.output), "lods": {k: {n: v[n] for n in ["triangle_count", "top_height_min", "top_height_max", "closed_indexed_surface"]} for k, v in lods.items()},
                      "contact": {level: [{k: v for k, v in row.items() if k != "samples"} for row in rows] for level, rows in contact.items()}}))


if __name__ == "__main__":
    main()

