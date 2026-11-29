"""Actual exported far-surface fixtures, including full-domain negative cases."""

import copy
from pathlib import Path
import tempfile
import unittest

import numpy as np

from gltf_mesh_geometry import StaticGLB
from meshy_far_clearance import EndpointReducer, UVReference, SCHEMA, polygon_area
from meshy_surface_clearance import build_surface, render_tangents
from test_gltf_geometry_writer import source_glb
from test_meshy_surface_clearance import box


def grid(size=12, height=None):
    positions = np.asarray([(x / size * 2 - 1, y / size * 2 - 1, 0.0)
                            for y in range(size + 1) for x in range(size + 1)], dtype="<f4")
    if height is not None:
        positions[:, 2] = height(positions[:, 0], positions[:, 1])
    uv = (positions[:, :2] + 1) * .5
    faces = []
    for y in range(size):
        for x in range(size):
            a = y * (size + 1) + x
            b, c, d = a + 1, a + size + 2, a + size + 1
            faces.extend([(a, b, c), (a, c, d)])
    normals = np.tile([0., 0., 1.], (len(positions), 1)).astype("<f4")
    return {"POSITION": positions, "NORMAL": normals, "TEXCOORD_0": uv}, np.asarray(faces, dtype=int)


def part(attributes, faces):
    values = copy.deepcopy(attributes)
    values["TANGENT"] = render_tangents(values["POSITION"], values["NORMAL"],
                                       values["TEXCOORD_0"], faces.reshape(-1))
    return {"attributes": values, "indices": faces.reshape(-1).tolist(), "material": 0,
            "extras": {"lumo_surface_clearance": {
                "schema": "meshy-source-surface-and-cut-rim-v1", "role": "source_exterior",
                "source_primitive": 0, "source_triangles": list(range(len(faces)))}}}


def far_away():
    return {"volumes": [{"planes": box([10, 10, 10], [11, 11, 11]).tolist()}]}


class FarClearanceTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name)
        self.base = source_glb(self.root / "base.glb", True)

    def tearDown(self):
        self.directory.cleanup()

    def export(self, candidate):
        path = self.root / "far.glb"
        self.base.write(path, {0: [candidate]}, {"name": "UnusedFarFixtureMaterial"}, {"recipe": SCHEMA})
        return StaticGLB(path)

    def test_planar_interior_reduction_is_exact_and_real_export_keeps_original_endpoints(self):
        # Dyadic geometry AND UVs are exactly affine after float32 export.
        # A 1/12 grid has an actual ~89 nm field difference after UV rounding.
        attributes, faces = grid(8)
        reducer = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008)
        result, facts = reducer.reduce(96)
        asset = self.export(result)
        primitive = asset.document["meshes"][0]["primitives"][0]
        meta = primitive["extras"]["lumo_surface_clearance"]
        self.assertEqual(meta["schema"], SCHEMA)
        self.assertEqual(meta["role"], "bounded_far_exterior")
        actual = asset.array(primitive["indices"]).reshape(-1, 3)
        self.assertLessEqual(len(actual), 96)
        self.assertGreater(facts["edge_collapses"], 0)
        self.assertLessEqual(facts["maximum_complete_domain_position_deviation_m"], 1e-12)
        original_indices = meta["retained_reference_vertices"]
        for name in ("POSITION", "NORMAL", "TEXCOORD_0"):
            np.testing.assert_array_equal(asset.array(primitive["attributes"][name]), attributes[name][original_indices])
        self.assertEqual(asset.image_hashes(), self.base.image_hashes())

    def test_open_boundary_and_all_extrema_survive_exactly(self):
        attributes, faces = grid()
        reducer = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008)
        original_pins = set(reducer.original_pinned)
        result, _ = reducer.reduce(220)
        remaining = set(result["extras"]["lumo_surface_clearance"]["retained_reference_vertices"])
        boundary = {i for i, xy in enumerate(attributes["TEXCOORD_0"]) if np.any((xy == 0) | (xy == 1))}
        self.assertTrue(boundary <= original_pins <= remaining)
        original = attributes["POSITION"]
        delivered = result["attributes"]["POSITION"]
        np.testing.assert_array_equal(delivered.min(axis=0), original.min(axis=0))
        np.testing.assert_array_equal(delivered.max(axis=0), original.max(axis=0))

    def test_full_domain_bound_detects_an_interior_spike_missed_by_three_corner_samples(self):
        attributes = {"POSITION": np.asarray([[0, 0, 0], [1, 0, 0], [1, 1, 0],
                                              [0, 1, 0], [.5, .5, .2]], dtype="<f4"),
                      "NORMAL": np.tile([0., 0., 1.], (5, 1)),
                      "TEXCOORD_0": np.asarray([[0, 0], [1, 0], [1, 1], [0, 1], [.5, .5]])}
        faces = np.asarray([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]])
        reference = UVReference(attributes, faces, np.eye(4))
        with self.assertRaisesRegex(ValueError, "position deviation"):
            reference.certify([0, 1, 2], 0, .018)

    def test_frozen_nonuniform_fit_is_part_of_the_complete_error_bound(self):
        attributes = {"POSITION": np.asarray([[0, 0, 0], [1, 0, 0], [1, 1, 0],
                                              [0, 1, 0], [.5, .5, .01]], dtype="<f4"),
                      "NORMAL": np.tile([0., 0., 1.], (5, 1)),
                      "TEXCOORD_0": np.asarray([[0, 0], [1, 0], [1, 1], [0, 1], [.5, .5]])}
        faces = np.asarray([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]])
        self.assertLess(UVReference(attributes, faces, np.eye(4)).certify([0, 1, 2], 0, .018)[
            "maximum_position_deviation_m"], .018)
        transform = np.diag([1., 1., 3., 1.])
        with self.assertRaisesRegex(ValueError, "position deviation"):
            UVReference(attributes, faces, transform).certify([0, 1, 2], 0, .018)

    def test_missing_uv_domain_is_rejected(self):
        attributes = {"POSITION": np.asarray([[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0]], dtype="<f4"),
                      "NORMAL": np.tile([0., 0., 1.], (4, 1)),
                      "TEXCOORD_0": np.asarray([[0, 0], [1, 0], [0, 1], [1, 1]])}
        reference = UVReference(attributes, np.asarray([[0, 1, 2]]), np.eye(4))
        with self.assertRaisesRegex(ValueError, "UV domain"):
            reference.certify([0, 1, 3], 0, .018)

    def test_ambiguous_duplicate_uv_domain_is_rejected(self):
        attributes, _ = grid(1)
        reference = UVReference(attributes, np.asarray([[0, 1, 3], [0, 1, 3]]), np.eye(4))
        with self.assertRaisesRegex(ValueError, "UV domain"):
            reference.certify([0, 1, 3], 0, .018)

    def test_strict_unachievable_budget_has_no_silent_fallback(self):
        attributes, faces = grid(2)
        reducer = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008)
        with self.assertRaisesRegex(ValueError, "Strict far budget"):
            reducer.reduce(1)

    def test_actual_cut_edges_and_rim_stay_unmodified(self):
        attributes, faces = grid(16)
        original = self.base.write(self.root / "grid.glb", {0: [part(attributes, faces)]},
                                   {"name": "UnusedFixtureOriginal"}, {"revision": "fixture"})
        spec = {"volumes": [{"planes": box([-.2, -.2, -.1], [.2, .2, .1]).tolist()}]}
        replacements, _ = build_surface(original, 0, np.eye(4), spec)
        paint = next(item for item in replacements if item["extras"]["lumo_surface_clearance"]["role"] == "source_exterior")
        rims_before = [copy.deepcopy(item) for item in replacements if item["extras"]["lumo_surface_clearance"]["role"] == "cut_rim"]
        reducer = EndpointReducer(paint, np.eye(4), spec, .008)
        result, _ = reducer.reduce(len(paint["indices"]) // 3 - 40)
        used = result["extras"]["lumo_surface_clearance"]["retained_reference_vertices"]
        for index in reducer.original_pinned:
            self.assertIn(index, used)
        for before, after in zip(rims_before, [item for item in replacements if item["extras"]["lumo_surface_clearance"]["role"] == "cut_rim"]):
            self.assertEqual(before["indices"], after["indices"])
            self.assertEqual(before["extras"], after["extras"])
            for name in before["attributes"]:
                np.testing.assert_array_equal(before["attributes"][name], after["attributes"][name])
        triangles = np.asarray(result["attributes"]["POSITION"])[np.asarray(result["indices"]).reshape(-1, 3)]
        planes = np.asarray(spec["volumes"][0]["planes"])
        for triangle in triangles:
            self.assertTrue(np.any(np.all(triangle @ planes[:, :3].T - planes[:, 3] >= -1e-7, axis=0)))

    def test_curved_surface_is_compared_against_original_not_previous_collapse(self):
        attributes, faces = grid(12, lambda x, y: .08 * (x * x + y * y))
        reducer = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008)
        result, facts = reducer.reduce(230)
        self.assertGreater(facts["edge_collapses"], 0)
        self.assertLessEqual(facts["maximum_complete_domain_position_deviation_m"], .008 + 1e-10)
        meta = result["extras"]["lumo_surface_clearance"]
        original_vertex = np.asarray(meta["retained_reference_vertices"])
        for face_index, face in zip(meta["surviving_reference_faces"], np.asarray(result["indices"]).reshape(-1, 3)):
            if face_index in reducer.changed_faces:
                bound = UVReference(attributes, faces, np.eye(4)).certify(original_vertex[face], 0, .008)
                self.assertLessEqual(bound["maximum_position_deviation_m"], .008 + 1e-10)

    def test_same_inputs_produce_identical_exported_geometry(self):
        attributes, faces = grid()
        first, _ = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008).reduce(220)
        second, _ = EndpointReducer(part(attributes, faces), np.eye(4), far_away(), .008).reduce(220)
        self.assertEqual(first["indices"], second["indices"])
        self.assertEqual(first["extras"], second["extras"])
        for name in first["attributes"]:
            np.testing.assert_array_equal(first["attributes"][name], second["attributes"][name])


    def test_cached_complete_domain_result_cannot_bypass_a_tighter_limit(self):
        attributes = {"POSITION": np.asarray([[0, 0, 0], [1, 0, 0], [1, 1, 0],
                                              [0, 1, 0], [.5, .5, .01]], dtype="<f4"),
                      "NORMAL": np.tile([0., 0., 1.], (5, 1)),
                      "TEXCOORD_0": np.asarray([[0, 0], [1, 0], [1, 1], [0, 1], [.5, .5]])}
        faces = np.asarray([[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]])
        reference = UVReference(attributes, faces, np.eye(4))
        self.assertGreater(reference.certify([0, 1, 2], 0, .018)["maximum_position_deviation_m"], .009)
        with self.assertRaisesRegex(ValueError, "position deviation"):
            reference.certify([0, 1, 2], 0, .008)

    def test_nonfinite_and_nonpositive_limits_cannot_disable_the_contract(self):
        attributes, faces = grid(2)
        reference = UVReference(attributes, faces, np.eye(4))
        for value in (float("nan"), float("inf"), float("-inf"), 0.0, -1.0):
            with self.subTest(value=value):
                with self.assertRaisesRegex(ValueError, "finite and positive"):
                    reference.certify(faces[0], 0, value)
                with self.assertRaisesRegex(ValueError, "finite and positive"):
                    reference.certify(faces[0], 0, .008, value)
                with self.assertRaisesRegex(ValueError, "finite and positive"):
                    EndpointReducer(part(attributes, faces), np.eye(4), far_away(), value)


if __name__ == "__main__":
    unittest.main()
