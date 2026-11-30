#!/usr/bin/env python3
"""Provider-port contracts; these fixtures do not claim to execute Godot or render."""

from __future__ import annotations

import argparse
import base64
import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
import zipfile

import yaml
import run_native as native
import generated_imports
import acceptance


HERE = Path(__file__).resolve().parent
REPORT: dict = {"schema_version": 1, "scope": "GitLab provider port, actual Bash/Python fixtures; no engine/import/render acceptance",
               "source_commit": "1111111111111111111111111111111111111111", "bash_blocks": 0,
               "error_gate_fixtures": 0, "bindings": [], "adaptations": []}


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


class NativePortContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.manifest = json.loads((HERE / 'jobs.json').read_text())
        cls.manifest['jobs'] = acceptance.load_plan()['jobs']

    def test_every_original_step_is_bound_and_classified(self) -> None:
        self.assertEqual(len(self.manifest["jobs"]), 42)
        unique = {job["workflow"] for job in self.manifest["jobs"]}
        self.assertEqual(len(unique), 33)
        self.assertEqual(len({job["key"] for job in self.manifest["jobs"]}), 42)
        records = []
        for job in self.manifest["jobs"]:
            path = HERE / "workflows" / (Path(job["workflow"]).name + ".txt")
            definition = native.workflow_definition(path, job)
            for original, bound in zip(definition["steps"], job["steps"]):
                self.assertEqual(acceptance.classify_step(original), bound["kind"], (job["key"], bound["index"]))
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
        self.assertGreater(sum(len(job["steps"]) for job in self.manifest["jobs"]), 243)
        for job in self.manifest["jobs"]:
            self.assertLessEqual(job["job_timeout_minutes"], 75)
            self.assertGreaterEqual(job["job_timeout_minutes"] - job["source_timeout_minutes"], 10)

    def test_original_bash_blocks_parse_after_only_explicit_adapters(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-bash-") as temp:
            root = Path(temp)
            for job in self.manifest["jobs"]:
                original = native.workflow_definition(HERE / "workflows" / (Path(job["workflow"]).name + ".txt"), job)
                context = fixture_context(root)
                context["matrix.probe"] = job["matrix"].get("probe", "")
                context.update({"matrix." + key: str(value) for key,value in job["matrix"].items()})
                context["github.run_attempt"] = "1"
                context.update({"steps." + step["id"] + ".outcome": "success" for step in original["steps"] if step.get("id")})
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
            self.assertGreater(REPORT["bash_blocks"], 170)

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

    def test_import_snapshot_rejects_unknown_changed_missing_symlinked_and_tracked_files(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-import-integrity-") as temp:
            root = Path(temp)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "scripts").mkdir(); (root / "assets").mkdir()
            (root / "scripts/probe.gd").write_text("extends Node\n")
            (root / "assets/model.glb").write_bytes(b"source-blob-fixture")
            (root / "assets/preserved.glb.import").write_text('uid="uid://preserved"\n')
            subprocess.run(["git", "-C", str(root), "add", "."], check=True)
            subprocess.run(["git", "-C", str(root), "-c", "user.name=Port fixture", "-c", "user.email=port-fixture@example.invalid", "commit", "-qm", "immutable source fixture"], check=True)
            self.assertTrue(native.check_source(root)["passed"])
            uid = root / "scripts/probe.gd.uid"; uid.write_text("uid://abc123\n")
            sidecar = root / "assets/model.glb.import"
            sidecar.write_text('[remap]\nimporter="scene"\ntype="PackedScene"\nuid="uid://xyz123"\n[deps]\nsource_file="res://assets/model.glb"\n[params]\n')
            png = root / "assets/model_0.png"
            png.write_bytes(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='))
            entries = []
            for path, kind, source in [('scripts/probe.gd.uid', 'script_uid', 'scripts/probe.gd'),
                                       ('assets/model.glb.import', 'scene_import', 'assets/model.glb'),
                                       ('assets/model_0.png', 'embedded_texture', 'assets/model.glb')]:
                entries.append({'path':path, 'kind':kind, 'source_path':source,
                                'source_blob':native.git(root, 'rev-parse', 'HEAD:' + source)})
            policy = {'product_commit':native.git(root, 'rev-parse', 'HEAD'),
                      'product_tree':native.git(root, 'rev-parse', 'HEAD^{tree}'),
                      'workflow_blob':'fixture-workflow', 'import_step_index':3,
                      'import_step_sha256':'fixture-step', 'engine_binary_sha256':'fixture-engine', 'files':entries}
            before = native.check_source(root)
            self.assertFalse(before['passed'])
            snapshot = generated_imports.record_outputs(root, policy, before['changes'])
            after = native.check_source(root, snapshot)
            self.assertTrue(after['passed']); self.assertEqual(len(after['generated_import_outputs']), 3)
            original = {entry['path']:(root / entry['path']).read_bytes() for entry in entries}
            for target in (uid, sidecar, png):
                with self.subTest(mutation='changed-import-output', path=target.name):
                    raw = target.read_bytes(); target.write_bytes(raw[:-1] + bytes([raw[-1] ^ 1]))
                    self.assertFalse(native.check_source(root, snapshot)['passed'])
                    target.write_bytes(raw)
                with self.subTest(mutation='missing-import-output', path=target.name):
                    raw = target.read_bytes(); target.unlink()
                    self.assertFalse(native.check_source(root, snapshot)['passed'])
                    target.write_bytes(raw)
            unknown = root / 'scripts/extra.gd.uid'; unknown.write_text('uid://unknown\n')
            self.assertFalse(native.check_source(root, snapshot)['passed'])
            with self.assertRaises(ValueError):
                generated_imports.record_outputs(root, policy, native.check_source(root)['changes'])
            unknown.unlink()
            tracked = root / 'assets/preserved.glb.import'; tracked.write_text('uid="uid://changed"\n')
            self.assertFalse(native.check_source(root, snapshot)['passed'])
            with self.assertRaises(ValueError):
                generated_imports.record_outputs(root, policy, native.check_source(root)['changes'])
            tracked.write_text('uid="uid://preserved"\n')
            uid.unlink(); uid.symlink_to(root / 'scripts/probe.gd')
            self.assertFalse(native.check_source(root, snapshot)['passed'])
            with self.assertRaises(ValueError):
                generated_imports.record_outputs(root, policy, native.check_source(root)['changes'])
            uid.unlink(); uid.write_bytes(original['scripts/probe.gd.uid'])
            for name, invalid in [('scripts/probe.gd.uid', b'not-a-godot-uid\n'),
                                  ('assets/model.glb.import', b'[remap]\nsource_file="res://wrong.glb"\n'),
                                  ('assets/model_0.png', b'not-a-png')]:
                with self.subTest(mutation='wrong-output-format', path=name):
                    (root / name).write_bytes(invalid)
                    with self.assertRaises(ValueError):
                        generated_imports.record_outputs(root, policy, native.check_source(root)['changes'])
                    (root / name).write_bytes(original[name])
            corrupt = json.loads(json.dumps(policy)); corrupt['files'][0]['source_blob'] = '0' * 40
            with self.assertRaises(ValueError):
                generated_imports.record_outputs(root, corrupt, native.check_source(root)['changes'])
            self.assertTrue(native.check_source(root, snapshot)['passed'])
            for name, raw in original.items():
                self.assertEqual((root / name).read_bytes(), raw)

    def test_import_policy_is_exactly_bound_to_the_observed_source_and_import_step(self) -> None:
        observed = json.loads((HERE / 'generated-import-files.json').read_text())
        job = native.find_job(self.manifest, 'lumo-nextgen-fleet-review')
        step = job['steps'][3]
        policy = {'schema_version': 1, 'product_commit': self.manifest['product_commit'],
                  'product_tree': self.manifest['product_tree'], 'job': job['key'],
                  'workflow_blob': job['workflow_blob'], 'import_step_index': step['index'],
                  'import_step_sha256': step['run_sha256'],
                  'engine_binary_sha256': observed['engine_binary_sha256'], 'files': observed['files']}
        generated_imports.verify_binding(policy, self.manifest, job, step)
        self.assertEqual(len(policy['files']), 290)
        self.assertEqual(len({e['path'] for e in policy['files']}), 290)
        self.assertEqual(sum(e['kind'] == 'script_uid' for e in policy['files']), 270)
        self.assertEqual(sum(e['kind'] == 'scene_import' for e in policy['files']), 2)
        self.assertEqual(sum(e['kind'] == 'embedded_texture' for e in policy['files']), 18)
        self.assertNotIn('assets/characters/lumo_nextgen_chat3/Lumo-Learning-Animated.glb.import', {e['path'] for e in policy['files']})
        for field in ('schema_version', 'product_commit', 'product_tree', 'job', 'workflow_blob',
                      'import_step_index', 'import_step_sha256', 'engine_binary_sha256'):
            with self.subTest(binding=field):
                changed = dict(policy); changed[field] = 'wrong-binding'
                with self.assertRaises(ValueError):
                    generated_imports.verify_binding(changed, self.manifest, job, step)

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

    def test_failed_step_logs_are_visible_bounded_and_unchanged(self) -> None:
        with tempfile.TemporaryDirectory(prefix="lumo-native-port-failure-trace-") as temp:
            root = Path(temp)
            workspace = root / "workspace"; workspace.mkdir()
            temporary = root / "tmp"; temporary.mkdir()
            old = temporary / "previous.log"; old.write_text("earlier expected negative fixture\n")
            specs = [{"patterns": [str(temporary / "*.log")]}]
            snapshot = native.log_snapshot(specs, workspace, temporary)
            failing = temporary / "kart_meshy_assets_regression.log"
            original = b'header\n' + b'ordinary detail\n' * 100 + b'ERROR: actual quiet regression error\n[MeshyKart] FAIL: bound family\n' + b'final detail\n' * 100
            failing.write_bytes(original)
            capture = io.StringIO()
            with contextlib.redirect_stdout(capture):
                records = native.print_failure_logs(specs, workspace, temporary, snapshot)
            self.assertEqual(len(records), 1)
            self.assertEqual(records[0]["sha256"], hashlib.sha256(original).hexdigest())
            self.assertIn("ERROR: actual quiet regression error", capture.getvalue())
            self.assertIn("[MeshyKart] FAIL: bound family", capture.getvalue())
            self.assertNotIn("earlier expected negative fixture", capture.getvalue())
            self.assertEqual(failing.read_bytes(), original)
            self.assertLess(len(capture.getvalue()), 48_000)
            self.assertIn('"original_qa_exit_status_unchanged": true', capture.getvalue())

    def test_gitlab_jobs_preserve_all_required_results_and_real_fleet_scope(self) -> None:
        root = HERE.parent.parent
        ci = yaml.safe_load((root / ".gitlab/ci/native-full.yml").read_text())
        common = yaml.safe_load((root / ".gitlab/ci/native-common.yml").read_text())
        configs = [v for k, v in ci.items() if k.startswith("native:") and k not in {"native:port-contracts", "native:acceptance"}]
        self.assertEqual({v["variables"]["NATIVE_JOB"] for v in configs}, {j["key"] for j in self.manifest["jobs"]})
        base = common[".native_base"]
        self.assertNotIn("allow_failure", base)
        self.assertEqual(base["artifacts"]["when"], "always")
        self.assertEqual(base["variables"]["LUMO_SOURCE_PROVIDER"], "github_public_bootstrap")
        self.assertTrue(any("acceptance.py run --provider gitlab" in line for line in base["script"]))
        self.assertFalse(any(" run " in line for line in base["after_script"]))
        fleet = (HERE / "workflows/lumo-nextgen-fleet-review.yml.txt").read_text()
        self.assertIn("PASS designs=24 captures=120 backgrounds=3", fleet)
        self.assertIn("FEEDBACK PASS captures=288", fleet)
        self.assertIn("report['display_server'] != 'headless'", fleet)
        self.assertIn("verify_meshy_feedback_rasters.py", fleet)
        runtime = (HERE / "workflows/lumo-meshy-runtime-qa.yml.txt").read_text()
        self.assertIn("run_meshy_fresh_import_matrix.py", runtime)
        self.assertIn("run_cinema_material_contract_probe.py", runtime)
        self.assertIn("Shader compilation failed|ERROR:|\\] FAIL", runtime)
        expected_rules = [{"if": '$CI_PROJECT_ID == "88341388" && $CI_COMMIT_BRANCH == "integration/lumo-pipeline-continuation-20261130" && ($CI_PIPELINE_SOURCE == "api" || $CI_PIPELINE_SOURCE == "web")'}, {"when": "never"}]
        self.assertEqual(ci["workflow"]["rules"], expected_rules)
        self.assertTrue(any("bound_manifest" in line for line in ci["native:port-contracts"]["script"]))
        self.assertEqual(ci["native:port-contracts"]["variables"]["GIT_DEPTH"], "0")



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
