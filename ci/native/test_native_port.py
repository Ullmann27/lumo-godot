#!/usr/bin/env python3
"""Provider-port contracts; these fixtures do not claim to execute Godot or render."""

from __future__ import annotations

import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

import yaml
import run_native as native


HERE = Path(__file__).resolve().parent
REPORT: dict = {"schema_version": 1, "scope": "GitLab provider port, actual Bash/Python fixtures; no engine/import/render acceptance",
               "source_commit": "67ba1b0e516bb685dbbb84350f180715a0213077", "bash_blocks": 0,
               "error_gate_fixtures": 0, "bindings": [], "adaptations": []}
REPORT["source_commit_scope"] = "historical recipe fixture identity, never the tested product revision"
REPORT["product_accepted"] = False


def fixture_context(root: Path) -> dict:
    return {"github.event.pull_request.head.sha || github.sha": REPORT["source_commit"],
            "github.sha": REPORT["source_commit"], "github.run_id": "1234567",
            "github.workspace": str(root), "runner.temp": str(root / "tmp"), "matrix.probe": "precision"}


def expected_kind(step: dict) -> str:
    uses = step.get("uses")
    if uses:
        return {"actions/checkout@v4": "checkout", "actions/upload-artifact@v4": "artifact",
                "actions/cache@v4": "engine_cache"}[uses]
    code = step["run"]
    if "godotengine/godot/releases/download/4.6.3-stable/" in code and "curl " in code:
        return "engine_setup"
    if "apt-get" in code and all(not line.strip() or line.startswith("sudo apt-get") for line in code.splitlines()):
        return "display_setup"
    if "gh release " in code:
        return "publication_to_job_artifact"
    return "run"


@contextmanager
def current_source_fixture():
    """Synthetic Git/receipt protocol fixture; no network or product assertion."""
    with tempfile.TemporaryDirectory(prefix="lumo-current-source-") as temp:
        root = Path(temp)
        subprocess.run(["git", "init", "-q", str(root)], check=True)
        (root / "project.godot").write_text("synthetic protocol fixture\n")
        subprocess.run(["git", "-C", str(root), "add", "."], check=True)
        subprocess.run(["git", "-C", str(root), "-c", "user.name=Port fixture", "-c", "user.email=port-fixture@example.invalid", "commit", "-qm", "current fixture"], check=True)
        commit = native.git(root, "rev-parse", "HEAD")
        tree = native.git(root, "rev-parse", "HEAD^{tree}")
        identity = native.source_identity(root, commit, tree)
        manifest = native.load_manifest()
        environment = {"CI_PROJECT_ID": manifest["gitlab_project_id"], "CI_PROJECT_DIR": str(root),
                       "CI_COMMIT_SHA": commit, "CI_PIPELINE_ID": "123456789",
                       "CI_PIPELINE_URL": "https://gitlab.com/" + manifest["gitlab_project_path"] + "/-/pipelines/123456789"}
        receipt = {"schema_version": 1, "scope": "git_source_metadata", "provider": "gitlab",
                   "github_repository": "Ullmann27/lumo-godot", "gitlab_project_id": int(manifest["gitlab_project_id"]),
                   "gitlab_project_path": manifest["gitlab_project_path"], "run_id": "123456789",
                   "run_url": environment["CI_PIPELINE_URL"], "source_commit": commit, "source_tree": tree,
                   "github_checked": True, "entry_count": identity["entry_count"],
                   "tree_entries_sha256": identity["tree_entries_sha256"]}
        native.write_json(root / "artifacts/source-provenance/gitlab-source.json", receipt)
        yield root, manifest, environment, receipt


class NativePortContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.manifest = native.load_manifest()

    def test_every_original_step_is_bound_and_classified(self) -> None:
        self.assertEqual(len(self.manifest["jobs"]), 30)
        unique = {job["workflow"] for job in self.manifest["jobs"]}
        self.assertEqual(len(unique), 29)
        self.assertEqual(len({job["key"] for job in self.manifest["jobs"]}), 30)
        records = []
        for job in self.manifest["jobs"]:
            path = HERE / "workflows" / (Path(job["workflow"]).name + ".txt")
            definition = native.workflow_definition(path, job)
            for original, bound in zip(definition["steps"], job["steps"]):
                self.assertEqual(expected_kind(original), bound["kind"], (job["key"], bound["index"]))
                if bound["kind"] == "publication_to_job_artifact":
                    self.assertEqual(job["key"], "lumo-sonnenhafen-water-visual")
                    self.assertEqual(original["if"], "github.event_name != 'pull_request'")
                if bound["kind"] == "run":
                    self.assertIn(original.get("shell", "bash"), ("bash",))
                    self.assertNotIn("continue-on-error", original)
                    self.assertNotIn("working-directory", original)
                    native.condition_applies(original.get("if"), job["matrix"], False)
            records.append({"key": job["key"], "blob": job["workflow_blob"], "steps": len(job["steps"])})
        REPORT["bindings"] = records
        self.assertEqual(sum(len(job["steps"]) for job in self.manifest["jobs"]), 243)
        for job in self.manifest["jobs"]:
            self.assertLessEqual(job["job_timeout_minutes"], 60)
            self.assertGreaterEqual(job["job_timeout_minutes"] - job["source_timeout_minutes"], 10)

    def test_original_bash_blocks_parse_after_only_explicit_adapters(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-bash-") as temp:
            root = Path(temp)
            for job in self.manifest["jobs"]:
                original = native.workflow_definition(HERE / "workflows" / (Path(job["workflow"]).name + ".txt"), job)
                context = fixture_context(root)
                context["matrix.probe"] = job["matrix"].get("probe", "")
                for step, bound in zip(original["steps"], job["steps"]):
                    if bound["kind"] != "run":
                        continue
                    adapted, changes = native.adapt_script(step["run"], context)
                    checked = subprocess.run(["bash", "-n"], input=adapted, text=True, capture_output=True)
                    self.assertEqual(checked.returncode, 0, (job["key"], bound["index"], checked.stderr))
                    self.assertNotIn("${{", adapted)
                    self.assertNotRegex(adapted, r"(?m)^\s*! grep")
                    self.assertNotIn("https://github.com/Ullmann27/lumo-godot.git", adapted)
                    self.assertNotIn("$GITHUB_PATH", adapted)
                    self.assertNotIn("$HOME/godot-bin/godot", adapted)
                    self.assertNotIn("$RUNNER_TEMP/godot-audio/", adapted)
                    self.assertNotIn("$RUNNER_TEMP/godot/godot", adapted)
                    if changes:
                        REPORT["adaptations"].append({"job": job["key"], "step": bound["index"], "changes": changes})
                    REPORT["bash_blocks"] += 1
            self.assertEqual(REPORT["bash_blocks"], 142)

    def test_every_repaired_error_gate_rejects_exit_zero_engine_errors_and_missing_logs(self) -> None:
        patterns = []
        for job in self.manifest["jobs"]:
            original = native.workflow_definition(HERE / "workflows" / (Path(job["workflow"]).name + ".txt"), job)
            for step in original["steps"]:
                for line in step.get("run", "").splitlines():
                    if re.match(r"\s*! grep ", line):
                        match = re.search(r"'([^']*)'", line)
                        self.assertIsNotNone(match)
                        patterns.append(match.group(1))
        self.assertGreater(len(patterns), 10)
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-gates-") as temp:
            root = Path(temp)
            log = root / "engine.log"
            for pattern in patterns:
                original = "set -euo pipefail\n! grep -E '" + pattern + "' \"$FIXTURE_LOG\"\nprintf 'preserved-pass-marker\\n'\n"
                script, _ = native.adapt_script(original, fixture_context(root))
                for text, expected in (("[Probe] PASS\n", 0), ("ERROR: zero-exit engine failure\n", 1),
                                       ("SCRIPT ERROR: invalid state\n", 1), ("Parse Error: invalid token\n", 1),
                                       ("Compile Error: invalid script\n", 1), ("Shader compilation failed\n", 1),
                                       (None, 1)):
                    if text is None:
                        log.unlink(missing_ok=True)
                    else:
                        log.write_text(text)
                    run = subprocess.run(["bash", "--noprofile", "--norc", "-e", "-o", "pipefail"],
                                         input=script, text=True, capture_output=True,
                                         env={**os.environ, "FIXTURE_LOG": str(log)})
                    self.assertEqual(run.returncode == 0, expected == 0, (pattern, text, run.stdout, run.stderr))
                    self.assertEqual("preserved-pass-marker" in run.stdout, expected == 0)
                    REPORT["error_gate_fixtures"] += 1

    def test_unknown_expressions_and_conditions_fail_closed(self) -> None:
        with self.assertRaises(ValueError):
            native.expand("${{ secrets.ANY_TOKEN }}", {})
        with self.assertRaises(ValueError):
            native.condition_applies("success() || true", {}, False)
        self.assertFalse(native.condition_applies(None, {}, True))
        self.assertTrue(native.condition_applies("always()", {}, True))
        self.assertTrue(native.condition_applies("matrix.probe == 'precision'", {"probe": "precision"}, False))
        self.assertFalse(native.condition_applies("matrix.probe == 'bauwelt'", {"probe": "precision"}, False))

    def test_changed_workflow_or_step_is_rejected(self) -> None:
        job = self.manifest["jobs"][0]
        source = HERE / "workflows" / (Path(job["workflow"]).name + ".txt")
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-binding-") as temp:
            corrupt = Path(temp) / "workflow.yml"
            corrupt.write_bytes(source.read_bytes() + b"# changed\n")
            with self.assertRaises(ValueError):
                native.workflow_definition(corrupt, job)
        edited = json.loads(json.dumps(job))
        next(s for s in edited["steps"] if s["run_sha256"] is not None)["run_sha256"] = "0" * 64
        with self.assertRaises(ValueError):
            native.workflow_definition(source, edited)

    def test_product_source_is_current_ci_and_recipe_pin_remains_historical(self) -> None:
        with current_source_fixture() as (root, manifest, environment, receipt):
            current = native.verified_current_source(root, manifest, environment)
            self.assertEqual(current["source_commit"], environment["CI_COMMIT_SHA"])
            self.assertEqual(current["source_tree"], receipt["source_tree"])
            self.assertNotEqual(current["source_commit"], manifest["product_commit"])
            self.assertEqual(current["recipe_source_commit"], manifest["product_commit"])
            self.assertEqual(current["recipe_source_tree"], manifest["product_tree"])

    def test_stale_foreign_or_unverified_source_receipts_fail_closed(self) -> None:
        with current_source_fixture() as (root, manifest, environment, receipt):
            path = root / "artifacts/source-provenance/gitlab-source.json"
            cases = {"run_id": "123456788", "run_url": environment["CI_PIPELINE_URL"] + "0",
                     "source_commit": manifest["product_commit"], "source_tree": "0" * 40,
                     "provider": "github", "github_repository": "different/repository",
                     "gitlab_project_id": 1, "gitlab_project_path": "different/project",
                     "github_checked": False, "tree_entries_sha256": "0" * 64,
                     "entry_count": 0, "scope": "old_build_result", "schema_version": 0}
            for key, value in cases.items():
                with self.subTest(field=key):
                    native.write_json(path, {**receipt, key: value})
                    with self.assertRaises(ValueError):
                        native.verified_current_source(root, manifest, environment)
            path.unlink()
            with self.assertRaises(FileNotFoundError):
                native.verified_current_source(root, manifest, environment)

    def test_equal_tree_does_not_accept_a_different_ci_commit(self) -> None:
        with current_source_fixture() as (root, manifest, environment, receipt):
            subprocess.run(["git", "-C", str(root), "-c", "user.name=Port fixture", "-c", "user.email=port-fixture@example.invalid", "commit", "--allow-empty", "-qm", "different identity same tree"], check=True)
            self.assertEqual(native.git(root, "rev-parse", "HEAD^{tree}"), receipt["source_tree"])
            self.assertNotEqual(native.git(root, "rev-parse", "HEAD"), receipt["source_commit"])
            with self.assertRaises(ValueError):
                native.verified_current_source(root, manifest, environment)
            environment["CI_COMMIT_SHA"] = native.git(root, "rev-parse", "HEAD")
            with self.assertRaises(ValueError):
                native.verified_current_source(root, manifest, environment)

    def test_source_guard_rejects_changed_checkout_and_foreign_ci(self) -> None:
        with current_source_fixture() as (root, manifest, environment, receipt):
            for key, value in {"CI_PROJECT_ID": "1", "CI_PIPELINE_ID": "0", "CI_PIPELINE_URL": "https://example.invalid/run", "CI_COMMIT_SHA": "short"}.items():
                with self.subTest(field=key), self.assertRaises(ValueError):
                    native.verified_current_source(root, manifest, {**environment, key: value})
            (root / "project.godot").write_text("changed tracked product\n")
            with self.assertRaises(ValueError):
                native.verified_current_source(root, manifest, environment)

    def test_runner_selects_actual_ci_commit_before_engine_execution(self) -> None:
        with current_source_fixture() as (root, manifest, environment, receipt):
            fixture_manifest = json.loads(json.dumps(manifest))
            job = fixture_manifest["jobs"][0]
            job["baseline_commits"] = []
            with mock.patch.dict(os.environ, {**environment, "LUMO_SOURCE_PROVIDER": "gitlab_history"}), mock.patch.object(native, "load_manifest", return_value=fixture_manifest), mock.patch.object(native, "create_worktree", side_effect=ValueError("intentional boundary before any engine or product execution")) as create:
                self.assertEqual(native.execute(job["key"]), 1)
            self.assertEqual(create.call_args.args[2], environment["CI_COMMIT_SHA"])
            report = json.loads((root / "native-proof" / job["key"] / "result.json").read_text())
            self.assertEqual(report["product_commit"], environment["CI_COMMIT_SHA"])
            self.assertEqual(report["product_tree"], receipt["source_tree"])
            self.assertEqual(report["recipe_source_commit"], manifest["product_commit"])
            self.assertEqual(report["status"], "failed")

    def test_real_subprocess_failures_timeout_and_pipefail(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-process-") as temp:
            root = Path(temp)
            env = dict(os.environ)
            good = native.run_process([sys.executable, "-c", "print('fixture pass')"], root, env, root / "good.log", 5)
            self.assertEqual(good["exit_code"], 0)
            bad = native.run_process(["bash", "-e", "-o", "pipefail", "-c", "exit 7 | cat"], root, env, root / "bad.log", 5)
            self.assertNotEqual(bad["exit_code"], 0)
            timed = native.run_process([sys.executable, "-c", "import time; time.sleep(5)"], root, env, root / "timed.log", .05)
            self.assertEqual(timed["exit_code"], 124)
            self.assertTrue(timed["timed_out"])

    def test_source_gate_detects_content_and_rename_changes(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-source-") as temp:
            root = Path(temp)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "assets").mkdir()
            (root / "evidence").mkdir()
            original = root / "assets/body.txt"
            original.write_text("immutable source\n")
            subprocess.run(["git", "-C", str(root), "add", "."], check=True)
            subprocess.run(["git", "-C", str(root), "-c", "user.name=Port fixture", "-c", "user.email=port-fixture@example.invalid", "commit", "-qm", "source fixture"], check=True)
            self.assertTrue(native.check_source(root)["passed"])
            (root / "evidence/runtime_contract.json").write_text('{}\n')
            self.assertTrue(native.check_source(root)["passed"])
            original.write_text("changed source\n")
            self.assertFalse(native.check_source(root)["passed"])
            original.write_text("immutable source\n")
            original.rename(root / "evidence/body.txt")
            self.assertFalse(native.check_source(root)["passed"])

    def test_fleet_two_detached_worktrees_from_a_fresh_bare_fetch(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-worktrees-") as temp:
            root = Path(temp)
            upstream = root / "upstream"
            subprocess.run(["git", "init", "-q", str(upstream)], check=True)
            for name in ("scripts/tests/kart_nextgen_fleet_capture.gd", ".github/workflows/lumo-nextgen-fleet-review.yml", "assets/body.glb"):
                path = upstream / name; path.parent.mkdir(parents=True, exist_ok=True); path.write_text("synthetic source fixture\n")
            subprocess.run(["git", "-C", str(upstream), "add", "."], check=True)
            subprocess.run(["git", "-C", str(upstream), "-c", "user.name=Port fixture", "-c", "user.email=port-fixture@example.invalid", "commit", "-qm", "worktree fixture"], check=True)
            commit = native.git(upstream, "rev-parse", "HEAD")
            bare = root / "public-source"
            subprocess.run(["git", "init", "--bare", "-q", str(bare)], check=True)
            subprocess.run(["git", "-C", str(bare), "fetch", "--quiet", "--no-tags", "--depth=1", str(upstream), commit], check=True)
            product = root / "workspace/production"
            native.create_worktree(bare, product, commit)
            harness = root / "workspace/harness"
            subprocess.run(["git", "-C", str(bare), "worktree", "add", "--quiet", "--detach", "--no-checkout", str(harness), commit], check=True)
            subprocess.run(["git", "-C", str(harness), "sparse-checkout", "set", "--no-cone", "/scripts/tests/kart_nextgen_fleet_capture.gd", "/.github/workflows/lumo-nextgen-fleet-review.yml"], check=True)
            subprocess.run(["git", "-C", str(harness), "checkout", "--quiet", "--detach", commit], check=True)
            self.assertEqual(native.git(product, "rev-parse", "HEAD"), commit)
            self.assertEqual(native.git(harness, "rev-parse", "HEAD"), commit)
            self.assertTrue((harness / "scripts/tests/kart_nextgen_fleet_capture.gd").is_file())
            self.assertFalse((harness / "assets/body.glb").exists())
            self.assertEqual((product / "scripts/tests/kart_nextgen_fleet_capture.gd").read_bytes(), (harness / "scripts/tests/kart_nextgen_fleet_capture.gd").read_bytes())

    def test_actual_artifact_archive_checksums_missing_required_and_cache_exclusion(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-artifacts-") as temp:
            root = Path(temp)
            workspace = root / "workspace"; workspace.mkdir()
            temporary = root / "temporary"; temporary.mkdir()
            work = root / "work"; (work / "steps").mkdir(parents=True)
            (workspace / "capture.json").write_text('{"scope":"synthetic fixture"}\n')
            (temporary / "actual.log").write_text('fixture output\n')
            (work / "steps/01.log").write_text('fixture step\n')
            result = {"status": "passed"}
            specs = [{"name": "fixture", "patterns": ["capture.json", str(temporary / "*.log")], "if_no_files_found": "error"}]
            native.archive_proof(root / "proof.zip", work, specs, workspace, temporary, result)
            self.assertEqual(result["status"], "passed")
            with zipfile.ZipFile(root / "proof.zip") as archive:
                self.assertIsNone(archive.testzip())
                proof = json.loads(archive.read("artifact-manifest.json"))
                for row in proof:
                    self.assertEqual(hashlib.sha256(archive.read(row["path"])).hexdigest(), row["sha256"])
            result = {"status": "passed"}
            native.archive_proof(root / "empty.zip", work, [{"name": "required", "patterns": ["absent.png"], "if_no_files_found": "error"}], workspace, temporary, result)
            self.assertEqual(result["status"], "failed")
            (workspace / ".git").mkdir()
            (workspace / ".git/config").write_text("synthetic fixture\n")
            with self.assertRaises(ValueError):
                native.artifact_files([".git/config"], workspace, temporary)

    def test_gitlab_jobs_preserve_all_required_results_and_real_fleet_scope(self) -> None:
        root = HERE.parent.parent
        ci = yaml.safe_load((root / ".gitlab/ci/native-full.yml").read_text())
        common = yaml.safe_load((root / ".gitlab/ci/native-common.yml").read_text())
        configs = [v for k, v in ci.items() if k.startswith("native:") and k != "native:port-contracts"]
        self.assertEqual({v["variables"]["NATIVE_JOB"] for v in configs}, {j["key"] for j in self.manifest["jobs"]})
        base = common[".native_base"]
        self.assertNotIn("allow_failure", base)
        self.assertEqual(base["artifacts"]["when"], "always")
        self.assertEqual(base["variables"]["LUMO_SOURCE_PROVIDER"], "gitlab_history")
        self.assertTrue(any("run_native.py run" in line for line in base["script"]))
        self.assertFalse(any(" run " in line for line in base["after_script"]))
        fleet = (HERE / "workflows/lumo-nextgen-fleet-review.yml.txt").read_text()
        self.assertIn("PASS designs=24 captures=120 backgrounds=3", fleet)
        self.assertIn("FEEDBACK PASS captures=168", fleet)
        self.assertIn("report['display_server'] != 'headless'", fleet)
        self.assertIn("verify_meshy_feedback_rasters.py", fleet)
        runtime = (HERE / "workflows/lumo-meshy-runtime-qa.yml.txt").read_text()
        self.assertIn("run_meshy_fresh_import_matrix.py", runtime)
        self.assertIn("run_cinema_material_contract_probe.py", runtime)
        self.assertIn("Shader compilation failed|ERROR:|\\] FAIL", runtime)
        bootstrap = yaml.safe_load((root / ".gitlab-ci.bootstrap.yml").read_text())
        setup = bootstrap["native:github-source-fleet-bootstrap"]
        self.assertEqual(setup["variables"]["LUMO_SOURCE_PROVIDER"], "github_public_bootstrap")
        self.assertEqual(setup["variables"]["NATIVE_JOB"], "lumo-nextgen-fleet-review")
        expected_rules = [{"if": '$CI_PIPELINE_SOURCE == "api" || $CI_PIPELINE_SOURCE == "web"'}, {"when": "never"}]
        self.assertEqual(ci["workflow"]["rules"], expected_rules)
        self.assertEqual(bootstrap["workflow"]["rules"], expected_rules)
        self.assertIn("python3 ci/native/run_native.py check-source", ci["native:port-contracts"]["script"])
        self.assertNotIn("script", bootstrap["native:port-contracts"])
        self.assertEqual(ci["native:port-contracts"]["variables"]["GIT_DEPTH"], "0")

    def test_every_native_job_requires_fresh_source_receipt_and_preserved_preflight(self) -> None:
        root = HERE.parent.parent
        ci = yaml.safe_load((root / ".gitlab/ci/native-full.yml").read_text())
        common = yaml.safe_load((root / ".gitlab/ci/native-common.yml").read_text())
        entry = yaml.safe_load((root / ".gitlab-ci.yml").read_text())
        self.assertIn({"local": "/.gitlab/ci/dual-platform-provenance.yml"}, entry["include"])
        self.assertIn({"job": "dual-platform-source-provenance", "artifacts": True}, common[".native_contracts"]["needs"])
        self.assertIn("python3 ci/native/run_native.py check-source", common[".native_contracts"]["script"])
        for name, definition in ci.items():
            if not name.startswith("native:") or name == "native:port-contracts":
                continue
            self.assertIn({"job": "dual-platform-source-provenance", "artifacts": True}, definition["needs"], name)
            self.assertIn({"job": "native:port-contracts", "artifacts": False}, definition["needs"], name)
            self.assertNotIn("allow_failure", definition)
            self.assertFalse(any(need.get("optional", False) for need in definition["needs"]))
        bootstrap = yaml.safe_load((root / ".gitlab-ci.bootstrap.yml").read_text())
        self.assertIn({"local": "/.gitlab/ci/dual-platform-provenance.yml"}, bootstrap["include"])
        self.assertIn({"job": "dual-platform-source-provenance", "artifacts": True}, bootstrap["native:github-source-fleet-bootstrap"]["needs"])


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(NativePortContracts)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    REPORT.update(tests=result.testsRun, failures=len(result.failures), errors=len(result.errors),
                  status="PASS" if result.wasSuccessful() else "FAIL")
    native.write_json(args.report, REPORT)
    print("[NativeGitLabPort] " + REPORT["status"] + ": " + json.dumps({key: REPORT[key] for key in ("tests", "bash_blocks", "error_gate_fixtures", "failures", "errors")}))
    return 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    raise SystemExit(main())
