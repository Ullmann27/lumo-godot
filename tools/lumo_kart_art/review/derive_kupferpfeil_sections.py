"""Derive a rounded sectional authoring operand from immutable original LUMO skins.

This creates a candidate input only. No product asset, driver pose or verifier is changed.
Run with ordinary Python and NumPy; no Blender or Godot process is started.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "karts"))
import component_seat_profile as profile

AUTHORING_BASE_COMMIT = "bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf"


def clip_polygon_z(vertices, limit, keep_greater):
    output = []
    for a, b in zip(vertices, vertices[1:] + vertices[:1]):
        da, db = float(a[2] - limit), float(b[2] - limit)
        inside_a = da >= 0.0 if keep_greater else da <= 0.0
        inside_b = db >= 0.0 if keep_greater else db <= 0.0
        if inside_a:
            output.append(a)
        if inside_a != inside_b:
            output.append(a + (b - a) * (da / (da - db)))
    return output


def slab_points(triangles, low, high):
    selected = triangles[(triangles[:, :, 2].min(1) <= high)
                         & (triangles[:, :, 2].max(1) >= low)]
    points = []
    for triangle in selected:
        clipped = clip_polygon_z(list(triangle), low, True)
        if clipped:
            clipped = clip_polygon_z(clipped, high, False)
        points.extend(clipped)
    if not points:
        raise ValueError("The requested tail slab contains no original triangle")
    return np.asarray(points, dtype=float)


def load_sources(capture_dir, spec_path):
    capture_raw = (capture_dir / "captures.json").read_bytes()
    spec_raw = spec_path.read_bytes()
    if hashlib.sha256(capture_raw).hexdigest() != profile.EXPECTED_CAPTURE_SHA256:
        raise ValueError("The complete, original render-array capture differs from its pin")
    if hashlib.sha256(spec_raw).hexdigest() != profile.EXPECTED_SPEC_SHA256:
        raise ValueError("The original R03 source skin pins differ")
    capture, spec = json.loads(capture_raw), json.loads(spec_raw)
    if capture["status"] != "PASS" or capture["failures"]:
        raise ValueError("The original acquisition did not pass")
    expected = {f"kupferpfeil_{phase}_lod{lod}" for phase in profile.PHASES for lod in range(3)}
    if (len(capture["samples"]) != 27
            or {row["key"] for row in capture["samples"]} != expected):
        raise ValueError("All 27 original pose/LOD observations are required")
    topology = capture["topology"][0]
    if topology["vertex_count"] != 24027 or len(topology["full_faces"]) != 34320:
        raise ValueError("The complete original skin topology changed")
    faces = np.asarray(topology["full_faces"])
    if faces.dtype.kind not in "iu" or faces.shape != (34320, 3) or faces.min() < 0 or faces.max() >= 24027:
        raise ValueError("Invalid original face indices")
    weights = topology["weights"]
    if len(weights) != 24027:
        raise ValueError("Original dominant-bone metadata is incomplete")
    # This is the R03 authoring classification. It does not filter the full BVH.
    tail_mask = np.asarray([any(weights[int(i)]["dominant_bone"].startswith("Tail")
                               for i in face) for face in faces])
    if not np.any(tail_mask):
        raise ValueError("No original tail triangles")
    clouds, hashes = [], {}
    for row in capture["samples"]:
        if row["lod"] != 0:
            continue
        name = row["skin"]
        if Path(name).name != name:
            raise ValueError("Unexpected skin member path")
        raw = (capture_dir / name).read_bytes()
        sha = hashlib.sha256(raw).hexdigest()
        if sha != spec["source_skin_sha256"][row["key"]]:
            raise ValueError("An actual original pose differs from R03: " + row["key"])
        if len(raw) != 4 + 12 * 24027 or int.from_bytes(raw[:4], "little") != 24027:
            raise ValueError("Truncated original skin")
        points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(24027, 3)
        transform = np.asarray(row["sprung_transform"], dtype=float)
        if transform.shape != (12,) or not np.isfinite(transform).all() or not np.isfinite(points).all():
            raise ValueError("Non-finite original skin or sprung frame")
        matrix = np.eye(4)
        matrix[:3, :3] = transform[:9].reshape(3, 3).T
        matrix[:3, 3] = transform[9:]
        if np.max(np.abs(matrix[:3, :3].T @ matrix[:3, :3] - np.eye(3))) > 1e-5:
            raise ValueError("The original sprung frame is not rigid")
        inverse = np.linalg.inv(matrix)
        resting = points @ inverse[:3, :3].T + inverse[:3, 3]
        clouds.append(resting[faces[tail_mask]])
        hashes[row["key"]] = sha
    if len(clouds) != 9:
        raise ValueError("All nine original poses are required")
    return np.concatenate(clouds), hashes, int(tail_mask.sum())


def derive(triangles, radial_steps=64, maximum_z_step=.025):
    if radial_steps < 16 or radial_steps % 4 or not 0 < maximum_z_step <= .025:
        raise ValueError("Invalid authoring resolution")
    radius = profile.TAIL_RESERVE
    low = float(triangles[:, :, 2].min()) - radius
    high = float(triangles[:, :, 2].max()) + radius
    count = math.ceil((high - low) / maximum_z_step)
    stations = np.linspace(low, high, count + 1)
    angles = np.arange(radial_steps) * math.tau / radial_steps
    normals = np.column_stack((np.cos(angles), np.sin(angles)))
    intervals, slabs = [], []
    for a, b in zip(stations, stations[1:]):
        points = slab_points(triangles, float(a) - radius, float(b) + radius)
        support = (points[:, :2] @ normals.T).max(axis=0) + radius
        intervals.append(support)
        slabs.append({"z_interval_m": [float(a), float(b)],
                      "expanded_source_z_interval_m": [float(a)-radius, float(b)+radius],
                      "clipped_point_count": len(points),
                      "projected_minimum_m": points[:, :2].min(0).tolist(),
                      "projected_maximum_m": points[:, :2].max(0).tolist()})
    sections = []
    for i, z in enumerate(stations):
        # Both endpoint polygons contain the entire expanded source slab.
        # Therefore their piecewise linear loft also contains that slab.
        support = np.maximum(intervals[max(0, i-1)], intervals[min(i, len(intervals)-1)])
        polygon = profile.section_polygon(support.tolist())
        sections.append({"z_m": float(z), "supports_m": support.tolist(),
                         "polygon_vertex_count": len(polygon)})
    return sections, slabs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture-dir", type=Path, required=True)
    parser.add_argument("--r03-spec", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    triangles, hashes, tail_face_count = load_sources(args.capture_dir, args.r03_spec)
    sections, slabs = derive(triangles)
    result = {"schema": profile.SCHEMA, "design": "kupferpfeil",
              "status": "AUTHORING_INPUT_ONLY_UNVERIFIED_MODEL",
              "production_registered": False,
              "coordinate_system": "Godot sprung-body rest space; +Y up, forward -Z",
              "tail_reserve_m": profile.TAIL_RESERVE,
              "method": "Original tail triangles clipped to each z slab expanded by 55 mm; 64 XY supports expanded by 55 mm. Adjacent-slab maxima at each station bound the complete piecewise linear interval. A conservative rounded authoring volume, not a BVH or visual acceptance.",
              "provenance": {"authoring_base_commit": AUTHORING_BASE_COMMIT,
                  "capture_source_base_commit": "e38f94dd00ae93eeb2323dd77e3e4c43d9d1d41e",
                  "capture_fix_commit": "2c35597d8c0bf4c85ac7f78e814c4922efdf1c7d",
                  "capture_evidence_commit": "4083bb8492bffca150d8fce1f66bbf36fdecb7b6",
                  "capture_source_kind": "base_with_explicitly_hashed_capture_overlays",
                  "capture_sha256": profile.EXPECTED_CAPTURE_SHA256,
                  "r03_spec_sha256": profile.EXPECTED_SPEC_SHA256,
                  "skin_sha256": hashes, "phases": list(profile.PHASES),
                  "original_complete_skin_triangles": 34320,
                  "authoring_tail_triangles_per_pose": tail_face_count,
                  "generator_sha256": profile.digest(__file__),
                  "component_module_sha256": profile.digest(profile.__file__)},
              "tail_sections": sections, "source_slabs": slabs,
              "remaining_gates": ["actual Blender export", "fresh Godot ResourceLoader import",
                  "unchanged complete-skin BVH for 27 observations", "actual seat support",
                  "material and LOD provenance", "original/candidate model render review",
                  "complete 24-design and dual-provider acceptance"]}
    vertices, faces = profile.tunnel_mesh(result)
    result["operand_geometry"] = {"vertices": len(vertices), "polygons": len(faces)}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": result["status"], "sections": len(sections),
                      "operand_vertices": len(vertices), "operand_polygons": len(faces),
                      "output_sha256": profile.digest(args.output),
                      "original_poses": len(hashes), "tail_triangles_per_pose": tail_face_count}))


if __name__ == "__main__":
    main()

