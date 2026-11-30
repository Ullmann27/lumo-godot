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


if __name__ == "__main__":
    unittest.main(verbosity=2)
