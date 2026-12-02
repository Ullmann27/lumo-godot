#!/usr/bin/env python3
"""Exercise the actual matrix runner's engine-log gate with real subprocesses."""
import argparse
import copy
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sys


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--runner", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    source = args.runner.resolve()
    spec = importlib.util.spec_from_file_location("matrix", source)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    cases = [
        ("clean", "print('Godot Engine 4.6.3');print('[MeshyFreshImport] CAPTURED: complete')", 0, True),
        ("script_error", "print('SCRIPT ERROR: bad state')", 0, False),
        ("parse_error", "print('Parse Error: bad code')", 0, False),
        ("compile_error", "print('Compile Error: invalid')", 0, False),
        ("shader_error", "print('Shader compilation failed')", 0, False),
        ("engine_error", "print('ERROR: decoder failure')", 0, False),
        ("failed_assert", "print('[Probe] FAIL: bad geometry')", 0, False),
        ("nonzero", "print('no matching marker');raise SystemExit(2)", 2, False),
    ]
    rows = []
    for name, program, expected_exit, accepted in cases:
        result = module.run_process([sys.executable, "-c", program], args.output_dir / (name + ".log"), 5, dict(os.environ))
        assert result["exit_code"] == expected_exit and result["accepted"] == accepted, (name, result)
        rows.append({"case": name, "expected_accepted": accepted, "observed": result})
    result = module.run_process([sys.executable, "-c", "import time;time.sleep(1)"], args.output_dir / "timeout.log", 0.05, dict(os.environ))
    assert result["timed_out"] and not result["accepted"] and result["exit_code"] == 124
    rows.append({"case": "timeout", "expected_accepted": False, "observed": result})
    valid = {"errors": [], "levels": [
        {"lod": level, "body_fingerprint_matches": False, "body_binding_matches": True,
         "prepared_geometry_fingerprint_matches": True} for level in range(3)
    ]}
    report_cases = [("raw_mismatch_bounded_pass", valid, True)]
    for fault in ("bounded_false", "missing_binding", "truthy_non_bool", "missing_lod", "changed_prepared", "reported_error"):
        candidate = copy.deepcopy(valid)
        if fault == "bounded_false":
            candidate["levels"][1]["body_binding_matches"] = False
            candidate["levels"][1]["body_fingerprint_matches"] = True
        elif fault == "missing_binding":
            del candidate["levels"][1]["body_binding_matches"]
        elif fault == "truthy_non_bool":
            candidate["levels"][1]["body_binding_matches"] = 1
        elif fault == "missing_lod":
            candidate["levels"].pop()
        elif fault == "changed_prepared":
            candidate["levels"][1]["prepared_geometry_fingerprint_matches"] = False
        else:
            candidate["errors"] = ["recorded engine failure"]
        report_cases.append((fault, candidate, False))
    report_results = []
    for name, candidate, expected in report_cases:
        actual = module.valid_probe_report(candidate)
        assert actual is expected, (name, actual, expected)
        report_results.append({"case": name, "expected_accepted": expected, "actual_accepted": actual})
    report = {
        "runner_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
        "verifier_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "process_cases": rows, "report_cases": report_results,
        "checks": len(rows) + len(report_results), "failures": [],
    }
    (args.output_dir / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report))
    print("[MeshyMatrixGate] PASS: 9 real process/log cases and 7 binding-report cases")


if __name__ == "__main__":
    main()
