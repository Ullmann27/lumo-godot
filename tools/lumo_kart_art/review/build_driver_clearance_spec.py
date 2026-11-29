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


def current_pose_operands(directory, root):
    """Use the current corrected shoes and controls, with the actual sprung frame."""
    index_path = directory / "captures.json"
    capture_raw = index_path.read_bytes()
    capture = json.loads(capture_raw)
    phases = ["seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate"]
    designs = ["comet", "glider", "turbo"]
    if capture.get("status") != "PASS" or capture.get("failures") \
            or capture.get("phases") != phases or capture.get("designs") != designs \
            or capture.get("lods") != [1] or len(capture.get("samples", [])) != 27:
        raise ValueError("Current corrected driver donor matrix is incomplete")
    if not str(capture.get("engine", "")).startswith("4.6.3") \
            or capture.get("vehicle_geometry_contract") != "unsnapped_gpu_triangles_v1":
        raise ValueError("Current donor was not captured by the pinned visible-surface path")
    code = capture.get("code_sha256", {})
    required = ("scripts/games/kart_production_lumo_seat.gd",
                "scripts/games/kart_lumo_sole_skin.gd",
                "scripts/games/kart_lumo_control_fit.gd",
                "scripts/games/kart_lumo_tail_motion.gd",
                "scripts/games/kart_driver_cockpit.gd",
                "scripts/games/kart_visible_geometry.gd",
                "scripts/characters/lumo/lumo_kart_animation_adapter.gd",
                "scripts/tests/kart_tail_fleet_capture.gd")
    for relative in required:
        if code.get("res://" + relative) != hashlib.sha256((root / relative).read_bytes()).hexdigest():
            raise ValueError("Current donor code is not the actual authoring checkout: " + relative)
    topology = capture["topology"][0]
    groups = {name: set() for name in ("seat_and_controls", "head_clearance", "left_footwell", "right_footwell")}
    for face in topology["body_faces"] + topology.get("attachment_faces", []):
        touched = {group_of(topology["weights"][index]["dominant_bone"]) for index in face}
        for name in touched:
            groups[name].update(face)
    groups = {name: sorted(indices) for name, indices in groups.items()}
    if any(not indices for indices in groups.values()):
        raise ValueError("Current donor has an empty physical body region")
    sample_index = {sample["key"]: sample for sample in capture["samples"]}
    if len(sample_index) != 27:
        raise ValueError("Duplicate current donor pose")
    operands, records = {}, []
    for design in designs:
        relative = Path("assets/kart/production/fleet") / (design + ".glb")
        original = StaticGLB(root / relative)
        if capture["asset_sha256"].get("res://" + relative.as_posix()) != original.sha256:
            raise ValueError("Current donor mechanical hull source differs: " + design)
        node = original_mesh_node(original, "LOD1")
        source_frame = node_transforms(original.document)[node]
        clouds = {name: [] for name in groups}
        for phase in phases:
            key = "%s_%s_lod1" % (design, phase)
            pose = sample_index[key]
            if pose["platform"] != design:
                raise ValueError("Current donor platform differs from the mechanical source")
            pieces = [piece for piece in pose["pieces"]
                      if piece["node"].endswith("/LOD1") and "/Shell_" in piece["node"]]
            if len(pieces) != 1:
                raise ValueError("Current donor has no unambiguous original mechanical LOD1 frame")
            body = captured_transform(pieces[0]["transform"]) @ source_frame.inverted()
            inverse = body.inverted()
            skin_path = directory / pose["skin"]
            if skin_path.parent.resolve() != directory.resolve():
                raise ValueError("Current skin path escapes its measured donor directory")
            raw = skin_path.read_bytes()
            count = int.from_bytes(raw[:4], "little")
            if len(raw) != 4 + count * 12 or count != topology["vertex_count"]:
                raise ValueError("Current corrected donor skin has different topology")
            points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(-1, 3)
            if not np.isfinite(points).all():
                raise ValueError("Current corrected donor skin is not finite")
            rest = np.asarray([tuple(inverse @ Vector(point)) for point in points])
            for name, indices in groups.items():
                clouds[name].append(rest[indices])
            records.append({"key": key, "skin_sha256": hashlib.sha256(raw).hexdigest(),
                            "skin_bytes": len(raw), "mechanical_source_sha256": original.sha256})
        operands[design] = [
            convex_operand(np.concatenate(cloud), name,
                           0.008 if name == "seat_and_controls" else (0.006 if "footwell" in name else 0.025),
                           0.025 if "footwell" not in name else 0.020)
            for name, cloud in clouds.items()]
    provenance = {"capture_sha256": hashlib.sha256(capture_raw).hexdigest(),
                  "engine": capture["engine"], "vehicle_geometry_contract": capture["vehicle_geometry_contract"],
                  "source_code_sha256": code, "source_samples": records,
                  "scope": "Current original skin with kart-only heel weight correction and real control endpoints; nine poses on all three mechanical platforms before hull authoring. No geometric acceptance is inferred from acquisition."}
    return operands, provenance



def operand_union_envelope(previous, current):
    """Keep both measured occupants inside one bounded directional envelope."""
    if previous["id"] != current["id"] or len(previous["planes"]) != len(current["planes"]):
        raise ValueError("Different physical operand families cannot be combined")
    normals = np.asarray([plane[:3] for plane in previous["planes"]])
    other_normals = np.asarray([plane[:3] for plane in current["planes"]])
    if not np.array_equal(normals, other_normals):
        raise ValueError("Measured operand normal bases differ")
    bounds = np.maximum([plane[3] for plane in previous["planes"]],
                        [plane[3] for plane in current["planes"]])
    vertices = {}
    for selected in itertools.combinations(range(len(normals)), 3):
        matrix = normals[list(selected)]
        if abs(np.linalg.det(matrix)) < 1e-9:
            continue
        point = np.linalg.solve(matrix, bounds[list(selected)])
        if np.all(normals @ point <= bounds + 2e-7):
            vertices.setdefault(tuple(round(float(value), 7) for value in point), point)
    if len(vertices) < 4:
        raise ValueError("Combined original/current driver operand is empty")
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
    points = [list(vertex.co) for vertex in bm.verts]
    faces = [[vertex.index for vertex in face.verts] for face in bm.faces]
    if any(not edge.is_manifold for edge in bm.edges):
        raise ValueError("Combined measured driver operand is not closed")
    bm.free()
    return {**previous, "planes": [list(n) + [float(limit)] for n, limit in zip(normals, bounds)],
            "vertices": points, "faces": faces,
            "measured_skin_minimum": np.minimum(previous["measured_skin_minimum"],
                                                current["measured_skin_minimum"]).tolist(),
            "measured_skin_maximum": np.maximum(previous["measured_skin_maximum"],
                                                current["measured_skin_maximum"]).tolist(),
            "protected_below_y_m": min(previous["protected_below_y_m"], current["protected_below_y_m"]),
            "source": "historical_original_and_current_corrected_skin"}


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
    if args.current_capture is not None:
        current_operands, current_provenance = current_pose_operands(args.current_capture, args.source_root)
        result["historical_body_operand_source_samples"] = result["source_samples"]
        result["platform_volumes"] = {
            platform: [operand_union_envelope(old, new) for old, new in zip(operands[platform], current_operands[platform])]
            for platform in operands}
        result["current_body_provenance"] = current_provenance
        result["revision"] = "driver_passage_r03_current_controls"
        result["body_operand_source"] = "historical_original_and_current_corrected_engine_skin"
        result["method"] = ("The original measured tail passage is retained. Body/control/head/footwell "
                            "spaces retain the original measured envelope and include the current real corrected skin "
                            "of all nine poses on all three mechanical platforms, including attachment faces. Downward reserves remain "
                            "8 mm at the seat and 6 mm under the feet; original material below these planes is retained.")
        result["limits"] = ("The named current acquisition is separate from final geometry acceptance. "
                            "The independent historical source check and current final engine checks must "
                            "both pass; visible seat/pedal support, all LODs, equipment and continuous animation remain required.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"status": "MEASURED_OPERANDS_AUTHORED", "platforms": list(operands),
                      "poses": len(sources), "output": str(args.output)}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--current-capture", type=Path,
                        help="Actual 27-pose corrected donor directory; historical tail source remains independently pinned")
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, default=ROOT / "assets/kart/production/tail_passage/r02_driver_clearance.json")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    run(args)
