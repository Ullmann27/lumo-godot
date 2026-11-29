"""Exercise the clearance gate with crossings, closed containment and open art meshes."""

import importlib.util
from pathlib import Path
import sys
import tempfile

import numpy as np

from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_gltf_geometry_writer import source_glb

source = Path(__file__).with_name("verify_tail_fleet.py")
specification = importlib.util.spec_from_file_location("tail_fleet_gate", source)
gate = importlib.util.module_from_spec(specification)
specification.loader.exec_module(gate)

points = [Vector(v) for v in (
    (-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
    (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
faces = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7),
         (0, 1, 5), (0, 5, 4), (2, 3, 7), (2, 7, 6),
         (0, 4, 7), (0, 7, 3), (1, 2, 6), (1, 6, 5)]
outer = BVHTree.FromPolygons(points, faces, all_triangles=True)
bounds = gate.point_bounds(points)
assert gate.strictly_inside(Vector((0, 0, 0)), outer, bounds)
assert gate.strictly_inside(Vector((0.9, 0.9, 0.9)), outer, bounds)
assert not gate.strictly_inside(Vector((2, 0, 0)), outer, bounds)
assert not gate.strictly_inside(Vector((1, 0, 0)), outer, bounds)
assert gate.components(points, faces)[0]["closed"]
assert not gate.components(points, faces[:-1])[0]["closed"]
assert not gate.components(points, faces + [faces[0]])[0]["closed"]

inner_points = [point * 0.2 for point in points]
inner = BVHTree.FromPolygons(inner_points, faces, all_triangles=True)
assert not outer.overlap(inner), "Fully contained meshes need a separate volume check"
assert all(gate.strictly_inside(point, outer, bounds) for point in inner_points)

split_points = [points[index] for face in faces for index in face]
split_faces = [(i, i + 1, i + 2) for i in range(0, len(split_points), 3)]
assert gate.components(split_points, split_faces)[0]["closed"], "Split render normals still represent a closed solid"

moved = [point + Vector((1.6, 0, 0)) for point in points]
crossing = BVHTree.FromPolygons(moved, faces, all_triangles=True)
assert outer.overlap(crossing), "A visible surface crossing must be rejected"

transformed = gate.transformed(points, [0, 2, 0, -3, 0, 0, 0, 0, 4, 8, -5, 2])
transformed_tree = BVHTree.FromPolygons(transformed, faces, all_triangles=True)
assert gate.strictly_inside(Vector((8, -5, 2)), transformed_tree, gate.point_bounds(transformed))
assert not gate.strictly_inside(Vector((8, -5, 7)), transformed_tree, gate.point_bounds(transformed))

# Closed thin panels can touch at one geometric edge without sharing volume.
# Joining all four faces would suppress the interior test for both panels.
touching_points = points + [point + Vector((2, 2, 0)) for point in points]
touching_faces = faces + [tuple(index + len(points) for index in face) for face in faces]
touching_shells = gate.components(touching_points, touching_faces)
assert len(touching_shells) == 2 and all(shell["closed"] for shell in touching_shells)
for center in (Vector((0, 0, 0)), Vector((2, 2, 0))):
    containing = 0
    for shell in touching_shells:
        tree = BVHTree.FromPolygons(touching_points, shell["faces"], all_triangles=True)
        shell_bounds = gate.point_bounds([touching_points[i] for i in shell["vertices"]])
        containing += gate.strictly_inside(center, tree, shell_bounds)
    assert containing == 1, "Each touching closed panel must retain its containment check"
# A measured boolean lip can have valid triangles below the historical
# 5e-10-square-metre cutoff. Its topology must use every positive-area face.
small_positions = np.asarray(((0, 0, 0), (0.0001, 0, 0),
                              (0, 0.0001, 0), (0, 0, 0.000001)), dtype="<f4")
small_faces = [(0, 2, 1), (0, 1, 3), (1, 2, 3), (2, 0, 3)]
with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    original = source_glb(root / "source.glb", False)
    exported = original.write(root / "small-lip.glb", {0: [{
        "attributes": {"POSITION": small_positions},
        "indices": [index for face in small_faces for index in face], "material": 0}]},
        {"name": "SmallLipFixture"}, {"revision": "small-positive-area-regression"})
    primitive = exported.document["meshes"][0]["primitives"][0]
    small_points = [Vector(value) for value in exported.array(primitive["attributes"]["POSITION"])]
    small_faces = exported.array(primitive["indices"]).reshape(-1, 3).astype(int).tolist()
small_shells = gate.components(small_points, small_faces)
assert len(small_shells) == 1 and small_shells[0]["closed"], "Valid small lip faces cannot be discarded"
assert not gate.components(small_points, small_faces[:-1])[0]["closed"], "A real missing lip face still fails"
assert not gate.components(small_points, [[0, 0, 1]]), "A truly collapsed export has no physical surface"
print("[TailFleetGeometryGate] PASS: surfaces, containment, open/nonmanifold art, split render vertices, touching closed panels, transforms, positive-area exported lips")
