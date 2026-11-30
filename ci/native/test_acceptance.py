"""Negative execution/provenance fixtures; these never claim Godot acceptance."""
from __future__ import annotations

import copy
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import yaml

import acceptance
import run_native as native


IDENTITY = {"provider": "github", "pipeline_id": "1234", "ci_harness_commit": "a" * 40,
            "product_commit": "a" * 40, "product_tree": "b" * 40}
JOB = {"key": "synthetic-command", "workflow": ".github/workflows/fixture.yml", "workflow_blob": "c" * 40,
       "matrix": {}, "steps": [{"index": 0, "kind": "run", "run_sha256": "d" * 64, "condition": None}]}


def good_result():
    return {**IDENTITY, "job": JOB["key"], "workflow": JOB["workflow"], "workflow_blob": JOB["workflow_blob"],
            "status": "passed", "source_integrity": {"passed": True, "changes": []},
            "source_inventory": {"commit": IDENTITY["product_commit"], "tree": IDENTITY["product_tree"],
                                 "files_sha256": "e" * 64, "resources_sha256": "f" * 64, "dependencies_sha256": "0" * 64},
            "archive": {"bytes": 15, "sha256": "5" * 64},
            "steps": [{**JOB["steps"][0], "status": "passed", "exit_code": 0, "timed_out": False, "log_sha256": "1" * 64}]}


def receipt(result):
    return {**IDENTITY, "schema_version": 1, "job": JOB["key"], "status": "passed", "executed": True,
            "result": result, "archive": result["archive"],
            "result_sha256": hashlib.sha256((json.dumps(result, indent=2, ensure_ascii=False) + "\n").encode()).hexdigest()}


class AcceptanceContracts(unittest.TestCase):
    def test_actual_result_requires_identity_all_steps_success_and_integrity(self):
        acceptance.validate_result(good_result(), JOB, IDENTITY)
        mutations = [
            lambda x: x.update(status="failed"),
            lambda x: x.update(provider="gitlab"),
            lambda x: x.update(pipeline_id="1233"),
            lambda x: x.update(product_commit="9" * 40),
            lambda x: x.update(workflow_blob="9" * 40),
            lambda x: x.update(steps=[]),
            lambda x: x["steps"][0].update(status="skipped"),
            lambda x: x["steps"][0].update(exit_code=7),
            lambda x: x["steps"][0].update(timed_out=True),
            lambda x: x["steps"][0].pop("log_sha256"),
            lambda x: x["source_integrity"].update(changes=[{"path": "scripts/test.gd"}]),
            lambda x: x.pop("source_inventory"),
        ]
        for mutate in mutations:
            value = good_result(); mutate(value)
            with self.assertRaises(ValueError):
                acceptance.validate_result(value, JOB, IDENTITY)

    def test_incomplete_results_never_become_passed_and_host_is_explicitly_blocked(self):
        plan = {"jobs": [JOB], "checks": {
            "full-native": {"jobs": [JOB["key"]]},
            "profile-save-rewards": {"jobs": [JOB["key"]], "external_requirement": "Actual Android host required"}}}
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            checks, _, artifacts = acceptance.collect_checks(plan, root, IDENTITY)
            self.assertEqual({row["status"] for row in checks}, {"failed"})
            self.assertEqual(artifacts, [])
            native.write_json(root / "native-receipts" / JOB["key"] / "receipt.json", receipt(good_result()))
            checks, _, _ = acceptance.collect_checks(plan, root, IDENTITY)
            self.assertEqual(checks[0]["status"], "passed")
            self.assertEqual(checks[1]["status"], "blocked")
            self.assertFalse(checks[1]["executed"])
            self.assertIsNone(checks[1]["return_code"])

    def test_receipt_tampering_and_source_or_run_reuse_are_rejected(self):
        plan = {"jobs": [JOB], "checks": {"full-native": {"jobs": [JOB["key"]]}}}
        mutations = [lambda x: x.update(pipeline_id="1233"),
                     lambda x: x.update(product_tree="9" * 40),
                     lambda x: x.update(result_sha256="9" * 64),
                     lambda x: x.update(archive={"sha256": "9" * 64}),
                     lambda x: x.update(executed=False)]
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for mutate in mutations:
                value = receipt(good_result()); mutate(value)
                native.write_json(root / "native-receipts" / JOB["key"] / "receipt.json", value)
                checks, _, _ = acceptance.collect_checks(plan, root, IDENTITY)
                self.assertEqual(checks[0]["status"], "failed")

    def test_actual_pack_bytes_are_required_after_export_and_boot(self):
        plan = {"jobs": [JOB], "checks": {"pck-export-boot": {"jobs": [JOB["key"]], "required_pck_member": "pack"}}}
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); directory = root / "native-receipts" / JOB["key"]
            value = receipt(good_result())
            payload = b"GDPCsynthetic pack fixture; no real game acceptance"
            value["pck"] = {"path": "pack.pck", "bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest()}
            native.write_json(directory / "receipt.json", value)
            checks, _, _ = acceptance.collect_checks(plan, root, IDENTITY)
            self.assertEqual(checks[0]["status"], "failed")
            (directory / "pack.pck").write_bytes(payload)
            checks, _, artifacts = acceptance.collect_checks(plan, root, IDENTITY)
            self.assertEqual(checks[0]["status"], "passed"); self.assertEqual(len(artifacts), 1)
            (directory / "pack.pck").write_bytes(payload + b"changed")
            checks, _, _ = acceptance.collect_checks(plan, root, IDENTITY)
            self.assertEqual(checks[0]["status"], "failed")

    def test_all_tracked_source_changes_including_ci_and_docs_fail(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            for name in ("ci/config.json", "docs/source.md", "scripts/probe.gd"):
                path = root / name; path.parent.mkdir(exist_ok=True); path.write_text("original\n")
            subprocess.run(["git", "-C", str(root), "add", "."], check=True)
            subprocess.run(["git", "-C", str(root), "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "commit", "-qm", "synthetic fixture"], check=True)
            self.assertTrue(native.check_source(root)["passed"])
            for name in ("ci/config.json", "docs/source.md", "scripts/probe.gd"):
                path = root / name; path.write_text("changed\n")
                self.assertFalse(native.check_source(root)["passed"])
                path.write_text("original\n")

    def test_current_workflow_commands_are_bound_parseable_and_keep_fleet_deadlines(self):
        plan = acceptance.load_plan()
        self.assertEqual(len(plan["jobs"]), 42)
        self.assertEqual(len(plan["checks"]), 12)
        self.assertEqual(len(plan["legacy_required_jobs"]), 30)
        self.assertEqual(set(plan["checks"]["full-native"]["jobs"]), {j["key"] for j in plan["jobs"]})
        count = 0
        for job in plan["jobs"]:
            path = acceptance.HERE / "workflows" / (Path(job["workflow"]).name + ".txt")
            if not path.exists():
                path = acceptance.HERE.parents[1] / job["workflow"]
            definition = native.workflow_definition(path, job)
            self.assertEqual(job["source_timeout_minutes"], definition["timeout-minutes"])
            self.assertGreaterEqual(job["job_timeout_minutes"], job["source_timeout_minutes"])
            context = {"github.event.pull_request.head.sha || github.sha": "a" * 40, "github.sha": "a" * 40,
                       "github.run_id": "1234", "github.run_attempt": "1", "github.workspace": "/tmp/fixture",
                       "runner.temp": "/tmp/fixture/temp", "matrix.probe": job["matrix"].get("probe", "")}
            context.update({"matrix." + k: str(v) for k,v in job["matrix"].items()})
            context.update({"steps." + s["id"] + ".outcome": "success" for s in definition["steps"] if s.get("id")})
            for step,bound in zip(definition["steps"],job["steps"]):
                self.assertEqual(acceptance.classify_step(step), bound["kind"])
                if bound["kind"] == "run":
                    native.condition_applies(step.get("if"), job["matrix"], False)
                    script,_ = native.adapt_script(step["run"], context)
                    completed = subprocess.run(["bash", "-n"], input=script, text=True, capture_output=True)
                    self.assertEqual(completed.returncode, 0, (job["key"], completed.stderr))
                    self.assertNotIn("continue-on-error", step)
                    count += 1
        self.assertGreater(count, 170)
        fleet = native.find_job(plan, "lumo-nextgen-fleet-review")
        self.assertEqual(fleet["source_timeout_minutes"], 25)
        fleet_path = acceptance.HERE / "workflows/lumo-nextgen-fleet-review.yml.txt"
        if not fleet_path.exists(): fleet_path = acceptance.HERE.parents[1] / fleet["workflow"]
        text = fleet_path.read_text()
        self.assertIn("timeout 600s xvfb-run", text)
        self.assertIn("FEEDBACK PASS captures=288", text)
        self.assertIn("report['schema_version'] == 4", text)

    def test_github_checkout_and_aggregation_preserve_real_source_identity(self):
        root = acceptance.HERE.parents[1]
        workflow = yaml.safe_load((root / ".github/workflows/dual-platform-acceptance.yml").read_text())
        self.assertNotIn("allow_failure", workflow["jobs"]["native"])
        for job in workflow["jobs"].values():
            for step in job.get("steps", []):
                if step.get("uses") == "actions/checkout@v4":
                    self.assertEqual(step["with"]["ref"], "${{ github.event.pull_request.head.sha || github.sha }}")
                    self.assertIs(step["with"]["persist-credentials"], False)
        self.assertEqual(workflow["jobs"]["acceptance"]["if"], "always()")
        with self.assertRaises(ValueError):
            acceptance.execution_identity("github", {"product_commit": "a" * 40, "product_tree": "b" * 40}, {})


if __name__ == "__main__":
    unittest.main()
