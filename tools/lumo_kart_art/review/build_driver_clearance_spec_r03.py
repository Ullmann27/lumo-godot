"""Measure bounded driver passages from the complete, pinned current skin capture.

R02 is retained as a historical recipe. R03 measures all 24 designs and keeps
the complete legs in bounded footwells instead of cutting through the bonnet
above them. This produces a candidate specification, not a visual/BVH approval.
"""

import argparse
import hashlib
import itertools
import json
from pathlib import Path
import sys
import zipfile

import bpy
import bmesh
import numpy as np


ROOT = Path(__file__).resolve().parents[3]
BASE_SPEC = Path("assets/kart/production/tail_passage/r02_driver_clearance.json")
BASE_SHA256 = "d002c89c8a4cc542d09c8e704e04bbdf9e8f9074a7cb38f314cee6c5ed1c6613"
ARCHIVE_SHA256 = "0ed3239548d4d3673fc67c12ab2e8266c2694311947ad48957a0e81f0c3b19ec"
CAPTURE_SHA256 = "92a67f1df7eecf1699ad7fff0f20cd61e3f5b3275ffa996df3ef7f6ef9cc0975"
SOURCE_COMMIT = "30084654b195343b04e13c83da9e2666c7663c96"
PHASES = ("seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate")
GROUPS = ("tail_clearance", "seat_and_controls", "head_clearance", "left_footwell", "right_footwell")


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def frame(values):
    values = np.asarray(values, dtype=float)
    if values.shape != (12,) or not np.isfinite(values).all():
        raise ValueError("The measured sprung frame must contain twelve finite numbers")
    result = np.eye(4)
    result[:3, :3] = values[:9].reshape(3, 3).T
    result[:3, 3] = values[9:]
    basis = result[:3, :3]
    if (np.max(np.abs(basis.T @ basis - np.eye(3))) > 1e-5
            or abs(np.linalg.det(basis) - 1.0) > 1e-5):
        raise ValueError("The measured sprung frame must be rigid and right-handed")
    return result


def group_of(name):
    if name.startswith("Tail"):
        return "tail_clearance"
    if name == "Head":
        return "head_clearance"
    if name.startswith(("Thigh.", "Shin.", "Foot.", "Toe.", "ToeTip.")):
        return "left_footwell" if name.endswith(".L") else "right_footwell"
    return "seat_and_controls"


def convex_operand(points, name, down_gap, side_gap, open_vertical_access):
    points = np.asarray(points, dtype=float)
    if points.ndim != 2 or points.shape[1] != 3 or len(points) < 4 or not np.isfinite(points).all():
        raise ValueError("Invalid measured driver point cloud")
    cloud = points
    if open_vertical_access:
        raised = points.copy()
        raised[:, 1] = max(2.2, float(points[:, 1].max()) + 0.30)
        cloud = np.concatenate((points, raised))
    directions, limits = [], []
    for raw in itertools.product((-1, 0, 1), repeat=3):
        if raw == (0, 0, 0):
            continue
        direction = np.asarray(raw, dtype=float)
        direction /= np.linalg.norm(direction)
        margin = down_gap if raw == (0, -1, 0) else side_gap
        directions.append(direction)
        limits.append(float((cloud @ direction).max()) + margin)
    normals, bounds = np.asarray(directions), np.asarray(limits)
    vertices = {}
    for selected in itertools.combinations(range(len(normals)), 3):
        matrix = normals[list(selected)]
        if abs(np.linalg.det(matrix)) < 1e-9:
            continue
        point = np.linalg.solve(matrix, bounds[list(selected)])
        if np.all(normals @ point <= bounds + 2e-7):
            vertices.setdefault(tuple(round(float(value), 7) for value in point), point)
    if len(vertices) < 4:
        raise ValueError("Could not construct a bounded measured driver operand")
    bm = bmesh.new()
    for point in sorted(vertices):
        bm.verts.new(point)
    bm.verts.ensure_lookup_table()
    hull = bmesh.ops.convex_hull(bm, input=list(bm.verts), use_existing_faces=False)
    unused = [value for value in hull.get("geom_interior", []) if isinstance(value, bmesh.types.BMVert)]
    if unused:
        bmesh.ops.delete(bm, geom=unused, context="VERTS")
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.verts.index_update()
    output_vertices = [list(vertex.co) for vertex in bm.verts]
    faces = [[vertex.index for vertex in face.verts] for face in bm.faces]
    if any(not edge.is_manifold for edge in bm.edges) or bm.calc_volume(signed=True) <= 1e-9:
        bm.free()
        raise ValueError("The measured operand must be a closed positive-volume solid")
    bm.free()
    return {"id": name, "planes": [list(normal) + [limit] for normal, limit in zip(normals, bounds)],
            "vertices": output_vertices, "faces": faces, "side_gap_m": side_gap,
            "downward_gap_m": down_gap, "open_vertical_access": open_vertical_access,
            "measured_skin_minimum": points.min(axis=0).tolist(),
            "measured_skin_maximum": points.max(axis=0).tolist(),
            "protected_below_y_m": float(points[:, 1].min()) - down_gap}


def run(args):
    if bpy.app.version != (4, 3, 2):
        raise ValueError("This measured candidate recipe requires Blender 4.3.2")
    baseline_path = args.source_root / BASE_SPEC
    if digest(baseline_path) != BASE_SHA256 or digest(args.capture) != ARCHIVE_SHA256:
        raise ValueError("The original specification/archive differs from its reviewed pin")
    baseline = json.loads(baseline_path.read_text())
    with zipfile.ZipFile(args.capture) as archive:
        raw_capture = archive.read("tail/captures.json")
        if hashlib.sha256(raw_capture).hexdigest() != CAPTURE_SHA256:
            raise ValueError("The current capture is not the reviewed complete-skin acquisition")
        capture = json.loads(raw_capture)
        if capture["status"] != "PASS" or capture["failures"]:
            raise ValueError("The current original-skin acquisition did not pass")
        if set(capture["designs"]) != set(baseline["designs"]) or tuple(capture["phases"]) != PHASES:
            raise ValueError("The design/pose matrix changed")
        samples = {row["key"]: row for row in capture["samples"]}
        expected = {"%s_%s_lod%d" % (design, phase, level)
                    for design in baseline["designs"] for phase in PHASES for level in range(3)}
        if set(samples) != expected or len(capture["samples"]) != len(expected):
            raise ValueError("The complete 648-sample acquisition is required")
        for path, sha in baseline["asset_sha256"].items():
            if capture["asset_sha256"].get(path) != sha:
                raise ValueError("An original source asset changed: " + path)
        topology = capture["topology"][0]
        vertex_count = topology["vertex_count"]
        faces = topology["full_faces"]
        if vertex_count != 24027 or len(faces) != 34320 or len(topology["weights"]) != vertex_count:
            raise ValueError("The reviewed complete original-skin topology changed")
        groups = {name: set() for name in GROUPS}
        for face in faces:
            if len(face) != 3 or any(type(index) is not int or not 0 <= index < vertex_count for index in face):
                raise ValueError("Invalid complete-skin triangle")
            touched = {group_of(topology["weights"][index]["dominant_bone"]) for index in face}
            for name in touched:
                groups[name].update(face)
        covered = set().union(*groups.values())
        if covered != {index for face in faces for index in face} or any(not ids for ids in groups.values()):
            raise ValueError("Every original skin triangle must contribute to a measured space")
        groups = {name: sorted(ids) for name, ids in groups.items()}
        clouds = {platform: {name: [] for name in GROUPS} for platform in ("comet", "glider", "turbo")}
        source_hashes, cloud_keys, observations = {}, set(), []
        platform_of = {}
        for key in sorted(samples):
            row = samples[key]
            if Path(row["skin"]).name != row["skin"]:
                raise ValueError("Unexpected source skin member path")
            raw = archive.read("tail/" + row["skin"])
            if len(raw) != 4 + 12 * vertex_count or int.from_bytes(raw[:4], "little") != vertex_count:
                raise ValueError("Captured skin byte count differs from the complete topology")
            source_hashes[key] = hashlib.sha256(raw).hexdigest()
            transform = frame(row["sprung_transform"])
            if row["lod"] != 0:
                continue
            platform = row["platform"]
            if platform not in clouds or platform_of.setdefault(row["design"], platform) != platform:
                raise ValueError("Unknown or unstable mechanical platform")
            if row["phase"] == "seated" and row["design"] in baseline["meshy_transforms"]:
                piece = next(part for part in row["pieces"]
                             if part["node"].endswith("/MeshyLOD0_" + row["design"]))
                values = np.asarray(piece["transform"], dtype=float)
                original_fit = np.asarray(baseline["meshy_transforms"][row["design"]])
                if np.max(np.abs(values - original_fit)) > 3e-6:
                    raise ValueError("The current original Meshy fit changed")
            cloud_key = (platform, source_hashes[key], tuple(row["sprung_transform"]))
            observations.append({field: row[field] for field in
                ("key", "phase", "clip", "clip_seconds", "driver_airborne", "hit_amount", "landing_amount")})
            if cloud_key in cloud_keys:
                continue
            cloud_keys.add(cloud_key)
            points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(vertex_count, 3)
            if not np.isfinite(points).all():
                raise ValueError("Non-finite captured original skin")
            inverse = np.linalg.inv(transform)
            resting = points @ inverse[:3, :3].T + inverse[:3, 3]
            for name, ids in groups.items():
                clouds[platform][name].append(resting[ids])
    tail_points = np.concatenate([points for group in clouds.values() for points in group["tail_clearance"]])
    tail = convex_operand(tail_points, "tail_clearance", 0.055, 0.055, False)
    operands = {}
    for platform, groups in clouds.items():
        operands[platform] = []
        for name in GROUPS[1:]:
            feet = "footwell" in name
            operands[platform].append(convex_operand(np.concatenate(groups[name]), name,
                0.006 if feet else 0.008 if name == "seat_and_controls" else 0.025,
                0.020 if feet else 0.025, not feet))
    result = {**baseline, **{key: tail[key] for key in ("vertices", "faces", "planes")},
        "revision": "driver_passage_r03", "derived_from_r02_sha256": BASE_SHA256,
        "coordinate_system": "Godot sprung-body rest space; +Y up, forward -Z",
        "frame_contract": {"skin_points": "kart_local", "comparison_hulls": "sprung_body_local",
            "sample_transform_field": "sprung_transform", "transform_from": "sprung_body_local",
            "transform_to": "kart_local", "encoding": "basis_columns_xyz_then_origin_xyz",
            "comparison_operation": "inverse(sprung_transform) * skin_point", "rigid_tolerance": 1e-5},
        "method": "Complete current Original-Lumo skin from all 24 designs and nine poses, mapped through each measured sprung frame. Tail is bounded with 55 mm reserve. Seat/head have vertical access; both complete leg/foot spaces are bounded above by their measured supporting planes and 20 mm margin, preserving the bonnet above them.",
        "source_commit": SOURCE_COMMIT, "source_workflow_run": 46298958863,
        "source_artifact_id": 15326016228, "source_archive_sha256": ARCHIVE_SHA256,
        "capture_sha256": CAPTURE_SHA256, "source_skin_sha256": source_hashes,
        "source_code_sha256": capture["code_sha256"], "source_samples": sorted(source_hashes),
        "source_pose_observations": observations,
        "source_topology": {"vertices": vertex_count, "complete_triangles": len(faces),
            "full_skin_required": True, "unique_resting_pose_clouds": len(cloud_keys)},
        "platform_of": platform_of, "platform_volumes": operands,
        "generator_sha256": digest(__file__),
        "limits": "Measured candidate specification only. Exported closed topology, current complete-skin BVH, physical controls/support, all distance budgets and actual rendered surface quality remain independent acceptance gates."}
    result.pop("measured_rest_frames", None)
    result["historical_tail_spec_sha256"] = result.pop("tail_spec_sha256")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": "MEASURED_R03_CANDIDATE_SPEC", "source_samples": len(source_hashes),
        "unique_resting_pose_clouds": len(cloud_keys), "complete_skin_triangles": len(faces),
        "sha256": digest(args.output), "output": str(args.output)}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, required=True)
    run(parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
