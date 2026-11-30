"""Transport and rejection fixtures; these tests do not render or accept art."""

from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile

import yaml
import read_fleet_evidence as reader


class FleetEvidenceReaderTests(unittest.TestCase):
    def fixture(self, root: Path) -> tuple[dict, dict[str, str], dict]:
        step = {"index": 0, "kind": "run", "run_sha256": "4" * 64}
        job = {"key": reader.JOB_KEY, "workflow": ".github/workflows/fleet.yml",
               "workflow_blob": "5" * 40, "steps": [step]}
        manifest = {"gitlab_project_id": "88341388", "product_commit": "a" * 40,
                    "product_tree": "b" * 40, "jobs": [job]}
        env = {"CI_PROJECT_ID": "88341388", "CI_PIPELINE_ID": "12345",
               "CI_JOB_ID": "67891", "CI_COMMIT_SHA": "c" * 40}
        result = {"schema_version": 1, "provider": "gitlab", "status": "passed",
                  "job": reader.JOB_KEY, "workflow": job["workflow"],
                  "workflow_blob": job["workflow_blob"], "product_commit": "a" * 40,
                  "product_tree": "b" * 40, "pipeline_id": "12345", "job_id": "67890",
                  "ci_harness_commit": "c" * 40,
                  "source_integrity": {"passed": True, "changes": []},
                  "steps": [{**step, "status": "passed"}]}
        proof_dir = root / "native-proof" / reader.JOB_KEY
        proof_dir.mkdir(parents=True)
        archive = proof_dir / "proof.zip"
        records = []
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
            for index, relative in enumerate(reader.IMAGE_NAMES):
                # Deliberately synthetic bytes: this exercises transport only.
                data = (f"synthetic image transport fixture {index}\n").encode()
                member = reader.PROOF_PREFIX + relative
                output.writestr(member, data)
                records.append({"path": member, "bytes": len(data),
                                "sha256": hashlib.sha256(data).hexdigest()})
            output.writestr("artifact-manifest.json", json.dumps(records))
            output.writestr("runner/source.json", json.dumps(result))
            output.writestr("result.json", json.dumps(result))
        self.rebind_archive(root, result)
        return manifest, env, result

    def rebind_archive(self, root: Path, result: dict) -> None:
        proof_dir = root / "native-proof" / reader.JOB_KEY
        archive = proof_dir / "proof.zip"
        result["archive"] = {"bytes": archive.stat().st_size, "sha256": reader.digest(archive)}
        (proof_dir / "result.json").write_text(json.dumps(result))

    def replace_member(self, root: Path, name: str, data: bytes) -> None:
        path = root / "native-proof" / reader.JOB_KEY / "proof.zip"
        with zipfile.ZipFile(path) as archive:
            members = [(info.filename, archive.read(info)) for info in archive.infolist()]
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
            for member, original in members:
                archive.writestr(member, data if member == name else original)

    def test_all_original_bytes_are_covered_once_and_no_acceptance_is_claimed(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest, env, _ = self.fixture(root)
            seen = []
            for group in range(reader.GROUP_COUNT):
                report, images = reader.read_group(root, manifest, env, group)
                self.assertLessEqual(report["original_bytes"], reader.MAX_IMAGE_PAYLOAD)
                self.assertFalse(report["reencoded"])
                self.assertFalse(report["renderer_executed"])
                self.assertFalse(report["visual_review_completed"])
                self.assertFalse(report["device_acceptance"])
                for relative, data, record in images:
                    self.assertEqual(hashlib.sha256(data).hexdigest(), record["sha256"])
                    seen.append(relative)
            self.assertEqual(seen, list(reader.IMAGE_NAMES))
            self.assertEqual(len(seen), 17)

    def test_foreign_pipeline_product_harness_failed_steps_and_dirty_source_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest, env, result = self.fixture(root)
            mutations = [
                ("pipeline_id", "old-pipeline"), ("product_commit", "d" * 40),
                ("product_tree", "e" * 40), ("ci_harness_commit", "f" * 40),
                ("job_id", env["CI_JOB_ID"]), ("status", "failed"),
                ("workflow_blob", "d" * 40), ("steps", []),
                ("source_integrity", {"passed": False, "changes": []}),
                ("source_integrity", {"passed": True, "changes": [{"path": "scripts/a.gd"}]}),
                ("steps", [{**result["steps"][0], "status": "failed"}]),
                ("steps", [{**result["steps"][0], "run_sha256": "0" * 64}]),
            ]
            for key, value in mutations:
                with self.subTest(field=key, value=value), self.assertRaises(ValueError):
                    reader.verify_identity({**result, key: value}, manifest, env)
            for key in ("CI_PIPELINE_ID", "CI_PROJECT_ID", "CI_COMMIT_SHA"):
                with self.subTest(environment=key), self.assertRaises(ValueError):
                    reader.verify_identity(result, manifest, {**env, key: "wrong"})

    def test_corrupt_archive_and_corrupt_image_rejected_independently(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest, env, result = self.fixture(root)
            archive_path = root / "native-proof" / reader.JOB_KEY / "proof.zip"
            original = archive_path.read_bytes()
            archive_path.write_bytes(original + b"corruption")
            with self.assertRaisesRegex(ValueError, "archive byte identity"):
                reader.read_group(root, manifest, env, 0)
            archive_path.write_bytes(original)
            name = reader.PROOF_PREFIX + reader.IMAGE_NAMES[0]
            with zipfile.ZipFile(archive_path) as archive:
                data = archive.read(name)
            self.replace_member(root, name, b"X" * len(data))
            self.rebind_archive(root, result)
            with self.assertRaisesRegex(ValueError, "image byte identity"):
                reader.read_group(root, manifest, env, 0)

    def test_nested_source_and_missing_original_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest, env, result = self.fixture(root)
            self.replace_member(root, "runner/source.json", json.dumps({**result, "job_id": "older"}).encode())
            self.rebind_archive(root, result)
            with self.assertRaisesRegex(ValueError, "Nested source evidence"):
                reader.read_group(root, manifest, env, 0)
            self.replace_member(root, "runner/source.json", json.dumps(result).encode())
            self.replace_member(root, "artifact-manifest.json", b"[]")
            self.rebind_archive(root, result)
            with self.assertRaisesRegex(ValueError, "Required original image"):
                reader.read_group(root, manifest, env, 0)

    def test_duplicate_unsafe_or_symlink_archive_members_rejected(self) -> None:
        for kind in ("duplicate", "traversal", "symlink"):
            with self.subTest(kind=kind), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                manifest, env, result = self.fixture(root)
                path = root / "native-proof" / reader.JOB_KEY / "proof.zip"
                with warnings.catch_warnings(), zipfile.ZipFile(path, "a") as archive:
                    warnings.simplefilter("ignore", UserWarning)
                    if kind == "duplicate":
                        archive.writestr("result.json", b"{}")
                    elif kind == "traversal":
                        archive.writestr("../escape", b"blocked")
                    else:
                        info = zipfile.ZipInfo("link")
                        info.create_system = 3
                        info.external_attr = 0o120777 << 16
                        archive.writestr(info, b"/tmp/elsewhere")
                self.rebind_archive(root, result)
                with self.assertRaises(ValueError):
                    reader.read_group(root, manifest, env, 0)

    def test_dynamic_groups_respect_budget_and_fail_when_bytes_cannot_fit(self) -> None:
        entries = {reader.PROOF_PREFIX + name: {"bytes": 120_000} for name in reader.IMAGE_NAMES}
        groups = reader.image_groups(entries)
        self.assertEqual(len(groups), 2)
        self.assertEqual([name for group in groups for name in group], list(reader.IMAGE_NAMES))
        self.assertTrue(all(sum(entries[reader.PROOF_PREFIX + name]["bytes"] for name in group)
                            <= reader.MAX_IMAGE_PAYLOAD for group in groups))
        for entry in entries.values():
            entry["bytes"] = reader.MAX_IMAGE_PAYLOAD
        with self.assertRaisesRegex(ValueError, "configured bounded"):
            reader.image_groups(entries)
        entries[reader.PROOF_PREFIX + reader.IMAGE_NAMES[0]]["bytes"] += 1
        with self.assertRaisesRegex(ValueError, "bounded size"):
            reader.image_groups(entries)

    def test_reader_ci_uses_only_normal_same_pipeline_artifacts_and_is_optional(self) -> None:
        root = Path(__file__).resolve().parents[2]
        document = yaml.safe_load((root / ".gitlab/ci/native-evidence.yml").read_text())
        job = document["evidence:fleet-original-images"]
        self.assertEqual(job["needs"], [{"job": "native:" + reader.JOB_KEY, "artifacts": True}])
        self.assertIs(job["allow_failure"], True)
        self.assertEqual(job["parallel"]["matrix"], [{"FLEET_REVIEW_GROUP": [str(i) for i in range(reader.GROUP_COUNT)]}])
        script = "\n".join(job["script"])
        self.assertNotIn("TOKEN", script)
        self.assertNotIn("curl", script)
        self.assertNotIn("http", script)
        native = yaml.safe_load((root / ".gitlab/ci/native-common.yml").read_text())[".native_base"]
        self.assertNotIn("allow_failure", native)
        full = yaml.safe_load((root / ".gitlab/ci/native-full.yml").read_text())
        self.assertIn("review", full["stages"])
        self.assertIn({"local": "/.gitlab/ci/native-evidence.yml"}, full["include"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
