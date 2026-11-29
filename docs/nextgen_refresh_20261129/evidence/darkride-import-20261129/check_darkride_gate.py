#!/usr/bin/env python3
"""Exercise the exact Darkride workflow import Bash with controlled engine output."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

import yaml


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def git_blob_sha(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--workflow", required=True, type=Path)
    parser.add_argument("--baseline", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    raw = args.workflow.read_bytes()
    baseline_raw = args.baseline.read_bytes()
    current = yaml.safe_load(raw)
    baseline = yaml.safe_load(baseline_raw)
    job = current["jobs"]["darkride-real-engine"]
    original_job = baseline["jobs"]["darkride-real-engine"]
    require(job["timeout-minutes"] == 34, "Expected original 28-minute budget plus six additional import minutes")
    require(original_job["timeout-minutes"] == 28, "Baseline job budget differs")
    step_name = "Compile full project and new darkride shader"
    step = next(step for step in job["steps"] if step.get("name") == step_name)
    original_step = next(step for step in original_job["steps"] if step.get("name") == step_name)
    script = step["run"]
    expected_old = (
        'timeout 240s godot --headless --path . --editor --import --quit 2>&1 | tee "$RUNNER_TEMP/darkride-import.log"\n'
        '! grep -E \'SCRIPT ERROR:|Parse Error:|Shader compilation failed|ERROR: Failed to load\' "$RUNNER_TEMP/darkride-import.log"\n'
    )
    expected_new = (
        'timeout 600s godot --headless --single-threaded-scene --path . --editor --import --quit 2>&1 | tee "$RUNNER_TEMP/darkride-import.log"\n'
        'if grep -E \'SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:\' "$RUNNER_TEMP/darkride-import.log"; then\n'
        '  exit 1\n'
        'fi\n'
    )
    require(expected_old in original_step["run"], "Baseline import gate differs")
    require(script == original_step["run"].replace(expected_old, expected_new), "Unexpected import-step mutation")
    original_job["timeout-minutes"] = 34
    original_step["run"] = script
    require(current == baseline, "A step outside the approved import gate or budget changed")
    bash_steps = []
    for index, candidate in enumerate(job["steps"]):
        if "run" not in candidate:
            continue
        checked = subprocess.run(["bash", "-n"], input=candidate["run"], text=True, capture_output=True)
        require(checked.returncode == 0, "Bash syntax failure: " + checked.stderr)
        bash_steps.append(candidate.get("name", str(index)))
    cases = [
        ("clean", "Godot Engine v4.6.3\n[DONE] Import complete", 0, 0, "stdout"),
        ("warning_only", "WARNING: Optional editor feature unavailable", 0, 0, "stdout"),
        ("script_error", "SCRIPT ERROR: Assertion failed: actual contract", 0, 1, "stdout"),
        ("parse_error", "Parse Error: Cannot resolve type", 0, 1, "stdout"),
        ("compile_error", "Compile Error: Failed to compile shader", 0, 1, "stdout"),
        ("shader_failure", "Shader compilation failed", 0, 1, "stdout"),
        ("load_failure", "ERROR: Failed to load resource", 0, 1, "stdout"),
        ("general_godot_error", 'ERROR: Condition "mw > 4096" is true.', 0, 1, "stdout"),
        ("stderr_script_error", "SCRIPT ERROR: Actual stderr failure", 0, 1, "stderr"),
        ("engine_exit_7", "Engine startup stopped", 7, 7, "stdout"),
        ("engine_exit_124", "Import still active at external deadline", 124, 124, "stdout"),
        ("engine_exit_137", "Engine terminated", 137, 137, "stdout"),
    ]
    expected_args = ["--headless", "--single-threaded-scene", "--path", ".", "--editor", "--import", "--quit"]
    outcomes = []
    with tempfile.TemporaryDirectory(prefix="lumo-darkride-gate-") as directory:
        root = Path(directory)
        bin_dir = root / "bin"
        bin_dir.mkdir()
        engine = bin_dir / "godot"
        engine.write_text(
            '#!/usr/bin/env bash\n'
            'set -euo pipefail\n'
            'printf "%s\\n" "$@" > "$DARKRIDE_GATE_ARGS"\n'
            'if [ "$DARKRIDE_GATE_STREAM" = stderr ]; then\n'
            '  printf "%s\\n" "$DARKRIDE_GATE_TEXT" >&2\n'
            'else\n'
            '  printf "%s\\n" "$DARKRIDE_GATE_TEXT"\n'
            'fi\n'
            'exit "$DARKRIDE_GATE_STATUS"\n'
        )
        engine.chmod(0o755)
        for name, output, status, expected_status, stream in cases:
            case_dir = root / name
            case_dir.mkdir()
            args_file = case_dir / "engine-arguments.txt"
            env = dict(os.environ)
            env.update({
                "PATH": str(bin_dir) + os.pathsep + env["PATH"],
                "RUNNER_TEMP": str(case_dir),
                "DARKRIDE_GATE_ARGS": str(args_file),
                "DARKRIDE_GATE_TEXT": output,
                "DARKRIDE_GATE_STATUS": str(status),
                "DARKRIDE_GATE_STREAM": stream,
            })
            result = subprocess.run(["bash", "-c", script], env=env, text=True, capture_output=True, timeout=10)
            require(result.returncode == expected_status, "%s: exit %s, expected %s\n%s\n%s" % (name, result.returncode, expected_status, result.stdout, result.stderr))
            require(args_file.read_text().splitlines() == expected_args, name + ": incorrect engine arguments")
            require((case_dir / "darkride-import.log").read_text() == output + "\n", name + ": original engine log was changed or lost")
            outcomes.append({
                "case": name,
                "engine_exit": status,
                "workflow_exit": result.returncode,
                "expected_exit": expected_status,
                "log_preserved": True,
                "engine_arguments_verified": True,
            })
    report = {
        "status": "PASS",
        "scope": "Exact updated workflow Bash and YAML contract with controlled engine output; not a new Godot import, shader test or runtime acceptance.",
        "baseline_workflow_git_blob": git_blob_sha(baseline_raw),
        "workflow_git_blob": git_blob_sha(raw),
        "workflow_sha256": hashlib.sha256(raw).hexdigest(),
        "yaml_parser": "PyYAML " + yaml.__version__,
        "unchanged_runtime_shader_capture_and_artifact_steps": True,
        "bash_syntax_steps": bash_steps,
        "fixtures": outcomes,
        "fixture_count": len(outcomes),
        "timeout_status_note": "Exit 124 is injected by the fake engine to exercise pipeline exit propagation; this test does not wait for a real 600-second deadline.",
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print("[DarkrideWorkflowGate] PASS: %d Bash sections, %d positive/negative cases, unchanged runtime and shader gates" % (len(bash_steps), len(outcomes)))


if __name__ == "__main__":
    main()
