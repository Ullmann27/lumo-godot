#!/usr/bin/env python3
"""Exercise the exact workflow Bash with explicit fake-engine log fixtures."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import yaml

OLD_BLOB = "321ba2244c503541a01a4a380e3ee9546f47ee3b"
OLD_GATE = r"""if grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|\] FAIL' "$log"; then"""
NEW_GATE = r"""if grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:|\] FAIL' "$log"; then"""
STEP = "Run Meshy and preserved-Kart regressions"

STUB = r'''#!/usr/bin/env python3
import json, os, pathlib, sys
args = sys.argv[1:]
script = args[args.index("--script") + 1]
probe = pathlib.PurePosixPath(script).stem
stage = "parse" if "--check-only" in args else "run"
target = probe == os.environ["FIXTURE_PROBE"] and stage == os.environ["FIXTURE_STAGE"]
markers = {
    "kart_extra_drivers_regression": "EXTRA_DRIVERS_PASS checks=1 failures=0",
    "kart_meshy_assets_regression": "[MeshyKart] PASS: 14 fitted close shells, preserved chassis/LODs and high-detail garage props",
    "kart_production_vehicle_regression": "[ProductionKart] PASS: fixture",
    "kart_fleet_regression": "[KartFleet] PASS: fixture",
}
if stage == "run" and probe != os.environ.get("FIXTURE_MISSING_MARKER", ""):
    print(markers.get(probe, "[Fixture] PASS: " + probe))
if target and os.environ.get("FIXTURE_ERROR", ""):
    print(os.environ["FIXTURE_ERROR"])
code = int(os.environ.get("FIXTURE_ENGINE_EXIT", "0")) if target else 0
with open(os.environ["FIXTURE_TRACE"], "a", encoding="utf-8") as trace:
    trace.write(json.dumps({"probe": probe, "stage": stage, "exit_code": code}) + "\n")
sys.exit(code)
'''


def git_blob(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def main() -> None:
    workflow = Path(sys.argv[1])
    output = Path(sys.argv[2])
    raw = workflow.read_bytes()
    text = raw.decode()
    assert text.count(NEW_GATE) == 1
    assert git_blob(text.replace(NEW_GATE, OLD_GATE, 1).encode()) == OLD_BLOB
    document = yaml.load(text, Loader=yaml.BaseLoader)
    syntax = []
    regression = None
    for job in document["jobs"].values():
        for step in job["steps"]:
            if "run" not in step:
                continue
            checked = subprocess.run(["bash", "-n"], input=step["run"], text=True,
                                     capture_output=True, timeout=10)
            syntax.append({"name": step.get("name", ""),
                           "exit_code": checked.returncode,
                           "stdout": checked.stdout, "stderr": checked.stderr})
            assert checked.returncode == 0, syntax[-1]
            if step.get("name") == STEP:
                regression = step["run"]
    assert regression is not None
    cases = [
        {"id": "clean", "expected": 0},
        {"id": "warning-only", "error": "WARNING: fixture warning", "expected": 0},
        {"id": "runtime-script-error", "error": "SCRIPT ERROR: fixture", "expected": 1},
        {"id": "runtime-parse-error", "error": "Parse Error: fixture", "expected": 1},
        {"id": "runtime-compile-error", "error": "Compile Error: fixture", "expected": 1},
        {"id": "runtime-shader-error", "error": "Shader compilation failed: fixture", "expected": 1},
        {"id": "runtime-engine-error", "error": "ERROR: fixture rendering failure", "expected": 1},
        {"id": "runtime-suite-failure", "error": "[Fixture] FAIL: assertion", "expected": 1},
        {"id": "parser-engine-error", "stage": "parse", "error": "ERROR: fixture parser failure", "expected": 1},
        {"id": "parser-shader-error", "stage": "parse", "error": "Shader compilation failed: fixture", "expected": 1},
        {"id": "engine-nonzero", "engine_exit": 7, "expected": 7},
        {"id": "missing-meshy-marker", "missing": "kart_meshy_assets_regression", "expected": 1},
        {"id": "missing-production-marker", "missing": "kart_production_vehicle_regression", "expected": 1},
        {"id": "missing-fleet-marker", "missing": "kart_fleet_regression", "expected": 1},
        {"id": "missing-driver-marker", "missing": "kart_extra_drivers_regression", "expected": 1},
    ]
    results = []
    with tempfile.TemporaryDirectory(prefix="lumo-runtime-gate-fixtures-") as temporary:
        root = Path(temporary)
        binary = root / "bin"
        binary.mkdir()
        fake = binary / "godot"
        fake.write_text(STUB)
        fake.chmod(0o755)
        for case in cases:
            folder = root / case["id"]
            (folder / "meshy-proof").mkdir(parents=True)
            trace = folder / "engine-calls.jsonl"
            environment = os.environ.copy()
            environment.update({
                "PATH": str(binary) + os.pathsep + environment["PATH"],
                "FIXTURE_PROBE": "kart_production_vehicle_regression",
                "FIXTURE_STAGE": case.get("stage", "run"),
                "FIXTURE_ERROR": case.get("error", ""),
                "FIXTURE_ENGINE_EXIT": str(case.get("engine_exit", 0)),
                "FIXTURE_MISSING_MARKER": case.get("missing", ""),
                "FIXTURE_TRACE": str(trace),
            })
            result = subprocess.run(["bash", "-c", regression], cwd=folder, env=environment,
                                    capture_output=True, text=True, timeout=10)
            calls = [json.loads(line) for line in trace.read_text().splitlines()]
            observed = {
                "id": case["id"], "expected_exit_code": case["expected"],
                "actual_exit_code": result.returncode,
                "all_engine_processes_exited_zero": all(call["exit_code"] == 0 for call in calls),
                "engine_calls": calls, "stdout": result.stdout, "stderr": result.stderr,
                "passed": result.returncode == case["expected"],
            }
            results.append(observed)
            assert observed["passed"], observed
            if case.get("error", "") and case["expected"] == 1:
                assert observed["all_engine_processes_exited_zero"], observed
    report = {
        "scope": "Workflow Bash syntax and exact regression-step gate fixtures; stub engine only, no game import or engine execution.",
        "parent_workflow_blob": OLD_BLOB,
        "workflow_blob": git_blob(raw),
        "workflow_sha256": hashlib.sha256(raw).hexdigest(),
        "runner_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "only_change": {"old": OLD_GATE, "new": NEW_GATE},
        "bash_syntax": syntax, "fixtures": results,
        "failures": sum(not case["passed"] for case in results),
        "status": "PASS",
    }
    output.write_text(json.dumps(report, indent=2) + "\n")
    print(f"[RuntimeLogGate] PASS: {len(syntax)} Bash steps; {len(results)} positive/negative fixtures; zero-exit engine errors rejected")


if __name__ == "__main__":
    main()
