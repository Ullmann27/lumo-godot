"""Compare exact imported local triangle surfaces and unchanged strict closure."""

from collections import Counter
import hashlib
import json
from pathlib import Path
import sys

from mathutils import Vector
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/lumo_kart_art/review"))
from gltf_mesh_geometry import StaticGLB
from verify_tail_fleet import components, read_vectors


def surface(points, faces):
    return Counter(tuple(sorted(tuple(float(value) for value in points[index]) for index in face))
                   for face in faces)


def source_geometry(asset, mesh_name):
    node = next(node for node in asset.document["nodes"] if node.get("name") == mesh_name)
    points, faces = [], []
    for part in asset.document["meshes"][node["mesh"]]["primitives"]:
        offset = len(points)
        points.extend(Vector(point) for point in asset.array(part["attributes"]["POSITION"]))
        faces.extend(tuple(int(index) + offset for index in face)
                     for face in asset.array(part["indices"]).reshape(-1, 3))
    return points, faces


base = ROOT / "evidence-v2/import-ab"
capture = json.loads((base / "capture.json").read_text())
asset = StaticGLB(capture["candidate"])
assert asset.sha256 == capture["candidate_sha256"]
report = {"candidate_sha256": asset.sha256,
          "verifier_sha256": hashlib.sha256((ROOT / "tools/lumo_kart_art/review/verify_tail_fleet.py").read_bytes()).hexdigest(),
          "diagnostic_capture_sha256": capture["capture_sha256"],
          "engine": capture["engine"], "actual_driver_captured": False,
          "production_resource_loader_verified": False, "rows": []}
for variant in capture["variants"]:
    for row in variant["meshes"]:
        points = read_vectors(base / row["points"])
        data = json.loads((base / row["topology"]).read_text())
        faces = data["faces"]
        assert all(all(isinstance(index, int) and 0 <= index < len(points) for index in face)
                   and len(face) == 3 for face in faces)
        groups = components(points, faces)
        source_points, source_faces = source_geometry(asset, row["name"])
        expected, actual = surface(source_points, source_faces), surface(points, faces)
        missing, extra = expected - actual, actual - expected
        result = {"import_flags": variant["import_flags"], "mesh": row["name"],
                  "source_triangles": len(source_faces), "imported_triangles": len(faces),
                  "components": len(groups), "open_components": sum(not item["closed"] for item in groups),
                  "open_triangle_counts": [len(item["faces"]) for item in groups if not item["closed"]],
                  "compressed_surfaces": sum(item["compressed"] for item in data["surfaces"]),
                  "surfaces": len(data["surfaces"]), "source_triangle_multiset_exact": expected == actual,
                  "source_triangles_absent_or_changed": sum(missing.values()),
                  "import_triangles_added_or_changed": sum(extra.values())}
        report["rows"].append(result)
        print(json.dumps(result), flush=True)
(base / "strict-topology-ab.json").write_text(json.dumps(report, indent=2) + "\n")
