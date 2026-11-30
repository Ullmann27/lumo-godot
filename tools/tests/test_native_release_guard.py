"""Verify actual publication payload binding without live provider mutations."""

import copy
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest
import zipfile

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import require_native_release as release


class NativeReleaseTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.pck = self.root / "game.pck"
        self.pck.write_bytes(b"GDPC native PCK fixture")
        self.apk = self.root / "game.apk"
        with zipfile.ZipFile(self.apk, "w") as output:
            output.write(self.pck, "assets/lumo3d.pck")
            output.writestr("AndroidManifest.xml", b"actual fixture")
        self.commit = "1" * 40
        self.acceptance = {"status": "passed", "provider_status_verified": True, "source": {"commit": self.commit},
                           "artifacts": [{"kind": "pck", "sha256": release.gate.file_sha256(self.pck), "bytes": self.pck.stat().st_size, "source_commit": self.commit}]}

    def run_guard(self, acceptance=None):
        return release.verify_release_payload(acceptance or self.acceptance, self.commit, self.pck, self.apk, "a" * 64, lambda path, expected: expected)

    def test_actual_signed_payload_is_bound_to_native_acceptance(self):
        self.assertEqual(self.run_guard()["pck_sha256"], release.gate.file_sha256(self.pck))

    def test_missing_incomplete_or_stale_acceptance_blocks(self):
        for key, value in (("status", "failed"), ("provider_status_verified", False), ("source", {"commit": "2" * 40}), ("artifacts", [])):
            changed = copy.deepcopy(self.acceptance)
            changed[key] = value
            with self.subTest(key=key), self.assertRaises(release.gate.GateError):
                self.run_guard(changed)

    def test_changed_export_and_mismatched_embedded_pack_block(self):
        self.pck.write_bytes(b"GDPC changed pack")
        with self.assertRaises(release.gate.GateError):
            self.run_guard()
        self.acceptance["artifacts"][0].update(sha256=release.gate.file_sha256(self.pck), bytes=self.pck.stat().st_size)
        with self.assertRaises(release.gate.GateError):
            self.run_guard()

    def test_signature_is_rechecked_on_actual_apk(self):
        with self.assertRaises(release.gate.GateError):
            release.verify_release_payload(self.acceptance, self.commit, self.pck, self.apk, "a" * 64, lambda path, expected: "b" * 64)

    def test_archive_extraction_rejects_untrusted_member_paths(self):
        import json
        archive = self.root / "bad.zip"
        with zipfile.ZipFile(archive, "w") as output:
            output.writestr("provenance.json", json.dumps({"source_manifest": "../escape", "validation": {"checks": []}, "artifacts": []}))
            output.writestr("../escape", "bad")
        with self.assertRaises(release.gate.GateError):
            release.extract_proof(archive, "provenance.json", self.root / "proof")


if __name__ == "__main__":
    unittest.main()
