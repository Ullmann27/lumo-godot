"""Blender regressions for mixed solid/panel authored clearance candidates.

blender -b -t 1 --python-exit-code 1 --python \
  tools/lumo_kart_art/review/test_authored_clearance_components.py
"""

import copy
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_tail_passage as builder
from gltf_mesh_geometry import StaticGLB
from verify_tail_fleet import components

ROOT = Path(__file__).resolve().parents[3]
BOX_FACES = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7),
             (0, 1, 5), (0, 5, 4), (3, 7, 6), (3, 6, 2),
             (0, 4, 7), (0, 7, 3), (1, 2, 6), (1, 6, 5)]


def box_points(scale):
    return np.asarray([(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
                       (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], dtype=float) * scale


def cutter(scale=0.25):
    return {"vertices": box_points(scale).tolist(), "faces": [list(face) for face in BOX_FACES],
            "planes": [[1, 0, 0, scale], [-1, 0, 0, scale], [0, 1, 0, scale],
                       [0, -1, 0, scale], [0, 0, 1, scale], [0, 0, -1, scale]]}


class GeometryFixture:
    def __init__(self, pieces):
        self.arrays = []
        self.document = {"materials": [{"name": "UnchangedExterior"}], "meshes": [{"primitives": []}]}
        for points, faces in pieces:
            points = np.asarray(points, dtype="<f4")
            normals = np.asarray([(0, 0, 1)] * len(points), dtype="<f4")
            uv = points[:, :2].copy()
            offset = len(self.arrays)
            self.arrays.extend((points, normals, uv, np.asarray(faces, dtype="<u4").reshape(-1)))
            self.document["meshes"][0]["primitives"].append({"material": 0,
                "attributes": {"POSITION": offset, "NORMAL": offset + 1, "TEXCOORD_0": offset + 2},
                "indices": offset + 3})

    def array(self, accessor, normalized=False):
        return self.arrays[accessor]


class AuthoredComponentTests(unittest.TestCase):
    def setUp(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.panel = ([(0.4, -0.2, 0.5), (0.8, -0.2, 0.5), (0.8, 0.2, 0.5), (0.4, 0.2, 0.5)],
                      [(0, 1, 2), (0, 2, 3)])

    def test_actual_kupferpfeil_far_lod_exposes_seven_original_open_panels(self):
        source = StaticGLB(ROOT / "assets/kart/production/fleet/kupferpfeil.glb")
        mesh = next(node["mesh"] for node in source.document["nodes"] if node.get("name") == "LOD2")
        rows = builder.authored_components(source, mesh)
        panels = [row for row in rows if not row["closed"]]
        self.assertEqual(len(panels), 7)
        self.assertTrue(all(row["source_triangles"] == 2 and row["boundary_edges"] == 4 for row in panels))

    def test_mixed_source_routes_only_closed_parts_to_solid_boolean(self):
        source = GeometryFixture([(box_points(1), BOX_FACES), self.panel])
        before = copy.deepcopy(source.document), [array.copy() for array in source.arrays]
        original = builder.finish_passage
        routes = []

        def observed(obj, cutters, liner, thin, bevel=0.002):
            routes.append(thin)
            if not thin:
                self.assertEqual(builder.mesh_topology(obj)["nonmanifold_edges"], 0)
            return original(obj, cutters, liner, thin, bevel)

        with patch.object(builder, "finish_passage", side_effect=observed):
            output, report = builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)
        self.assertEqual(routes, [False, True])
        self.assertEqual(report["source_open_panels"], 1)
        self.assertEqual(report["source_closed_components"], 1)
        self.assertLessEqual(max(report["vehicle_bounds_axis_change_m"]), 2e-6)
        self.assertEqual(len(output), 2)
        points, faces = [], []
        for part in output:
            offset = len(points)
            points.extend(Vector(point) for point in part["attributes"]["POSITION"])
            faces.extend(tuple(int(index) + offset for index in face)
                         for face in np.asarray(part["indices"]).reshape(-1, 3))
        self.assertTrue(all(row["closed"] for row in components(points, faces)))
        self.assertEqual(source.document, before[0])
        for actual, expected in zip(source.arrays, before[1]):
            np.testing.assert_array_equal(actual, expected)

    def test_fully_removed_component_requires_one_containing_convex_volume(self):
        source = GeometryFixture([(box_points(1), BOX_FACES), (box_points(0.1), BOX_FACES)])
        _, report = builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)
        removed = [row for row in report["components"] if row.get("output_triangles") == 0]
        self.assertEqual(len(removed), 1)
        self.assertEqual(removed[0]["fully_containing_clearance_volume"], 0)

    def test_complete_hull_deletion_is_rejected(self):
        source = GeometryFixture([(box_points(0.1), BOX_FACES)])
        with self.assertRaisesRegex(ValueError, "complete authored hull"):
            builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)

    def test_overlapping_solids_share_one_cut_instead_of_duplicate_caps(self):
        source = GeometryFixture([(box_points(1), BOX_FACES),
                                  (box_points(0.8) + np.asarray((0.3, 0.0, 0.0)), BOX_FACES)])
        independent = []
        for component in builder.authored_components(source, 0):
            subset = builder._AuthoredMeshSubset(source, 0, component["references"])
            parts, _ = builder.build_mesh(subset, 0, Matrix.Identity(4), cutter(), False,
                                          solid_rim_bevel_m=0.0)
            independent.extend(parts)
        with self.assertRaisesRegex(ValueError, "unchanged component verifier"):
            builder.strict_export_components(independent)
        output, report = builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)
        self.assertEqual(report["jointly_cut_original_closed_components"], 2)
        self.assertEqual(report["strict_export_topology"]["open_components"], 0)
        self.assertEqual(builder.strict_export_components(output)["open_components"], 0)

    def test_original_two_sided_paint_outside_cut_is_retained_without_boolean(self):
        paint = ([(2.0, -0.2, 0.5), (2.4, -0.2, 0.5), (2.2, 0.2, 0.5)],
                 [(0, 1, 2), (0, 2, 1)])
        source = GeometryFixture([(box_points(1), BOX_FACES), paint])
        original = builder.build_mesh
        submitted = []

        def observed(subset, *args, **kwargs):
            points = np.concatenate([subset.array(part["attributes"]["POSITION"])
                                     for part in subset.document["meshes"][0]["primitives"]])
            submitted.append(points)
            self.assertLess(float(points[:, 0].max()), 2.0)
            return original(subset, *args, **kwargs)

        with patch.object(builder, "build_mesh", side_effect=observed):
            output, report = builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)
        self.assertEqual(len(submitted), 1)
        self.assertEqual(report["unchanged_separated_components"], 1)
        copied = next(row for row in report["components"] if row.get("separation_witnesses"))
        self.assertEqual(copied["source_triangles"], copied["output_triangles"])
        self.assertEqual(len(copied["separation_witnesses"]), 1)
        exterior = next(part for part in output if part["material"] == 0)
        far = exterior["attributes"]["POSITION"][:, 0] >= 2.0
        for name, accessor in source.document["meshes"][0]["primitives"][1]["attributes"].items():
            np.testing.assert_array_equal(exterior["attributes"][name][far], source.array(accessor))
        triangles = exterior["attributes"]["POSITION"][np.asarray(exterior["indices"]).reshape(-1, 3)]
        actual = triangles[np.all(triangles[:, :, 0] >= 2.0, axis=1)]
        expected = np.asarray(paint[0], dtype="<f4")[np.asarray(paint[1])]
        np.testing.assert_array_equal(actual, expected)

    def test_outside_vertices_alone_do_not_prove_a_component_clear(self):
        points = box_points(1.0)
        self.assertTrue(np.all(np.max(np.abs(points), axis=1) > 0.25))
        self.assertIsNone(builder.separated_from_clearance(points, cutter()))

    def test_original_extent_can_shrink_only_inside_measured_clearance(self):
        source = GeometryFixture([(box_points(1), BOX_FACES)])
        volume = cutter(1.25)
        for point in volume["vertices"]:
            point[2] += 2.0
        for plane in volume["planes"]:
            plane[3] += plane[2] * 2.0
        output, report = builder.build_authored_components(source, 0, Matrix.Identity(4), volume, 0.0)
        points = np.concatenate([part["attributes"]["POSITION"] for part in output])
        self.assertAlmostEqual(float(points[:, 2].max()), 0.75, places=6)
        self.assertEqual(report["removed_extent_vertices_inside_measured_clearance"], 4)
        np.testing.assert_allclose(points.min(axis=0), [-1.0, -1.0, -1.0], atol=2e-6)
        np.testing.assert_allclose(points.max(axis=0)[:2], [1.0, 1.0], atol=2e-6)

    def test_accidental_shrink_outside_clearance_is_rejected(self):
        source = GeometryFixture([(box_points(1), BOX_FACES)])
        original = builder.build_mesh

        def corrupt_extent(*args, **kwargs):
            output, report = original(*args, **kwargs)
            for part in output:
                part["attributes"]["POSITION"][:, 0] *= 0.9
            return output, report

        with patch.object(builder, "build_mesh", side_effect=corrupt_extent):
            with self.assertRaisesRegex(ValueError, "bounds outside the measured clearance"):
                builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)

    def collinear_fixture(self, material_seam=False):
        points = list(box_points(1)) + [np.asarray((0.0, -1.0, -1.0))]
        faces = [(0, 2, 8), (8, 2, 1), (0, 8, 1)] + BOX_FACES[1:]
        mesh = bpy.data.meshes.new("ClosedCollinearLip")
        mesh.from_pydata(points, [], faces)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv = bm.loops.layers.uv.new("TEXCOORD_0")
        for face in bm.faces:
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
            if material_seam and face.calc_area() == 0.0:
                face.material_index = 1
        return bm, uv

    def test_collinear_lip_is_retriangulated_without_moving_corners_or_uvs(self):
        bm, uv = self.collinear_fixture()
        original = sorted(tuple(vertex.co) for vertex in bm.verts)
        self.assertEqual(builder.repair_collinear_export_faces(bm), 1)
        self.assertEqual(sorted(tuple(vertex.co) for vertex in bm.verts), original)
        self.assertTrue(all(edge.is_manifold for edge in bm.edges))
        for face in bm.faces:
            self.assertGreater(face.calc_area(), 1e-14)
            for loop in face.loops:
                np.testing.assert_allclose(tuple(loop[uv].uv), [loop.vert.co.x, loop.vert.co.z], atol=1e-7)
        bm.free()

    def test_collinear_repair_cannot_cross_a_material_boundary(self):
        bm, _ = self.collinear_fixture(material_seam=True)
        with self.assertRaisesRegex(ValueError, "no source-preserving collinear edge repair"):
            builder.repair_collinear_export_faces(bm)
        bm.free()

    def test_open_panel_cannot_expand_the_original_outer_fit(self):
        source = GeometryFixture([self.panel])
        with self.assertRaisesRegex(ValueError, "outer fit bounds"):
            builder.build_authored_components(source, 0, Matrix.Identity(4), cutter(), 0.0)

    def test_three_face_junction_is_rejected_instead_of_becoming_three_panels(self):
        source = GeometryFixture([([(0, 0, 0), (1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1)],
                                   [(0, 1, 2), (1, 0, 3), (0, 1, 4)])])
        with self.assertRaisesRegex(ValueError, "non-manifold component junction"):
            builder.authored_components(source, 0)

    def test_nonfinite_source_is_rejected(self):
        source = GeometryFixture([self.panel])
        source.arrays[0][0, 0] = float("nan")
        with self.assertRaisesRegex(ValueError, "Non-finite"):
            builder.authored_components(source, 0)

    def test_degenerate_source_is_rejected(self):
        source = GeometryFixture([([(0, 0, 0), (1, 0, 0), (2, 0, 0)], [(0, 1, 2)])])
        with self.assertRaisesRegex(ValueError, "Degenerate"):
            builder.authored_components(source, 0)


if __name__ == "__main__":
    unittest.main(argv=[__file__], verbosity=2)
