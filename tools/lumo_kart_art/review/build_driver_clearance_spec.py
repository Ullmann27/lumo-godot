"""Derive open cockpit/footwell operands from measured original Godot skin.

blender -b -t 1 --python-exit-code 1 --python build_driver_clearance_spec.py -- \
  --capture /path/selected_driver_skins.zip --source-root /path/project \
  --output /path/project/assets/kart/production/tail_passage/r02_driver_clearance.json

The body remains original. Each mechanical platform uses its own measured
sprung-body rest frame. Downward clearance is bounded so original seat/floor
material below the occupant is retained. New views and runtime checks remain
required; these nine sampled poses do not certify every animation instant.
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
from gltf_mesh_geometry import StaticGLB
from build_tail_passage import captured_transform, node_transforms

ROOT = Path(__file__).resolve().parents[3]
TAIL_SPEC = Path("assets/kart/production/tail_passage/r01_clearance.json")


def original_mesh_node(asset, name):
    for index, node in enumerate(asset.document["nodes"]):
        if node.get("name") == name and "mesh" in node:
            return index
    raise ValueError("Missing original production mesh " + name)


def group_of(name):
    if name == "Head":
        return "head_clearance"
    if name.startswith(("Thigh.", "Shin.", "Foot.", "Toe.", "ToeTip.")):
        return "left_footwell" if name.endswith(".L") else "right_footwell"
    return "seat_and_controls"


def convex_operand(points, name, down_gap, side_gap):
    # Vertical access removes the occluding cockpit roof above the driver.
    # The supporting lower planes still follow the measured occupant, so this
    # does not cut through the floor simply to hide an intersection.
    raised = points.copy()
    raised[:, 1] = max(2.2, float(points[:, 1].max()) + 0.30)
    cloud = np.concatenate((points, raised))
    directions = []
    limits = []
    for raw in itertools.product((-1, 0, 1), repeat=3):
        if raw == (0, 0, 0):
            continue
        direction = np.asarray(raw, dtype=float)
        direction /= np.linalg.norm(direction)
        margin = down_gap if raw == (0, -1, 0) else side_gap
        directions.append(direction)
        limits.append(float((cloud @ direction).max()) + margin)
    normals = np.asarray(directions)
    bounds = np.asarray(limits)
    vertices = {}
    for selected in itertools.combinations(range(len(normals)), 3):
        matrix = normals[list(selected)]
        if abs(np.linalg.det(matrix)) < 1e-9:
            continue
        point = np.linalg.solve(matrix, bounds[list(selected)])
        if np.all(normals @ point <= bounds + 2e-7):
            vertices.setdefault(tuple(round(float(v), 7) for v in point), point)
    if len(vertices) < 4:
        raise ValueError("Could not form a bounded measured cockpit operand")
    bm = bmesh.new()
    for point in sorted(vertices):
        bm.verts.new(point)
    bm.verts.ensure_lookup_table()
    hull = bmesh.ops.convex_hull(bm, input=list(bm.verts), use_existing_faces=False)
    # The interior construction vertices are not part of the delivered solid.
    unused = [value for value in hull.get("geom_interior", []) if isinstance(value, bmesh.types.BMVert)]
    if unused:
        bmesh.ops.delete(bm, geom=unused, context="VERTS")
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.verts.index_update()
    output_vertices = [list(vertex.co) for vertex in bm.verts]
    faces = [[vertex.index for vertex in face.verts] for face in bm.faces]
    if any(not edge.is_manifold for edge in bm.edges):
        raise ValueError("Measured operand is not a closed manifold")
    bm.free()
    return {"id": name, "planes": [list(n) + [limit] for n, limit in zip(normals, bounds)],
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
        compact = {row["key"]: row for row in json.loads(archive.read("skin_index.json"))}
        topology = capture["topology"][0]
        groups = {name: set() for name in ("seat_and_controls", "head_clearance", "left_footwell", "right_footwell")}
        for face in topology["body_faces"]:
            touched = {group_of(topology["weights"][i]["dominant_bone"]) for i in face}
            for name in touched:
                groups[name].update(face)
        groups = {name: sorted(ids) for name, ids in groups.items()}
        platform_of = {sample["design"]: sample["platform"] for sample in capture["samples"]}
        operands, sources = {}, []
        for design in ("comet", "glider", "turbo"):
            platform = platform_of[design]
            original_path = Path("assets/kart/production/fleet") / (design + ".glb")
            original = StaticGLB(args.source_root / original_path)
            if original.sha256 != capture["asset_sha256"]["res://" + original_path.as_posix()]:
                raise ValueError("Mechanical platform source changed: " + design)
            transforms = node_transforms(original.document)
            mesh_node = original_mesh_node(original, "LOD1")
            clouds = {name: [] for name in groups}
            for phase in capture["phases"]:
                key = "%s_%s_lod0" % (design, phase)
                skin_row = compact[key]
                raw = archive.read(skin_row["file"])
                if hashlib.sha256(raw).hexdigest() != skin_row["sha256"]:
                    raise ValueError("Captured skin checksum mismatch: " + key)
                count = int.from_bytes(raw[:4], "little")
                points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(-1, 3)
                if len(points) != count or count != topology["vertex_count"]:
                    raise ValueError("Captured skin topology mismatch")
                pose = next(row for row in capture["samples"] if row["key"] == "%s_%s_lod1" % (design, phase))
                piece = next(row for row in pose["pieces"] if row["node"].endswith("/LOD1"))
                body = captured_transform(piece["transform"]) @ transforms[mesh_node].inverted()
                inverse = body.inverted()
                rest = np.asarray([tuple(inverse @ Vector(point)) for point in points])
                for name, ids in groups.items():
                    clouds[name].append(rest[ids])
                sources.append(key)
            operands[platform] = [
                convex_operand(np.concatenate(cloud), name,
                               0.008 if name == "seat_and_controls" else (0.006 if "footwell" in name else 0.025),
                               0.025 if "footwell" not in name else 0.020)
                for name, cloud in clouds.items()]
    result = {**tail_spec, "revision": "driver_passage_r02", "source_samples": sources,
              "method": "The measured tail operand plus separate vertically open seat/control, head and left/right footwell operands derived from all nine actual source poses on each of three mechanical platforms. Side and lower reserves are explicit; material below each lower supporting plane is protected.",
              "tail_spec_sha256": hashlib.sha256(tail_raw).hexdigest(),
              "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "platform_of": platform_of, "platform_volumes": operands,
              "limits": "Offline measurements from the recorded source capture. Attachment transition faces omitted by that capture are not an independently sampled body surface. Current engine skin, seat/pedal contact, equipped parts, visual review and continuous animation remain acceptance gates."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": "MEASURED_OPERANDS_AUTHORED", "platforms": list(operands),
                      "poses": len(sources), "output": str(args.output)}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, default=ROOT / "assets/kart/production/tail_passage/r02_driver_clearance.json")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    run(args)

