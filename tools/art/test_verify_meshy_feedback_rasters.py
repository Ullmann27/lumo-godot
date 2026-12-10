#!/usr/bin/env python3
"""Regression tests for feedback materials derived from the bound authored LOD0."""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest

from PIL import Image

import verify_meshy_feedback_rasters as verifier


class AuthoredFeedbackMaterialTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory(prefix="lumo-feedback-material-contract-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.resource = "res://assets/kart/production/fleet/example.glb"
        self.path = self.root / self.resource.removeprefix("res://")
        self.path.parent.mkdir(parents=True)
        self.design = {"design_id": "example", "shell_source": self.resource}
        self.document = {
            "asset": {"version": "2.0"},
            "nodes": [{"name": "LOD0", "mesh": 0}, {"name": "LOD1", "mesh": 1}],
            "meshes": [
                {"primitives": [{"material": 0}, {"material": 1}]},
                {"primitives": [{"material": 1}]},
            ],
            "materials": [{"name": "RearBrakeLens"}, {"name": "InsetCyanLens"},
                          {"name": "OrdinaryPaint"}],
        }

    def write_source(self, document: dict | None = None) -> dict:
        # This fixture isolates GLB material metadata; actual rendered geometry is
        # checked separately against the unchanged complete Medium artifact.
        data = json.dumps(document if document is not None else self.document).encode()
        data += b" " * ((-len(data)) % 4)
        raw = struct.pack("<5I", 0x46546C67, 2, 20 + len(data), len(data), 0x4E4F534A) + data
        self.path.write_bytes(raw)
        return {self.resource: {"bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}}

    def test_neon_is_required_when_used_by_original_lod0(self) -> None:
        source_files = self.write_source()
        names = verifier.authored_feedback_materials(self.root, self.design, source_files)
        self.assertEqual(names, {"RearBrakeLens", "InsetCyanLens"})
        verifier.require_mounted_materials([{"material": name} for name in names], names, "example", 0)
        for missing in sorted(names):
            with self.subTest(missing=missing), self.assertRaisesRegex(ValueError, "Mounted materials differ"):
                verifier.require_mounted_materials(
                    [{"material": name} for name in names if name != missing], names, "example", 0)
        with self.assertRaisesRegex(ValueError, "Mounted materials differ"):
            verifier.require_mounted_materials(
                [{"material": name} for name in names | {"UnknownLamp"}], names, "example", 0)

    def test_unused_and_other_lod_neon_slots_do_not_invent_lod0_geometry(self) -> None:
        self.document["meshes"][0]["primitives"] = [{"material": 0}, {"material": 2}]
        source_files = self.write_source()
        names = verifier.authored_feedback_materials(self.root, self.design, source_files)
        self.assertEqual(names, {"RearBrakeLens"})
        verifier.require_mounted_materials([{"material": "RearBrakeLens"}], names, "example", 2)
        with self.assertRaisesRegex(ValueError, "Mounted materials differ"):
            verifier.require_mounted_materials([], names, "example", 2)

    def test_brake_material_remains_mandatory_in_every_original(self) -> None:
        self.document["meshes"][0]["primitives"] = [{"material": 1}]
        source_files = self.write_source()
        with self.assertRaisesRegex(ValueError, "no brake material"):
            verifier.authored_feedback_materials(self.root, self.design, source_files)

    def test_raw_source_byte_and_size_changes_are_rejected(self) -> None:
        source_files = self.write_source()
        raw = self.path.read_bytes()
        self.path.write_bytes(raw[:-1] + bytes([raw[-1] ^ 1]))
        with self.assertRaisesRegex(ValueError, "source changed"):
            verifier.authored_feedback_materials(self.root, self.design, source_files)
        self.path.write_bytes(raw + b" ")
        with self.assertRaisesRegex(ValueError, "source changed"):
            verifier.authored_feedback_materials(self.root, self.design, source_files)

    def test_wrong_source_mapping_and_unsafe_design_id_are_rejected(self) -> None:
        source_files = self.write_source()
        for design in (
            {**self.design, "shell_source": "res://assets/kart/production/fleet/another.glb"},
            {**self.design, "design_id": "../example"},
        ):
            with self.subTest(design=design), self.assertRaises(ValueError):
                verifier.authored_feedback_materials(self.root, design, source_files)

    def test_missing_ambiguous_or_invalid_lod0_slots_fail_closed(self) -> None:
        cases = []
        document = copy.deepcopy(self.document); document["nodes"] = document["nodes"][1:]; cases.append(document)
        document = copy.deepcopy(self.document); document["nodes"].append(document["nodes"][0].copy()); cases.append(document)
        document = copy.deepcopy(self.document); document["nodes"][0]["mesh"] = -1; cases.append(document)
        document = copy.deepcopy(self.document); document["meshes"][0]["primitives"][0]["material"] = -1; cases.append(document)
        document = copy.deepcopy(self.document); document["meshes"][0]["primitives"][0]["material"] = True; cases.append(document)
        for index, document in enumerate(cases):
            with self.subTest(case=index), self.assertRaises(ValueError):
                verifier.authored_feedback_materials(self.root, self.design, self.write_source(document))


    def test_authored_family_requires_its_actual_lod_materials(self) -> None:
        self.document["meshes"][1]["primitives"] = [{"material": 0}]
        sources = self.write_source()
        self.assertEqual(verifier.authored_feedback_materials(self.root, self.design, sources, 1),
                         {"RearBrakeLens"})
        self.assertEqual(verifier.authored_feedback_materials(self.root, self.design, sources, 0),
                         {"RearBrakeLens", "InsetCyanLens"})
        for level in (2, -1, 3, True):
            with self.subTest(level=level), self.assertRaises(ValueError):
                verifier.authored_feedback_materials(self.root, self.design, sources, level)


class WholeFleetBindingTests(unittest.TestCase):
    def feedback(self, prepared: bool = False) -> dict:
        return {
            "binding_kind": "prepared_meshy" if prepared else "authored_surface",
            "source_lod": 0 if prepared else 2,
            "materials": ["InsetCyanLens", "RearBrakeLens"],
            "surface_bindings": [
                {"material": "RearBrakeLens", "carrier_surface": 0, "active_material_id": 123},
                {"material": "InsetCyanLens", "carrier_surface": 1, "active_material_id": 456},
            ],
            "brake_material_owner_id": 123,
            "unmounted": [],
            "mounts": [{"material": name, "vertex_count": 3, "skin_offset_m": 0.002}
                       for name in ("RearBrakeLens", "InsetCyanLens")] if prepared else [],
        }

    def check_binding(self, feedback: dict, prepared: bool = False) -> None:
        verifier.require_feedback_binding(feedback, {"RearBrakeLens", "InsetCyanLens"},
                                          {"design_id": "example", "meshy_source": "body.glb" if prepared else ""}, 2)

    def test_all_twenty_four_unique_families_are_required(self) -> None:
        entries = [{"design_id": str(i), "meshy_source": "body.glb" if i < 14 else ""} for i in range(24)]
        self.assertEqual(len(verifier.fleet_designs({"designs": entries})), 24)
        duplicate = copy.deepcopy(entries); duplicate[-1] = duplicate[0]
        wrong_family = copy.deepcopy(entries); wrong_family[-1]["meshy_source"] = "extra.glb"
        for invalid in (entries[:14], entries[:-1], entries + [entries[0]], duplicate, wrong_family):
            with self.subTest(count=len(invalid)), self.assertRaises(ValueError):
                verifier.fleet_designs({"designs": invalid})

    def test_authored_surfaces_keep_real_lod_and_private_owner_without_invented_mounts(self) -> None:
        original = self.feedback()
        self.check_binding(original)
        cases = []
        changed = copy.deepcopy(original); changed["source_lod"] = 0; cases.append(changed)
        changed = copy.deepcopy(original); changed["binding_kind"] = "prepared_meshy"; cases.append(changed)
        changed = copy.deepcopy(original); changed["mounts"] = self.feedback(True)["mounts"]; cases.append(changed)
        changed = copy.deepcopy(original); changed["materials"].pop(0); cases.append(changed)
        changed = copy.deepcopy(original); changed["surface_bindings"].pop(1); cases.append(changed)
        changed = copy.deepcopy(original); changed["surface_bindings"][0]["active_material_id"] = 999; cases.append(changed)
        changed = copy.deepcopy(original); changed["surface_bindings"][1]["carrier_surface"] = 0; cases.append(changed)
        changed = copy.deepcopy(original); changed["unmounted"] = [{"material": "RearBrakeLens"}]; cases.append(changed)
        changed = copy.deepcopy(original); changed["brake_material_owner_id"] = True; cases.append(changed)
        changed = copy.deepcopy(original); changed["brake_material_owner_id"] = 0; cases.append(changed)
        changed = copy.deepcopy(original); changed["surface_bindings"][1]["active_material_id"] = 0; cases.append(changed)
        for index, changed in enumerate(cases):
            with self.subTest(case=index), self.assertRaises(ValueError):
                self.check_binding(changed)

    def test_godot_refcounted_material_ids_are_negative_and_still_bound(self) -> None:
        # Actual capture 48616709228: every material id carries the RefCounted bit.
        godot = self.feedback()
        godot["surface_bindings"][0]["active_material_id"] = -9223371975584381151
        godot["surface_bindings"][1]["active_material_id"] = -9223371975584381000
        godot["brake_material_owner_id"] = -9223371975584381151
        self.check_binding(godot)
        disconnected = copy.deepcopy(godot)
        disconnected["brake_material_owner_id"] = -9223371975584381000
        with self.assertRaises(ValueError):
            self.check_binding(disconnected)

    def test_prepared_families_retain_strict_mount_and_offset_contract(self) -> None:
        original = self.feedback(True)
        self.check_binding(original, True)
        cases = []
        changed = copy.deepcopy(original); changed["mounts"] = []; cases.append(changed)
        changed = copy.deepcopy(original); changed["mounts"].pop(); cases.append(changed)
        changed = copy.deepcopy(original); changed["mounts"][0]["vertex_count"] = 2; cases.append(changed)
        changed = copy.deepcopy(original); changed["mounts"][0]["skin_offset_m"] = 0.003; cases.append(changed)
        changed = copy.deepcopy(original); changed["source_lod"] = 2; cases.append(changed)
        for index, changed in enumerate(cases):
            with self.subTest(case=index), self.assertRaises(ValueError):
                self.check_binding(changed, True)


class RearPixelGateTests(unittest.TestCase):
    """Synthetic pixels validate rejection rules; these are not production captures."""
    def pair(self, red: int, blue: int) -> tuple[Image.Image, Image.Image]:
        before = Image.new("RGB", (1280, 960), "black")
        after = before.copy()
        for index in range(red + blue):
            after.putpixel((201 + index % 4, 201 + index // 4), (8, 0, 0) if index < red else (0, 0, 8))
        return before, after

    def measure(self, before: Image.Image, after: Image.Image) -> dict:
        return verifier.measure_brake_response(before, after, [[200, 200, 220, 220]],
                                                [[200, 200, 220, 200, 200, 220]], "example", 0,
                                                "rear_three_quarter")

    def test_exact_existing_thresholds_are_retained(self) -> None:
        measured = self.measure(*self.pair(8, 8))
        self.assertEqual(measured["changed_pixels_in_brake_regions"], 16)
        self.assertEqual(measured["brighter_red_pixels"], 8)
        for red, blue in ((7, 9), (8, 7), (0, 0)):
            with self.subTest(red=red, blue=blue), self.assertRaisesRegex(ValueError, "No visible rear brake response"):
                self.measure(*self.pair(red, blue))

    def test_red_changes_outside_actual_brake_triangles_do_not_pass(self) -> None:
        before, after = self.pair(0, 16)
        for x in range(210, 220):
            for y in range(210, 220):
                after.putpixel((x, y), (255, 0, 0))
        # These red pixels are inside the rectangular region but outside the lamp triangle.
        with self.assertRaisesRegex(ValueError, "No visible rear brake response"):
            self.measure(before, after)

    def test_absent_or_nonfinite_projection_fails_closed(self) -> None:
        before, after = self.pair(8, 8)
        for triangles in ([], [[200, 200, float("nan"), 200, 200, 220]],
                          [[0, 0, 20, 0, 0, 20]]):
            with self.subTest(triangles=triangles), self.assertRaises(ValueError):
                verifier.measure_brake_response(before, after, [[200, 200, 220, 220]],
                                                triangles, "example", 0, "rear_three_quarter")


if __name__ == "__main__":
    unittest.main(verbosity=2)
