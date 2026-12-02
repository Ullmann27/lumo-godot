#!/usr/bin/env python3
"""Verify the narrow schema3 matrix pin refresh and unchanged acceptance gates."""
import argparse
import ast
import copy
import importlib.util
import json
from pathlib import Path

def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    loaded = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loaded)
    return loaded

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--old-runner", type=Path, required=True)
    parser.add_argument("--new-runner", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    before = module(args.old_runner, "old_matrix")
    after = module(args.new_runner, "new_matrix")
    changed = [p for p in before.EXPECTED if before.EXPECTED[p] != after.EXPECTED[p]]
    assert len(changed) == 4
    assert set(before.EXPECTED) == set(after.EXPECTED)
    for path in changed:
        assert after.file_record(args.source_root / path)["git_blob"] == after.EXPECTED[path]
    assert before.ENGINE_SHA256 == after.ENGINE_SHA256
    assert before.ERROR_PATTERN.pattern == after.ERROR_PATTERN.pattern
    assert before.BASE_COMMIT == after.BASE_COMMIT
    left = {n.name: ast.dump(n) for n in ast.parse(args.old_runner.read_text()).body
            if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))}
    right = {n.name: ast.dump(n) for n in ast.parse(args.new_runner.read_text()).body
             if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))}
    for name in left:
        if name != "main":
            assert left[name] == right[name], name
    positive = {"errors": [], "levels": [{"lod": n, "body_binding_matches": True,
                "prepared_geometry_fingerprint_matches": True,
                "body_fingerprint_matches": False} for n in range(3)]}
    assert after.valid_probe_report(positive)
    cases = [None, {}, [], {"errors": ["error"], "levels": positive["levels"]},
             {"errors": [], "levels": []}, {"errors": [], "levels": [None] * 3}]
    for index in range(3):
        for field in ("body_binding_matches", "prepared_geometry_fingerprint_matches"):
            bad = copy.deepcopy(positive)
            bad["levels"][index][field] = False
            cases.append(bad)
        bad = copy.deepcopy(positive)
        bad["levels"][index]["lod"] = 10
        cases.append(bad)
    for case in cases:
        assert not after.valid_probe_report(case), case
    report = {"passed": True, "changed_input_pins": {p: after.EXPECTED[p] for p in changed},
              "unchanged_input_pin_count": len(after.EXPECTED) - 4,
              "engine_and_error_gates_unchanged": True,
              "all_runner_functions_except_schema_labels_in_main_unchanged": True,
              "positive_fixtures": 1, "negative_fixtures": len(cases)}
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    print("[SourceMatrixPins] PASS: four exact refreshed pins; seven unchanged pins; one positive and %d negative acceptance fixtures" % len(cases))

if __name__ == "__main__":
    main()
