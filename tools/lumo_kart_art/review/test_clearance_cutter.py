"""Blender regressions for the measured, index-preserving clearance operands.

blender -b -t 1 --python-exit-code 1 --python \
  tools/lumo_kart_art/review/test_clearance_cutter.py
"""

import copy
import json
from pathlib import Path
import sys
import unittest

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_tail_passage as builder

ROOT = Path(__file__).resolve().parents[3]
FIXTURE = ROOT / "tools/tests/fixtures/driver_clearance_operand_comet.json"


class ClearanceCutterTests(unittest.TestCase):
    def setUp(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.spec = json.loads(FIXTURE.read_text())

    def assert_closed(self, obj, vertices=48, faces=92):
        topology = builder.mesh_topology(obj)
        self.assertEqual(topology["vertices"], vertices)
        self.assertEqual(topology["faces"], faces)
        self.assertEqual(topology["boundary_edges"], 0)
        self.assertEqual(topology["nonmanifold_edges"], 0)

    def cutters(self, spec, material_count=2):
        if hasattr(builder, "prepare_cutters"):
            return builder.prepare_cutters(spec, material_count)
        return [builder.prepare_cutter(volume, material_count) for volume in spec.get("volumes", [spec])]

    def test_measured_triangle_soup_does_not_open_at_float32_scale(self):
        points = np.asarray(self.spec["vertices"])
        polygons = [(list(points[face]), 0) for face in self.spec["faces"]]
        obj = builder.create_mesh("MeasuredSeat", polygons, 1, 0)
        self.assert_closed(obj)

    def test_indexed_operand_retains_the_measured_closed_hull(self):
        cutters = self.cutters(self.spec)
        self.assertEqual(len(cutters), 1)
        self.assert_closed(cutters[0])
        self.assertTrue(all(face.material_index == 1 for face in cutters[0].data.polygons))
        expected = {tuple(float(v) for v in np.asarray(point, dtype="<f4")) for point in self.spec["vertices"]}
        self.assertEqual({tuple(vertex.co) for vertex in cutters[0].data.vertices}, expected)

    def test_each_indexed_operand_remains_a_separate_solid(self):
        cutters = self.cutters({"volumes": [self.spec, copy.deepcopy(self.spec)]})
        self.assertEqual(len(cutters), 2)
        self.assertIsNot(cutters[0].data, cutters[1].data)
        for cutter in cutters:
            self.assert_closed(cutter)

    def test_open_operand_is_rejected(self):
        self.spec["faces"].pop()
        with self.assertRaises(ValueError):
            self.cutters(self.spec)

    def test_out_of_range_indices_are_rejected(self):
        self.spec["faces"][0][0] = len(self.spec["vertices"])
        with self.assertRaises(ValueError):
            self.cutters(self.spec)

    def test_nonfinite_vertices_are_rejected(self):
        self.spec["vertices"][0][0] = float("nan")
        with self.assertRaises(ValueError):
            self.cutters(self.spec)

    def test_shared_positions_keep_distinct_authored_uv_corners(self):
        polygons = [
            ([np.array(row) for row in [(0, 0, 0, 0, 0), (1, 0, 0, 1, 0), (0, 1, 0, 0, 1)]], 0),
            ([np.array(row) for row in [(0, 0, 0, 1, 1), (0, 1, 0, 1, 0), (-1, 0, 0, 0, 1)]], 0),
        ]
        obj = builder.create_mesh("UVSeam", polygons, 1, 1)
        self.assertEqual(len(obj.data.vertices), 4)
        self.assertEqual(len(obj.data.polygons), 2)
        origin_uvs = [tuple(obj.data.uv_layers[0].data[loop.index].uv)
                      for loop in obj.data.loops
                      if obj.data.vertices[loop.vertex_index].co.length_squared == 0.0]
        self.assertCountEqual(origin_uvs, [(0.0, 0.0), (1.0, 1.0)])

    def test_existing_tail_operand_still_has_closed_topology(self):
        spec = json.loads((ROOT / builder.SPEC_PATH).read_text())
        cutter = self.cutters(spec)[0]
        self.assert_closed(cutter, len(spec["vertices"]), len(spec["faces"]))

    def test_all_measured_platform_operands_remain_closed(self):
        path = ROOT / "assets/kart/production/tail_passage/r02_driver_clearance.json"
        spec = json.loads(path.read_text())
        self.assertEqual(set(spec["platform_volumes"]), {"comet", "glider", "turbo"})
        tail = {key: spec[key] for key in ("vertices", "faces", "planes")}
        for volumes in spec["platform_volumes"].values():
            self.assertEqual(len(volumes), 4)
            source = [tail] + volumes
            cutters = self.cutters({"volumes": source})
            self.assertEqual(len(cutters), 5)
            for cutter, volume in zip(cutters, source):
                self.assert_closed(cutter, len(volume["vertices"]), len(volume["faces"]))

    def test_export_retriangulates_a_closed_panel_with_a_collapsed_lip_face(self):
        # Coordinates from the rejected Comet export: the middle lip point is
        # exactly collinear at delivered float32 precision. A closed source
        # edge graph alone must not let a zero-area rendering triangle through.
        xs = [-0.09426464885473251, -0.05890800803899765, -0.05275999754667282]
        y, z = 0.1939709186553955, -0.06200003623962402
        section = [(xs[0], y), (xs[1], y), (xs[2], y), (xs[2], y + 0.06), (xs[0], y + 0.06)]
        local = [builder.Vector((x, height, z + depth)) for depth in (0.0, 0.01) for x, height in section]
        transform = builder.Matrix.Translation(builder.Vector((-0.12, 0.467, 1.122)))
        vertices = [transform @ point for point in local]
        faces = [(2, 1, 0), (3, 2, 0), (4, 3, 0), (5, 6, 7, 8, 9)]
        faces += [(index, (index + 1) % 5, (index + 1) % 5 + 5, index + 5) for index in range(5)]
        mesh = bpy.data.meshes.new("MeasuredCollapsedLip")
        mesh.from_pydata(vertices, [], faces)
        mesh.materials.append(bpy.data.materials.new("Exterior"))
        uv = mesh.uv_layers.new(name="TEXCOORD_0")
        for loop in mesh.loops:
            uv.data[loop.index].uv = local[loop.vertex_index].xy
        obj = bpy.data.objects.new("MeasuredCollapsedLip", mesh)
        bpy.context.collection.objects.link(obj)
        self.assertEqual(builder.mesh_topology(obj)["boundary_edges"], 0)
        mesh.calc_loop_triangles()
        triangles = [[mesh.vertices[index].co.copy() for index in face.vertices] for face in mesh.loop_triangles]
        normals = [[builder.Vector((0, 0, 1)) for _ in range(3)] for _ in triangles]
        exported = builder.export_mesh(obj, triangles, normals, transform, 1, 1)
        for primitive in exported:
            points = primitive["attributes"]["POSITION"][np.asarray(primitive["indices"]).reshape(-1, 3)]
            areas = np.linalg.norm(np.cross(points[:, 1] - points[:, 0], points[:, 2] - points[:, 0]), axis=1) * 0.5
            self.assertTrue(np.all(areas > 1e-14))
        topology = builder.mesh_topology(obj)
        self.assertEqual(topology["boundary_edges"], 0)
        self.assertEqual(topology["nonmanifold_edges"], 0)

    def test_inner_panel_stays_behind_the_authored_exterior_normal(self):
        source = [builder.Vector((-0.1, -0.1, 0)), builder.Vector((0.1, -0.1, 0)),
                  builder.Vector((0.0, 0.1, 0))]
        normals = [[builder.Vector((0, 0, 1)) for _ in source]]
        # A double-sided imported face can have the opposite geometric winding.
        # Its painted exterior is still defined by the original render normals.
        polygon = [np.asarray(tuple(source[index]) + (float(index == 1), float(index == 2)))
                   for index in (0, 2, 1)]
        obj = builder.create_mesh("ReversedArtistPanel", [(polygon, 0)], 2, 1)
        proof = builder.orient_surface_from_source(obj, [source], normals, True)
        self.assertEqual(proof["faces_reoriented"], 1)
        builder.finish_passage(obj, [], 1, True)
        heights = [vertex.co.z for vertex in obj.data.vertices]
        # Blender 4.3.2's non-manifold shell adds its measured 10-micrometre
        # merge reserve to the exterior; it must never expose the 4-mm liner.
        self.assertLessEqual(max(heights), 0.00002)
        self.assertLess(min(heights), -0.003)
        topology = builder.mesh_topology(obj)
        self.assertEqual(topology["boundary_edges"], 0)
        self.assertEqual(topology["nonmanifold_edges"], 0)


if __name__ == "__main__":
    unittest.main(argv=[__file__], verbosity=2)
