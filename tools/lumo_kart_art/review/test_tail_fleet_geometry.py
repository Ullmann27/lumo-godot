"""Exercise the clearance gate with crossings, closed containment and open art meshes."""

import importlib.util
from pathlib import Path

from mathutils import Vector
from mathutils.bvhtree import BVHTree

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
print("[TailFleetGeometryGate] PASS 13 checks: surfaces, containment, open/nonmanifold art, split render vertices, transforms")
