"""Real GLB mutation tests for the independent open-art acceptance contract."""
from copy import deepcopy
from pathlib import Path
import tempfile
import unittest

import numpy as np

from gltf_mesh_geometry import StaticGLB
from meshy_surface_clearance import build_surface
from test_gltf_geometry_writer import source_glb
from verify_meshy_surface_clearance import SCHEMA, complete_skin_margin, source_surface_contract


def box(low, high):
    return np.asarray([(1, 0, 0, high[0]), (-1, 0, 0, -low[0]),
        (0, 1, 0, high[1]), (0, -1, 0, -low[1]), (0, 0, 1, high[2]), (0, 0, -1, -low[2])], dtype=float)


class MeshySurfaceContractTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.directory = Path(self.temporary.name)
        seed = source_glb(self.directory / "seed.glb", True)
        positions = np.asarray([[-1, -1, 0], [1, -1, 0], [1, 1, 0], [-1, 1, 0]], dtype="<f4")
        self.source = seed.write(self.directory / "original.glb", {0: [{
            "attributes": {"POSITION": positions, "NORMAL": np.tile([0., 0., 1.], (4, 1)),
                           "TEXCOORD_0": (positions[:, :2] + 1) * 0.5},
            "indices": [0, 1, 2, 0, 2, 3], "material": 0}]},
            {"name": "UnusedOriginalFixtureMaterial"}, {"revision": "original-fixture"})
        self.volumes = [box([-.2, -.2, -.1], [.2, .2, .1])]
        self.parts, _ = build_surface(self.source, 0, np.eye(4),
                                     {"volumes": [{"planes": planes.tolist()} for planes in self.volumes]})

    def tearDown(self):
        self.temporary.cleanup()

    def write(self, parts):
        path = self.directory / "candidate.glb"
        self.source.write(path, {0: parts}, {"name": "TailPassageInterior"}, {"revision": "candidate-fixture"})
        return StaticGLB(path)

    def check(self, parts=None, volumes=None):
        return source_surface_contract(self.source, self.write(self.parts if parts is None else parts),
                                       0, np.eye(4), self.volumes if volumes is None else volumes)[0]

    def test_exact_open_paint_and_local_rim_are_accepted_without_solid_claim(self):
        result = self.check()
        self.assertFalse(result["closed_solid_claimed"])
        self.assertFalse(result["runtime_accepted"])
        self.assertAlmostEqual(result["expected_original_area_m2"], 3.84, places=12)
        self.assertGreater(result["cut_edges"], 0)
        self.assertEqual(self.write(self.parts).image_hashes(), self.source.image_hashes())

    def test_overlapping_convex_cuts_use_union_area(self):
        volumes = self.volumes + [box([-.1, -.3, -.1], [.3, .1, .1])]
        parts, _ = build_surface(self.source, 0, np.eye(4), {"volumes": [{"planes": value.tolist()} for value in volumes]})
        result = self.check(parts, volumes)
        self.assertAlmostEqual(result["expected_original_area_m2"], 4 - .16 - .16 + .3 * .3, places=12)

    def test_a_missing_original_exterior_face_fails(self):
        parts = deepcopy(self.parts)
        parts[0]["indices"] = parts[0]["indices"][3:]
        parts[0]["extras"]["lumo_surface_clearance"]["source_triangles"].pop(0)
        with self.assertRaisesRegex(ValueError, "surface area"):
            self.check(parts)

    def test_equal_area_duplicate_cannot_hide_a_hole_in_the_same_source_face(self):
        volumes = [box([10, 10, 10], [11, 11, 11])]
        parts, _ = build_surface(self.source, 0, np.eye(4), {"volumes": [{"planes": volumes[0].tolist()}]})
        part = parts[0]
        first = part["indices"][:3]
        midpoint = len(part["attributes"]["POSITION"])
        for name, values in part["attributes"].items():
            part["attributes"][name] = np.vstack((values, (values[first[0]] + values[first[1]]) * 0.5))
        split = [first[0], midpoint, first[2], midpoint, first[1], first[2]]
        part["indices"] = split + part["indices"][3:]
        part["extras"]["lumo_surface_clearance"]["source_triangles"] = [0, 0, 1]
        self.check(parts, volumes)
        part["indices"][3:6] = part["indices"][:3]
        with self.assertRaisesRegex(ValueError, "overlapping exterior"):
            self.check(parts, volumes)

    def test_a_new_uv_seam_fails(self):
        parts = deepcopy(self.parts)
        parts[0]["attributes"]["TEXCOORD_0"][0, 0] += 0.01
        with self.assertRaisesRegex(ValueError, "texture coordinates"):
            self.check(parts)

    def test_repainted_surface_normals_fail(self):
        parts = deepcopy(self.parts)
        parts[0]["attributes"]["NORMAL"][0] *= -1
        with self.assertRaisesRegex(ValueError, "surface normal"):
            self.check(parts)

    def test_reversed_original_winding_fails(self):
        parts = deepcopy(self.parts)
        parts[0]["indices"][0], parts[0]["indices"][1] = parts[0]["indices"][1], parts[0]["indices"][0]
        with self.assertRaisesRegex(ValueError, "winding"):
            self.check(parts)

    def test_intruding_exterior_triangle_fails_before_area_checks(self):
        parts = deepcopy(self.parts)
        parts[0]["attributes"]["POSITION"][parts[0]["indices"][0]] = [0, 0, 0]
        with self.assertRaisesRegex(ValueError, "intrudes"):
            self.check(parts)

    def test_unbound_surface_triangle_reference_fails(self):
        parts = deepcopy(self.parts)
        parts[0]["extras"]["lumo_surface_clearance"]["source_triangles"][0] = 100
        with self.assertRaisesRegex(ValueError, "face reference"):
            self.check(parts)

    def test_missing_physical_return_is_rejected(self):
        parts = deepcopy(self.parts)
        part = parts[-1]
        metadata = part["extras"]["lumo_surface_clearance"]
        keep = np.asarray(metadata["triangle_edges"]) != 0
        part["indices"] = np.asarray(part["indices"]).reshape(-1, 3)[keep].reshape(-1).tolist()
        metadata["triangle_edges"] = np.asarray(metadata["triangle_edges"])[keep].tolist()
        with self.assertRaisesRegex(ValueError, "no physical return"):
            self.check(parts)

    def test_removing_the_entire_rim_primitive_is_rejected(self):
        parts = [part for part in deepcopy(self.parts)
                 if part["extras"]["lumo_surface_clearance"]["role"] != "cut_rim"]
        with self.assertRaisesRegex(ValueError, "no declared physical rim"):
            self.check(parts)

    def test_removing_a_whole_rim_and_its_metadata_is_rejected(self):
        parts = deepcopy(self.parts)
        part = parts[-1]
        metadata = part["extras"]["lumo_surface_clearance"]
        references = np.asarray(metadata["triangle_edges"])
        keep = references != 0
        part["indices"] = np.asarray(part["indices"]).reshape(-1, 3)[keep].reshape(-1).tolist()
        metadata["triangle_edges"] = (references[keep] - 1).tolist()
        metadata["edges"].pop(0)
        with self.assertRaisesRegex(ValueError, "physical return|physical rim"):
            self.check(parts)

    def test_detached_return_inside_the_width_limit_is_rejected(self):
        parts = deepcopy(self.parts)
        values = parts[-1]["attributes"]["POSITION"]
        values[:, 2] = values[:, 2] * 0.5 - 0.001
        with self.assertRaisesRegex(ValueError, "detached"):
            self.check(parts)

    def test_duplicate_rim_triangles_are_rejected(self):
        parts = deepcopy(self.parts)
        part = parts[-1]
        part["indices"] += part["indices"][:3]
        part["extras"]["lumo_surface_clearance"]["triangle_edges"].append(part["extras"]["lumo_surface_clearance"]["triangle_edges"][0])
        with self.assertRaisesRegex(ValueError, "duplicate physical rim"):
            self.check(parts)

    def test_fake_boundary_plane_is_rejected(self):
        parts = deepcopy(self.parts)
        parts[-1]["extras"]["lumo_surface_clearance"]["edges"][0]["clearance_plane"] = 5
        with self.assertRaisesRegex(ValueError, "measured convex face"):
            self.check(parts)

    def test_self_declared_rounding_or_width_expansion_is_rejected(self):
        for field, value, detail in [("maximum_width_m", .01, "four millimetres"),
                                      ("clipping_rounding_m", .001, "clipping reserve")]:
            with self.subTest(field=field):
                parts = deepcopy(self.parts)
                parts[-1]["extras"]["lumo_surface_clearance"][field] = value
                with self.assertRaisesRegex(ValueError, detail):
                    self.check(parts)

    def test_positive_complete_triangle_margin_is_reported(self):
        points = [[-.1, -.1, 0], [.1, -.1, 0], [0, .1, 0]]
        result = complete_skin_margin(points, [[0, 1, 2]], [box([-.5] * 3, [.5] * 3)], 1e-7)
        self.assertAlmostEqual(result["conservative_triangle_separation_m"], .4 - 1e-7)

    def test_vertices_in_different_volumes_do_not_prove_a_whole_skin_face(self):
        points = np.asarray([[-1., 0, 0], [1., 0, 0], [-1., .1, 0]])
        volumes = [box([-1.2, -.2, -.2], [-.8, .2, .2]), box([.8, -.2, -.2], [1.2, .2, .2])]
        self.assertTrue(np.any([np.all(points @ p[:, :3].T <= p[:, 3], axis=1) for p in volumes], axis=0).all())
        with self.assertRaisesRegex(ValueError, "complete skin triangle"):
            complete_skin_margin(points, [[0, 1, 2]], volumes, 0)

    def test_nonunit_support_planes_cannot_fake_a_metric_clearance(self):
        with self.assertRaisesRegex(ValueError, "unit-normal"):
            self.check(volumes=[self.volumes[0] * 2])


if __name__ == "__main__":
    unittest.main()
