"""Negative controls for exact base geometry and explicit hull LOD ownership."""
import copy
import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_explicit_driver_lods import canonical_triangles, validate_pair


class ExplicitDriverLODTests(unittest.TestCase):
    def setUp(self):
        self.before = {
            "path": "res://assets/kart/production/meshy/comet.glb",
            "source_sha256": "fixture-identical-glb",
            "import_options": {"meshes/force_disable_compression": True,
                               "meshes/generate_lods": True, "meshes/light_baking": 1},
            "source": {"closed": True}, "imported": {"closed": True},
            "compressed_surfaces": [False], "exact_position_sets_preserved_per_surface": [True],
            "generated_lod_entries": [2], "surface_formats": [34359742487],
            "render_buffer_bytes": 144, "import_configuration_sha256": "before"}
        self.after = copy.deepcopy(self.before)
        self.after["import_options"]["meshes/generate_lods"] = False
        self.after["generated_lod_entries"] = [0]
        self.after["import_configuration_sha256"] = "after"

    def test_cyclic_order_is_equal_but_winding_and_submillimeter_change_are_not(self):
        points = [(0., 0., 0.), (1., 0., 0.), (0., 1., 0.)]
        original = canonical_triangles(points, [0, 1, 2])
        self.assertEqual(original, canonical_triangles(points, [1, 2, 0]))
        self.assertNotEqual(original, canonical_triangles(points, [0, 2, 1]))
        changed = [(0.00003, 0., 0.), points[1], points[2]]
        self.assertNotEqual(original, canonical_triangles(changed, [0, 1, 2]))

    def test_same_vertex_set_different_diagonal_is_detected(self):
        points = [(0., 0., 0.), (1., 0., 0.), (1., 1., 0.), (0., 1., 0.)]
        self.assertNotEqual(canonical_triangles(points, [0, 1, 2, 0, 2, 3]),
                            canonical_triangles(points, [0, 1, 3, 1, 2, 3]))

    def test_exact_base_with_only_explicit_lods_passes(self):
        result = validate_pair(self.before, self.after, ["same oriented triangles"], ["same oriented triangles"])
        self.assertTrue(result["base_triangles_unchanged"])

    def test_residual_internal_lod_is_rejected(self):
        self.after["generated_lod_entries"] = [1]
        with self.assertRaisesRegex(ValueError, "automatic internal index LODs"):
            validate_pair(self.before, self.after, [], [])

    def test_unrelated_import_setting_is_rejected(self):
        self.after["import_options"]["meshes/light_baking"] = 0
        with self.assertRaisesRegex(ValueError, "unrelated import setting"):
            validate_pair(self.before, self.after, [], [])

    def test_changed_winding_or_material_mapping_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "oriented base triangles changed"):
            validate_pair(self.before, self.after, ["original material triangles"], ["different material triangles"])

    def test_open_hull_does_not_gain_an_exception(self):
        self.after["imported"]["closed"] = False
        with self.assertRaisesRegex(ValueError, "not closed"):
            validate_pair(self.before, self.after, [], [])


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]], verbosity=2)
