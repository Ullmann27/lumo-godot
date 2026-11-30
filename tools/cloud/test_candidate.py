from __future__ import annotations
import contextlib
import fnmatch
import io
import itertools
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import yaml
import lumo_candidate as candidate


class CandidateContract(unittest.TestCase):
    def setUp(self):
        self.policy = candidate.read_json(candidate.ROOT / "ci/dual-platform-policy.json")

    def test_candidate_never_claims_either_required_provider(self):
        state = candidate.full_acceptance(self.policy)
        self.assertFalse(state["release_accepted"])
        self.assertEqual(state["status"], "blocked")
        self.assertEqual(state["required_providers"], ["github", "gitlab"])
        self.assertEqual({row["id"] for row in state["checks"]}, {row["id"] for row in self.policy["required_checks"]})
        self.assertTrue(all(row["github"] == row["gitlab"] == "not_supplied" for row in state["checks"]))

    def test_missing_capacity_is_blocked_without_calling_it_a_product_failure(self):
        reservation = {"disk_free_bytes": 100, "memory_available_bytes": 200}
        self.assertEqual(candidate.assess_resources({"disk_free_bytes": 100, "memory_available_bytes": 200}, reservation), [])
        self.assertEqual(candidate.assess_resources({"disk_free_bytes": 99, "memory_available_bytes": 200}, reservation)[0]["category"], "resource")
        self.assertEqual(candidate.assess_resources({"disk_free_bytes": 100, "memory_available_bytes": None}, reservation)[0]["category"], "infrastructure")

    def test_actual_release_kernel_rejects_the_candidate_schema(self):
        producer = candidate.load_existing_producer()
        with self.assertRaisesRegex(producer.provenance.GateError, "Unsupported provenance schema"):
            producer.provenance.validate_record({"schema": "game.native-candidate/v1", "release_accepted": False}, Path("unused"), self.policy, "github")

    def test_cgroup_memory_limit_is_honored(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "meminfo").write_text("MemTotal: 1000000 kB\nMemAvailable: 900000 kB\n")
            (root / "memory.max").write_text("200000000")
            (root / "memory.current").write_text("175000000")
            result = candidate.memory_observation(root / "meminfo", root)
            self.assertEqual(result["effective_available_bytes"], 25000000)

    def test_unknown_memory_is_not_invented(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            self.assertIsNone(candidate.memory_observation(root / "missing", root)["effective_available_bytes"])

    def test_explicit_budget_requires_reason_and_keeps_defaults_visible(self):
        config = candidate.read_json(candidate.ROOT / "ci/cloud/native-candidate.json")
        with self.assertRaisesRegex(ValueError, "recorded reason"):
            candidate.selected_budget(config, disk_mib=3072)
        with self.assertRaisesRegex(ValueError, "positive integer"):
            candidate.selected_budget(config, disk_mib=0, reason="Previously measured local candidate footprint")
        selected = candidate.selected_budget(config, disk_mib=3072, reason="Previously measured local candidate footprint")
        self.assertTrue(selected["override"])
        self.assertEqual(selected["disk_free_bytes"], 3072 * 1024 * 1024)
        self.assertEqual(selected["memory_available_bytes"], config["reservation"]["memory_available_bytes"])
        self.assertEqual(selected["default_disk_free_bytes"], config["reservation"]["disk_free_bytes"])

    def test_shared_filesystem_is_counted_once_with_combined_role_growth(self):
        observations = {role: {"device": "42", "free_bytes": 1000, "filesystem_type": "tmpfs", "ram_backed": True} for role in ("tools", "work", "output")}
        grouped = candidate.group_filesystems(observations, {"tools": 100, "work": 600, "output": 200})
        self.assertEqual(len(grouped), 1)
        self.assertEqual(grouped[0]["free_bytes"], 1000)
        self.assertEqual(grouped[0]["required_growth_bytes"], 900)
        self.assertTrue(grouped[0]["ram_backed"])
        observations["output"] = {"device": "7", "free_bytes": 150, "filesystem_type": "ext4", "ram_backed": False}
        grouped = candidate.group_filesystems(observations, {"tools": 100, "work": 600, "output": 200})
        self.assertEqual(len(grouped), 2)
        self.assertEqual(next(row for row in grouped if row["device"] == "7")["required_growth_bytes"], 200)

    def test_custom_work_and_tools_locations_preserve_provider_defaults(self):
        producer = candidate.load_existing_producer()
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            basic = {"checkout_root": str(root)}
            engine, work, exported, profile = producer.export_locations(basic)
            self.assertEqual(work, root / ".native-ci")
            self.assertEqual(engine, root / ".native-tools/bin" / producer.run_job.ENGINE_NAME)
            self.assertEqual(exported, work / "pck-export")
            self.assertEqual(profile, work / "pck-profile")
            custom = {**basic, "candidate_work_root": str(root / "fresh"), "candidate_tools_root": str(root / "tools")}
            engine, work, exported, profile = producer.export_locations(custom)
            self.assertEqual(work, root / "fresh")
            self.assertEqual(engine, root / "tools/bin" / producer.run_job.ENGINE_NAME)
            self.assertFalse(work.exists())
            with self.assertRaisesRegex(producer.provenance.GateError, "provider acceptance"):
                producer.export_locations({**custom, "execution_provider": "github"})
            with self.assertRaisesRegex(producer.provenance.GateError, "absolute"):
                producer.export_locations({**basic, "candidate_work_root": "relative"})
            work.mkdir()
            with self.assertRaisesRegex(producer.provenance.GateError, "existing candidate work"):
                producer.export_locations(custom)

    def test_distinct_ram_filesystems_cannot_each_spend_the_same_process_memory(self):
        gib = 1024 ** 3
        observations = {
            "tools": {"device": "7", "free_bytes": 2 * gib, "filesystem_type": "ext4", "ram_backed": False},
            "work": {"device": "40", "free_bytes": 3 * gib, "filesystem_type": "tmpfs", "ram_backed": True},
            "output": {"device": "41", "free_bytes": 3 * gib, "filesystem_type": "tmpfs", "ram_backed": True},
        }
        grouped = candidate.group_filesystems(observations, {"tools": gib, "work": 2 * gib, "output": 2 * gib})
        self.assertTrue(all(row["free_bytes"] >= row["required_growth_bytes"] for row in grouped))
        plan = candidate.memory_requirement({"memory_available_bytes": 4 * gib}, grouped)
        self.assertEqual(plan["total_required_available_bytes"], 8 * gib)
        blockers = candidate.assess_resources({"memory_available_bytes": 6 * gib}, {"memory_available_bytes": plan["total_required_available_bytes"]})
        self.assertEqual(blockers[0]["category"], "resource")
        self.assertEqual(blockers[0]["required_bytes"], 8 * gib)
        with self.assertRaisesRegex(ValueError, "grouped once"):
            candidate.memory_requirement({"memory_available_bytes": 4 * gib}, grouped + [grouped[0]])

    def test_filesystem_probe_uses_actual_existing_ancestor_without_creating_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "new" / "unused"
            value = candidate.filesystem_observation(path)
            self.assertFalse(path.exists())
            self.assertEqual(value["device"], str(Path(temporary).stat().st_dev))
            self.assertGreater(value["free_bytes"], 0)

    def test_source_output_and_tools_must_not_overlap(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            with self.assertRaisesRegex(ValueError, "non-overlapping"):
                candidate.doctor(work_directory=root / "work", tools_directory=root / "work/tools", output_directory=root / "out")

    def test_provider_labels_are_not_acceptance_identities(self):
        self.assertEqual(candidate.environment_name({"RENDER": "true"}), "render")
        self.assertEqual(candidate.environment_name({"CLAUDE_CODE_REMOTE": "true"}), "claude-code-cloud")
        self.assertEqual(candidate.environment_name({"GITHUB_ACTIONS": "true"}), "github-candidate")
        self.assertEqual(candidate.environment_name({"GITLAB_CI": "true"}), "gitlab-candidate")

    def test_failure_categories_require_observed_evidence(self):
        cases = {"No space left on device": "resource", "ci_quota_exceeded": "quota",
                 "HTTP Error 403: Forbidden": "authentication", "Could not resolve host": "network",
                 "error while loading shared libraries": "infrastructure", "Tracked source differs from HEAD": "source-integrity",
                 "SCRIPT ERROR: runtime failure": "product", "ObjectDB instances leaked at exit": "product", "exit 137": "unclassified"}
        for message, category in cases.items():
            with self.subTest(message=message):
                result = candidate.classify_failure(message)
                self.assertEqual(result["category"], category)
                if category in {"product", "source-integrity", "unclassified"}:
                    self.assertFalse(result["alternative_environment_may_help"])

    def test_resource_blocker_never_starts_the_engine(self):
        with tempfile.TemporaryDirectory() as temporary:
            observed = {"blockers": [{"category": "resource", "code": "disk"}], "environment": "local-or-other-runner"}
            with patch.object(candidate, "doctor", return_value=observed), patch.object(candidate, "load_existing_producer") as producer:
                result = candidate.build_pck("a" * 40, Path(temporary) / "proof")
            producer.assert_not_called()
            self.assertEqual(result["status"], "blocked")
            self.assertFalse(result["minimum_runtime"]["executed"])
            self.assertFalse(result["release_accepted"])

    def test_environment_symptom_cannot_hide_an_explicit_product_failure(self):
        for log in ("SCRIPT ERROR: failed to load; No such file or directory", "ObjectDB instances leaked at exit\nNo space left on device"):
            with self.subTest(log=log):
                result = candidate.classify_failure("Godot command did not complete", log)
                self.assertEqual(result["category"], "product")
                self.assertGreaterEqual(len(result["observed_causes"]), 2)
                self.assertFalse(result["alternative_environment_may_help"])

    def test_wrong_requested_commit_never_starts_the_engine(self):
        with tempfile.TemporaryDirectory() as temporary:
            observed = {"blockers": [], "environment": "local-or-other-runner"}
            with patch.object(candidate, "doctor", return_value=observed), patch.object(candidate, "git", return_value="b" * 40), patch.object(candidate, "load_existing_producer") as producer:
                result = candidate.build_pck("a" * 40, Path(temporary) / "proof")
            producer.assert_not_called()
            self.assertEqual(result["failure"]["category"], "source-integrity")

    def test_budget_selection_is_bound_to_the_actual_environment_record(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "proof"
            reservation = {"override": True, "reason": "Explicit local candidate workspace reservation", "disk_free_bytes": 1024}
            observed = {"blockers": [{"category": "resource", "code": "disk"}], "environment": "local-or-other-runner", "reservation": reservation}
            with patch.object(candidate, "doctor", return_value=observed):
                result = candidate.build_pck("a" * 40, output)
            self.assertEqual(result["resource_reservation"], reservation)
            self.assertEqual(result["environment_evidence"]["sha256"], candidate.digest(output / "environment.json"))
            self.assertEqual(result["environment_evidence"]["bytes"], (output / "environment.json").stat().st_size)
            self.assertFalse(result["release_accepted"])

    def test_existing_output_is_preserved(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "original").write_text("retain")
            with self.assertRaisesRegex(ValueError, "existing"):
                candidate.build_pck("a" * 40, output)
            self.assertEqual((output / "original").read_text(), "retain")

    def test_abbreviated_commit_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "40-character"):
            candidate.build_pck("76d7f0ab8", Path("unused"))

    def test_package_binds_actual_bytes_and_never_accepts_a_release(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            pack = output / "lumo3d.pck"
            pack.write_bytes(b"GDPC unit fixture only")
            for name in ("source-files.json", "build-dependencies.json", "environment.json"):
                (output / name).write_text("{}\n")
            (output / "checks").mkdir()
            record = {"schema": "game.native-candidate/v1", "source": {"commit": "a" * 40, "tree": "b" * 40},
                      "engine": self.policy["engine"], "release_accepted": False, "full_acceptance": candidate.full_acceptance(self.policy)}
            result = {"pck_sha256": candidate.digest(pack), "pck_bytes": pack.stat().st_size, "status": "passed", "executed": True,
                      "return_code": 0, "fresh_checkout": True, "fresh_import": True, "source_commit": "a" * 40, "source_tree": "b" * 40}
            candidate.package_candidate(output, record, result)
            self.assertEqual(record["status"], "candidate_available")
            self.assertFalse(record["release_accepted"])
            sidecar = json.loads((output / "lumo_game_source.json").read_text())
            self.assertEqual(sidecar["repository"], "https://github.com/Ullmann27/lumo-godot.git")
            for field in ("source_sidecar", "source_manifest"):
                bound = output / record[field]["path"]
                self.assertEqual(record[field]["sha256"], candidate.digest(bound))
                self.assertEqual(record[field]["bytes"], bound.stat().st_size)
            with zipfile.ZipFile(output / "runtime-proof.zip") as archive:
                self.assertNotIn("lumo3d.pck", archive.namelist())
                self.assertFalse(json.loads(archive.read("candidate.json"))["release_accepted"])
            for line in (output / "SHA256SUMS").read_text().splitlines():
                expected, name = line.split("  ")
                self.assertEqual(candidate.digest(output / name), expected)
            pack.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "bytes changed"):
                candidate.package_candidate(output, record, result)

    def test_incomplete_minimum_cannot_be_packaged(self):
        with self.assertRaisesRegex(ValueError, "successful exact-source"):
            candidate.package_candidate(Path("unused"), {"source": {"commit": "a" * 40, "tree": "b" * 40}}, {"status": "passed"})

    def test_full_acceptance_reaches_the_current_integration_without_building_checkpoints(self):
        # BaseLoader preserves GitHub's `on` key instead of YAML 1.1 boolean conversion.
        workflow = yaml.load((candidate.ROOT / ".github/workflows/dual-platform-acceptance.yml").read_text(), Loader=yaml.BaseLoader)
        events = workflow["on"]
        self.assertIn("workflow_dispatch", events)
        push = events["push"]
        self.assertNotIn("paths", push)
        self.assertNotIn("paths-ignore", push)
        self.assertNotIn("branches-ignore", push)
        branches = push["branches"]
        for ref in ("integration/lumo-geometry-cloud-20261130", "integration/lumo-consolidated-review", "integration/lumo-dual-platform-review"):
            with self.subTest(ref=ref):
                self.assertTrue(any(fnmatch.fnmatchcase(ref, pattern) for pattern in branches))
        for ref in ("main", "checkpoint/lumo-cloud-layout-20261130", "checkpoint/lumo-full-ci-trigger-20261130", "feature/lumo-test", "integration/lumo-geometry-cloud-unreviewed"):
            with self.subTest(ref=ref):
                self.assertFalse(any(fnmatch.fnmatchcase(ref, pattern) for pattern in branches))

    def test_required_job_rejects_skipped_cancelled_failed_and_missing_results(self):
        workflow = yaml.safe_load((candidate.ROOT / ".github/workflows/dual-platform-acceptance.yml").read_text())
        gate = workflow["jobs"]["acceptance-gate"]
        self.assertEqual(gate["if"], "${{ always() }}")
        self.assertEqual(set(gate["needs"]), {"plan", "native", "acceptance-proof"})
        script = gate["steps"][0]["run"].split("\n", 1)[1].rsplit("PYGATE", 1)[0]
        for states in itertools.product(("success", "failure", "cancelled", "skipped"), repeat=3):
            values = {key: {"result": state} for key, state in zip(gate["needs"], states)}
            with self.subTest(states=states), patch.dict(os.environ, {"REQUIRED_RESULTS": json.dumps(values)}), contextlib.redirect_stdout(io.StringIO()):
                if all(state == "success" for state in states):
                    exec(compile(script, "actual acceptance-gate", "exec"), {})
                else:
                    with self.assertRaises(SystemExit):
                        exec(compile(script, "actual acceptance-gate", "exec"), {})
        with patch.dict(os.environ, {"REQUIRED_RESULTS": "{}"}), self.assertRaises(SystemExit):
            exec(compile(script, "actual acceptance-gate", "exec"), {})

    def test_blueprint_has_no_paid_resource_or_automatic_build_trigger(self):
        blueprint = yaml.safe_load((candidate.ROOT / "render.yaml").read_text())
        self.assertEqual(set(blueprint), {"previews", "services"})
        self.assertEqual(blueprint["previews"], {"generation": "off"})
        self.assertEqual(len(blueprint["services"]), 1)
        service = blueprint["services"][0]
        self.assertEqual(service["runtime"], "static")
        self.assertEqual(service["autoDeployTrigger"], "off")
        self.assertEqual(service["repo"], "https://github.com/Ullmann27/lumo-godot")
        self.assertTrue({"disk", "plan", "schedule", "startCommand", "envVars"}.isdisjoint(service))

    def test_engine_matches_the_existing_reviewed_bootstrap(self):
        config = candidate.read_json(candidate.ROOT / "ci/cloud/native-candidate.json")
        original = (candidate.ROOT / "ci/dual_native/bootstrap.sh").read_text()
        for value in (config["engine_archive_url"], config["engine_archive_sha256"], config["engine_binary"], self.policy["engine"]["version"], self.policy["engine"]["binary_sha256"]):
            self.assertIn(value, original)


if __name__ == "__main__":
    unittest.main()
