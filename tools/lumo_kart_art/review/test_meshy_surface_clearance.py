"""Real exported fixtures for paint-preserving cuts and strictly local rims."""

from pathlib import Path
import tempfile
import unittest

import numpy as np

from gltf_mesh_geometry import StaticGLB
from meshy_surface_clearance import build_surface, segment_on_convex_boundary, split_polygon
from test_gltf_geometry_writer import source_glb


def box(low, high):
    return np.asarray([(1, 0, 0, high[0]), (-1, 0, 0, -low[0]),
                       (0, 1, 0, high[1]), (0, -1, 0, -low[1]),
                       (0, 0, 1, high[2]), (0, 0, -1, -low[2])], dtype=float)


class SurfaceClearanceTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name)
        base = source_glb(self.root / "base.glb", True)
        positions = np.asarray([[-1, -1, 0], [1, -1, 0], [1, 1, 0], [-1, 1, 0]], dtype="<f4")
        self.source = base.write(self.root / "source.glb", {0: [{
            "attributes": {"POSITION": positions, "NORMAL": np.tile([0., 0., 1.], (4, 1)),
                           "TEXCOORD_0": (positions[:, :2] + 1) * 0.5},
            "indices": [0, 1, 2, 0, 2, 3], "material": 0}]},
            {"name": "FixtureUnusedOriginal"}, {"revision": "fixture"})
        self.planes = box([-.2, -.2, -.1], [.2, .2, .1])

    def tearDown(self):
        self.directory.cleanup()

    def build(self, planes=None, transform=None):
        planes = self.planes if planes is None else planes
        transform = np.eye(4) if transform is None else transform
        replacement, facts = build_surface(self.source, 0, transform,
                                           {"volumes": [{"planes": planes.tolist()}]})
        result = self.source.write(self.root / "candidate.glb", {0: replacement},
                                   {"name": "TailPassageInterior"}, {"revision": "fixture"})
        return StaticGLB(result.path), facts

    @staticmethod
    def triangles(asset, primitive):
        positions = asset.array(primitive["attributes"]["POSITION"])
        return positions[asset.array(primitive["indices"]).reshape(-1, 3)]

    def test_uncut_paint_is_exact_and_no_whole_body_inner_wall_is_added(self):
        asset, facts = self.build(box([10, 10, 10], [11, 11, 11]))
        parts = asset.document["meshes"][0]["primitives"]
        self.assertEqual(len(parts), 1)
        self.assertEqual(facts["cut_rim_triangles"], 0)
        original = self.source.document["meshes"][0]["primitives"][0]
        for name in ("POSITION", "NORMAL", "TEXCOORD_0"):
            np.testing.assert_array_equal(asset.array(parts[0]["attributes"][name]),
                                          self.source.array(original["attributes"][name]))
        self.assertEqual(parts[0]["extras"]["lumo_surface_clearance"]["source_triangles"], [0, 1])

    def test_only_measured_square_is_removed_and_uv_stays_on_original_paint(self):
        asset, facts = self.build()
        area = 0.0
        for part in asset.document["meshes"][0]["primitives"]:
            if part["extras"]["lumo_surface_clearance"]["role"] != "source_exterior":
                continue
            positions = asset.array(part["attributes"]["POSITION"])
            np.testing.assert_allclose(positions[:, 2], 0.0, atol=0)
            np.testing.assert_allclose(asset.array(part["attributes"]["TEXCOORD_0"]),
                                       (positions[:, :2] + 1) * .5, atol=6e-8)
            triangles = self.triangles(asset, part)
            area += float(np.linalg.norm(np.cross(triangles[:, 1] - triangles[:, 0],
                                                  triangles[:, 2] - triangles[:, 0]), axis=1).sum() * .5)
        self.assertAlmostEqual(area, 4 - .4 * .4, places=6)
        self.assertGreater(facts["cut_rim_triangles"], 0)
        self.assertEqual(facts["cut_edges"], facts["cut_edges_with_physical_return"])
        self.assertFalse(facts["closed_solid_claimed"])
        self.assertEqual(asset.image_hashes(), self.source.image_hashes())
        self.assertEqual(asset.document["materials"][:-1], self.source.document["materials"])

    def test_return_exists_only_within_four_millimetres_of_actual_cut_edges(self):
        asset, _ = self.build()
        original = self.source.document["meshes"][0]["primitives"][0]
        source_triangles = self.triangles(self.source, original)
        saw_inner_depth = False
        for part in asset.document["meshes"][0]["primitives"]:
            metadata = part["extras"]["lumo_surface_clearance"]
            if metadata["role"] != "cut_rim":
                continue
            for triangle, edge_id in zip(self.triangles(asset, part), metadata["triangle_edges"]):
                edge = metadata["edges"][edge_id]
                endpoints = np.asarray(edge["endpoint_barycentric"]) @ source_triangles[edge["source_triangle"]]
                axis = endpoints[1] - endpoints[0]
                fraction = np.clip((triangle - endpoints[0]) @ axis / (axis @ axis), 0, 1)
                distance = np.linalg.norm(triangle - (endpoints[0] + fraction[:, None] * axis), axis=1)
                self.assertLessEqual(float(distance.max()), .0040001)
                self.assertLessEqual(float(triangle[:, 2].max()), 1e-7)
                saw_inner_depth |= float(triangle[:, 2].min()) < -.0039
        self.assertTrue(saw_inner_depth)

    def test_every_delivered_triangle_is_separated_from_reserved_convex_space(self):
        asset, _ = self.build()
        for part in asset.document["meshes"][0]["primitives"]:
            for triangle in self.triangles(asset, part):
                distances = triangle @ self.planes[:, :3].T - self.planes[:, 3]
                self.assertTrue(np.any(np.all(distances >= -1e-7, axis=0)))

    def test_unbounded_partition_line_cannot_create_trim(self):
        planes = box([0, -.2, -.1], [1, .2, .1])
        self.assertIsNone(segment_on_convex_boundary(np.asarray([0, 2, 0]),
                                                    np.asarray([0, 3, 0]), planes, 1))
        a, b = segment_on_convex_boundary(np.asarray([0, -1, 0]), np.asarray([0, 1, 0]), planes, 1)
        np.testing.assert_allclose(a, [0, -.2, 0])
        np.testing.assert_allclose(b, [0, .2, 0])

    def test_shared_plane_vertices_belong_to_both_halves(self):
        triangle = [np.asarray([0., 0., 0.]), np.asarray([1., 0., 0.]), np.asarray([-1., 1., 0.])]
        inside, outside = split_polygon(triangle, np.asarray([1, 0, 0]), 0)
        self.assertTrue(any(np.array_equal(point, triangle[0]) for point in inside))
        self.assertTrue(any(np.array_equal(point, triangle[0]) for point in outside))
        self.assertEqual(len(inside), 3)
        self.assertEqual(len(outside), 3)

    def test_float32_cut_edge_rounding_cannot_erase_the_physical_return(self):
        _, facts = self.build(box([-.123456789, -.234567891, -.1],
                                  [.123456789, .234567891, .1]))
        self.assertGreater(facts["cut_edges"], 0)
        self.assertEqual(facts["cut_edges"], facts["cut_edges_with_physical_return"])

    def test_nonuniform_original_fit_preserves_source_uv_and_local_geometry(self):
        matrix = np.eye(4)
        matrix[:3, :3] = [[0, -3, 0], [2, 0, 0], [0, 0, 4]]
        matrix[:3, 3] = [5, 6, 7]
        asset, _ = self.build(box([4.4, 5.6, 6.6], [5.6, 6.4, 7.4]), matrix)
        for part in asset.document["meshes"][0]["primitives"]:
            if part["extras"]["lumo_surface_clearance"]["role"] == "source_exterior":
                positions = asset.array(part["attributes"]["POSITION"])
                np.testing.assert_allclose(positions[:, 2], 0, atol=0)
                np.testing.assert_allclose(asset.array(part["attributes"]["TEXCOORD_0"]),
                                           (positions[:, :2] + 1) * .5, atol=6e-8)


if __name__ == "__main__":
    unittest.main()
