"""Derive bounded cockpit/footwell volumes from the original Godot skin capture.

Run with Blender 4.3.2, one thread. The input ZIP is the actual driver-capture
artifact, or its hash-indexed compact skin selection. Every operand retains
shared vertex indices. Current engine captures and visual acceptance remain
required after authoring; nine recorded poses do not cover every instant.
"""

import argparse
import hashlib
import itertools
import json
from pathlib import Path
import sys
import zipfile

import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_tail_passage import captured_transform

ROOT = Path(__file__).resolve().parents[3]
TAIL_SPEC = Path("assets/kart/production/tail_passage/r01_clearance.json")


def group_of(name):
    if name == "Head":
        return "head_clearance"
    if name.startswith(("Thigh.", "Shin.", "Foot.", "Toe.", "ToeTip.")):
        return "left_footwell" if name.endswith(".L") else "right_footwell"
    return "seat_and_controls"


def convex_operand(points, name, down_gap, side_gap):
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
        raise ValueError("Could not form a bounded measured cockpit operand")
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
        raise ValueError("Measured operand is not a closed positive-volume solid")
    bm.free()
    return {"id": name, "planes": [list(normal) + [limit] for normal, limit in zip(normals, bounds)],
            "vertices": output_vertices, "faces": faces, "side_gap_m": side_gap,
            "downward_gap_m": down_gap, "open_vertical_access": True,
            "measured_skin_minimum": points.min(axis=0).tolist(),
            "measured_skin_maximum": points.max(axis=0).tolist(),
            "protected_below_y_m": float(points[:, 1].min()) - down_gap}


def run(args):
    tail_raw = (args.source_root / TAIL_SPEC).read_bytes()
    tail_spec = json.loads(tail_raw)
    with zipfile.ZipFile(args.capture) as archive:
        capture_raw = archive.read("tail/captures.json")
        if hashlib.sha256(capture_raw).hexdigest() != tail_spec["capture_sha256"]:
            raise ValueError("Driver capture differs from the referenced actual source")
        capture = json.loads(capture_raw)
        if capture["status"] != "PASS" or capture["failures"]:
            raise ValueError("Driver acquisition did not pass")
        compact = ({row["key"]: row for row in json.loads(archive.read("skin_index.json"))}
                   if "skin_index.json" in archive.namelist() else None)
        topology = capture["topology"][0]
        groups = {name: set() for name in ("seat_and_controls", "head_clearance", "left_footwell", "right_footwell")}
        for face in topology["body_faces"]:
            touched = {group_of(topology["weights"][i]["dominant_bone"]) for i in face}
            for name in touched:
                groups[name].update(face)
        groups = {name: sorted(ids) for name, ids in groups.items()}
        platform_of = {sample["design"]: sample["platform"] for sample in capture["samples"]}
        samples = {sample["key"]: sample for sample in capture["samples"]}
        operands, sources, bindings, rest_frames = {}, [], {}, {}
        for design in ("comet", "glider", "turbo"):
            platform = platform_of[design]
            seated = samples[design + "_seated_lod1"]
            # The captured zero-motion shell is itself the actual rest frame.
            # This removes a second GLB-parser transform dependency while
            # retaining the capture's immutable source-asset identity.
            if any(float(value) != 0.0 for value in seated["sprung_motion"]):
                raise ValueError("The required measured rest pose is moving: " + design)
            rest_piece = next(piece for piece in seated["pieces"] if piece["node"].endswith("/LOD1"))
            rest = captured_transform(rest_piece["transform"])
            rest_frames[platform] = rest_piece["transform"]
            clouds = {name: [] for name in groups}
            for phase in capture["phases"]:
                key = "%s_%s_lod0" % (design, phase)
                skin_row = compact[key] if compact is not None else {"file": "tail/" + samples[key]["skin"]}
                raw = archive.read(skin_row["file"])
                digest = hashlib.sha256(raw).hexdigest()
                if "sha256" in skin_row and digest != skin_row["sha256"]:
                    raise ValueError("Captured skin checksum mismatch: " + key)
                count = int.from_bytes(raw[:4], "little")
                if len(raw) != 4 + count * 12 or count != topology["vertex_count"]:
                    raise ValueError("Captured skin topology mismatch")
                points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(-1, 3)
                if not np.isfinite(points).all():
                    raise ValueError("Nonfinite captured skin")
                pose = samples["%s_%s_lod1" % (design, phase)]
                piece = next(row for row in pose["pieces"] if row["node"].endswith("/LOD1"))
                inverse = (captured_transform(piece["transform"]) @ rest.inverted()).inverted()
                body_points = np.asarray([tuple(inverse @ Vector(point)) for point in points])
                for name, ids in groups.items():
                    clouds[name].append(body_points[ids])
                sources.append(key)
                bindings[key] = digest
            operands[platform] = [convex_operand(np.concatenate(cloud), name,
                0.008 if name == "seat_and_controls" else (0.006 if "footwell" in name else 0.025),
                0.025 if "footwell" not in name else 0.020) for name, cloud in clouds.items()]
    result = {**tail_spec, "revision": "driver_passage_r02", "source_samples": sources,
              "method": "Measured tail plus separate vertically open seat/control, head and footwell volumes, derived from all nine original-skin poses on three mechanical platforms. Indexed convex operands preserve source connectivity; lower supporting planes bound each cut.",
              "tail_spec_sha256": hashlib.sha256(tail_raw).hexdigest(),
              "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "source_archive_sha256": hashlib.file_digest(args.capture.open("rb"), "sha256").hexdigest(),
              "source_skin_sha256": bindings, "measured_rest_frames": rest_frames,
              "platform_of": platform_of, "platform_volumes": operands,
              "limits": "The recorded nine poses are bounded samples, not a certificate for every animation instant. Current engine skin, equipped parts, seat/pedal contact and visible silhouette require independent acceptance."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": "MEASURED_OPERANDS_AUTHORED", "platforms": list(operands),
                      "poses": len(sources), "output": str(args.output)}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, default=ROOT / "assets/kart/production/tail_passage/r02_driver_clearance.json")
    run(parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
