import copy
import json
from pathlib import Path
import tempfile
import unittest

from snapshot_contract import ENGINE_SHA256, ENGINE_VERSION, file_record, sha256, validate_supervised_snapshot


class SnapshotContractTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "scene").mkdir()
        (self.root / "authoring").mkdir()
        self.commit = "1" * 40
        self.pck = "2" * 64
        for name in ("export_action_snapshot.gd", "scene_snapshot.gd", "action_storyboard.gd"):
            (self.root / "authoring" / name).write_text("test fixture " + name)
        (self.root / "scene/original-scene.glb").write_bytes(b"fixture glb bytes, never an engine run")
        self.write("scene/capture.json", {"test_fixture": True})
        self.write("native-source-files.json", [])
        self.write("native-source.json", {"revision": self.commit, "pck_sha256": self.pck, "bytes": 12})
        self.write("native-candidate.json", {
            "schema": "game.native-candidate/v1", "source": {"repository": "Ullmann27/lumo-godot", "commit": self.commit},
            "source_sidecar": file_record(self.root / "native-source.json", self.root),
            "source_manifest": file_record(self.root / "native-source-files.json", self.root),
            "artifact": {"kind": "pck", "sha256": self.pck, "source_commit": self.commit, "bytes": 12},
        })
        (self.root / "capture.log").write_text("[KartActionCapture] SAMPLE track=windwerk_3000 frames=1\n")
        self.snapshot = {
            "schema": "lumo.kart-cpu-snapshot/v1", "source_commit_argument": self.commit,
            "section": 0, "frame": 66, "track": "windwerk_3000", "failures": [],
            "nonmesh_visual_nodes_not_transferred": [], "native_raster_equivalent": False,
            "complete_film_accepted": False, "actual_skinned_vertices": 56229, "mesh_instances": 3,
            "glb_sha256": sha256(self.root / "scene/original-scene.glb"),
            "exporter_sha256": sha256(self.root / "authoring/export_action_snapshot.gd"),
            "transfer_sha256": sha256(self.root / "authoring/scene_snapshot.gd"),
            "storyboard_sha256": sha256(self.root / "authoring/action_storyboard.gd"),
        }
        self.write("scene/snapshot.json", self.snapshot)
        self.receipt = {
            "schema": "lumo.kart-cpu-snapshot-execution/v1", "status": "captured", "exit_code": 0,
            "timed_out": False, "failures": [], "product_commit": self.commit, "pck_sha256": self.pck,
            "engine": {"version": ENGINE_VERSION, "sha256": ENGINE_SHA256}, "section": 0, "frame": 66,
            "full_film_accepted": False, "native_raster_equivalent": False,
        }
        self.rebind()

    def write(self, name, data):
        (self.root / name).write_text(json.dumps(data))

    def rebind(self):
        self.receipt["files"] = [file_record(path, self.root) for path in sorted(self.root.rglob("*"))
                                 if path.is_file() and path.name != "execution.json"]
        self.write("execution.json", self.receipt)

    def test_bound_fixture_is_accepted_only_as_snapshot(self):
        receipt, _, _ = validate_supervised_snapshot(self.root)
        self.assertIs(receipt["full_film_accepted"], False)

    def test_exit_zero_and_empty_failures_do_not_hide_real_engine_error(self):
        log = self.root / "capture.log"
        log.write_text(log.read_text() + "ERROR: Triangulation failed.\n")
        self.rebind()
        with self.assertRaisesRegex(ValueError, "Real engine diagnostics"):
            validate_supervised_snapshot(self.root)

    def test_warning_and_leak_are_rejected(self):
        for message in ("WARNING: ObjectDB instances leaked at exit.", "ERROR: 4 resources still in use at exit."):
            with self.subTest(message=message):
                (self.root / "capture.log").write_text("[KartActionCapture] SAMPLE track=windwerk_3000 frames=1\n" + message)
                self.rebind()
                with self.assertRaises(ValueError):
                    validate_supervised_snapshot(self.root)

    def test_post_capture_glb_change_is_rejected(self):
        (self.root / "scene/original-scene.glb").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "Artifact changed"):
            validate_supervised_snapshot(self.root)

    def test_rebound_log_without_completion_is_rejected(self):
        (self.root / "capture.log").write_text("Godot started, no completion\n")
        self.rebind()
        with self.assertRaisesRegex(ValueError, "unique actual capture"):
            validate_supervised_snapshot(self.root)

    def test_timeout_and_failure_cannot_be_relabelled_by_snapshot(self):
        for change in ({"timed_out": True}, {"exit_code": 1}, {"status": "failed"}):
            with self.subTest(change=change):
                value = copy.deepcopy(self.receipt)
                value.update(change)
                self.write("execution.json", value)
                with self.assertRaisesRegex(ValueError, "execution did not pass"):
                    validate_supervised_snapshot(self.root)

    def test_source_revision_mismatch_is_rejected(self):
        self.snapshot["source_commit_argument"] = "3" * 40
        self.write("scene/snapshot.json", self.snapshot)
        self.rebind()
        with self.assertRaisesRegex(ValueError, "source_commit_argument"):
            validate_supervised_snapshot(self.root)

    def test_missing_and_duplicate_proof_bindings_are_rejected(self):
        for rows in (self.receipt["files"][1:], self.receipt["files"] + [self.receipt["files"][0]]):
            value = copy.deepcopy(self.receipt)
            value["files"] = rows
            self.write("execution.json", value)
            with self.assertRaises(ValueError):
                validate_supervised_snapshot(self.root)

    def test_artifact_symlink_is_rejected(self):
        source = self.root / "scene/original-scene.glb"
        outside = self.root.parent / (self.root.name + "-external")
        outside.write_bytes(source.read_bytes())
        self.addCleanup(outside.unlink)
        source.unlink()
        source.symlink_to(outside)
        with self.assertRaisesRegex(ValueError, "symlink"):
            validate_supervised_snapshot(self.root)

    def test_old_unsupervised_export_is_not_renderable(self):
        (self.root / "execution.json").unlink()
        with self.assertRaises(FileNotFoundError):
            validate_supervised_snapshot(self.root)


if __name__ == "__main__":
    unittest.main()
