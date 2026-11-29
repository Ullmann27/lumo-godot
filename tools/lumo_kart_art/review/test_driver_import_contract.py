"""Small transport-contract regressions; these are not geometry acceptance."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import build_driver_import_contract as contract


class ImportContractTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="lumo-import-contract-")
        self.folder = Path(self.temporary.name)
        self.root = self.folder / "project"
        self.relative = "assets/kart/production/meshy/unit.glb"
        self.source = self.root / self.relative
        self.source.parent.mkdir(parents=True)
        self.source.write_bytes(b"transport contract unit source; no engine result")
        self.config = Path(str(self.source) + ".import")
        self.config.write_text("[params]\nmeshes/force_disable_compression=true\nmeshes/generate_lods=false\n")
        path = "res://" + self.relative
        source_hash = contract.digest(self.source)
        config_hash = contract.digest(self.config)
        self.capture = {"engine": "4.6.3-test-fixture", "assets": [{
            "path": path, "source_sha256": source_hash,
            "import_configuration_sha256": config_hash,
            "import_options": {"meshes/force_disable_compression": True, "meshes/generate_lods": False},
            "meshes": [{"surfaces": [{"compressed_attributes": False,
                       "generated_lod_entries": 0, "render_buffer_bytes": 96}]}],
        }]}
        self.compression = {"engine": "4.6.3-test-fixture", "status": "EXACT_IMPORT_ALREADY_CLOSED",
                            "failures": [], "assets": [{"path": path, "source_sha256": source_hash}]}
        self.owner = {"engine": "4.6.3-test-fixture", "status": contract.OWNER_STATUS,
                      "failures": [], "assets": [{
            "path": path, "source_sha256": source_hash,
            "import_configuration_sha256": config_hash,
            "base_triangles_unchanged": True, "material_surface_identity_unchanged": True,
            "float32_positions_exact": True, "closed_before_and_after": True,
            "generated_lod_entries_after": [0], "render_base_buffer_bytes_after": 96,
            "render_base_buffer_bytes_before": 96,
        }]}
        self.paths = {name: self.folder / (name + ".json") for name in ("owner", "compression", "capture")}
        self.flush()

    def tearDown(self):
        self.temporary.cleanup()

    def flush(self):
        for name, value in (("capture", self.capture), ("compression", self.compression)):
            self.paths[name].write_text(json.dumps(value))
        self.owner["compression_cause_report_sha256"] = contract.digest(self.paths["compression"])
        self.owner["actual_capture_sha256"] = contract.digest(self.paths["capture"])
        self.paths["owner"].write_text(json.dumps(self.owner))

    def build(self):
        return contract.build(self.root, self.paths["owner"], self.paths["compression"], self.paths["capture"])

    def test_measured_files_are_bound(self):
        result = self.build()
        self.assertEqual(result["revision"], contract.REVISION)
        self.assertEqual(result["files"][0]["source_sha256"], contract.digest(self.source))
        self.assertEqual(result["files"][0]["sha256"], contract.digest(self.config))

    def test_linked_source_keeps_this_projects_import_file(self):
        external = self.folder / "same_source.glb"
        self.source.replace(external)
        Path(str(external) + ".import").write_text("unrelated source-project import")
        self.source.symlink_to(external)
        self.assertEqual(self.build()["files"][0]["sha256"], contract.digest(self.config))

    def test_changed_source_is_rejected(self):
        self.source.write_bytes(b"different candidate bytes")
        with self.assertRaisesRegex(ValueError, "Source GLB differs"):
            self.build()

    def test_changed_import_is_rejected(self):
        self.config.write_text(self.config.read_text() + "meshes/create_shadow_meshes=false\n")
        with self.assertRaisesRegex(ValueError, "Import configuration differs"):
            self.build()

    def test_changed_capture_binding_is_rejected(self):
        self.paths["capture"].write_text(json.dumps(self.capture) + "\n")
        with self.assertRaisesRegex(ValueError, "Actual import capture does not match"):
            self.build()

    def test_automatic_lod_flag_is_rejected(self):
        self.capture["assets"][0]["import_options"]["meshes/generate_lods"] = True
        self.flush()
        with self.assertRaisesRegex(ValueError, "authored-LOD ownership"):
            self.build()

    def test_actual_internal_lod_is_rejected(self):
        self.capture["assets"][0]["meshes"][0]["surfaces"][0]["generated_lod_entries"] = 1
        self.flush()
        with self.assertRaisesRegex(ValueError, "internal index LODs remain"):
            self.build()

    def test_missing_asset_or_failed_closure_is_rejected(self):
        saved = copy.deepcopy(self.owner)
        self.owner["assets"][0]["closed_before_and_after"] = False
        self.flush()
        with self.assertRaisesRegex(ValueError, "closed base surface"):
            self.build()
        self.owner = saved
        self.capture["assets"] = []
        self.flush()
        with self.assertRaisesRegex(ValueError, "Empty or duplicate"):
            self.build()


if __name__ == "__main__":
    result = unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(ImportContractTests))
    if result.wasSuccessful():
        print("[DriverImportContractTests] PASS", result.testsRun, flush=True)
    raise SystemExit(0 if result.wasSuccessful() else 1)
