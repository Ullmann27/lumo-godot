#!/usr/bin/env python3
"""Check the exact video-grade test delta and parse it without a product import."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

EXPECTED_ENGINE_VERSION = "4.6.3.stable.official.7d41c59c4"
EXPECTED_ENGINE_SHA256 = "f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3"
EXPECTED = {
    "before-kart_video_visual_regression.gd.txt": "642cda7e31c66a9435a8d915bb54a1245af9c624",
    "scripts/tests/kart_video_visual_regression.gd": "71bcd8d86418b9772d6219c5c5313936b4d6bc17",
    "scripts/games/kart_visual_grade.gd": "c09d479e18075f97af3d2af28ec7e63f0356cfc6",
}
ERROR = re.compile(r"SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:")

def git_blob(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()

def bindings(root: Path) -> dict:
    result = {}
    for name, expected in EXPECTED.items():
        raw = (root / name).read_bytes()
        actual = git_blob(raw)
        if actual != expected:
            raise ValueError("Unexpected source bytes: " + name)
        result[name] = {"git_blob": actual, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
    return result

def invoke(command: list[str], log: Path, seconds: int) -> dict:
    try:
        result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                timeout=seconds, check=False)
        raw, code, timed_out = result.stdout, result.returncode, False
    except subprocess.TimeoutExpired as error:
        raw, code, timed_out = error.stdout or b"", None, True
    log.write_bytes(raw)
    return {"command": command, "timeout_seconds": seconds, "returncode": code,
            "timed_out": timed_out, "log": log.name, "log_bytes": len(raw),
            "log_sha256": hashlib.sha256(raw).hexdigest(),
            "text": raw.decode("utf-8", errors="replace")}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--fixture", type=Path, required=True,
                        help="Minimal project containing the three exact files in EXPECTED.")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    fixture = args.fixture.resolve()
    engine = args.godot.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("--output must be a new or empty evidence directory")
    report = {"schema_version": 1, "status": "RUNNING",
              "scope": "Exact source delta and isolated Godot parser only; no product import, rendered video, or runtime acceptance.",
              "commands": [], "source_revision_before": "72cd124f37d7bca04bcb4d772718176cf0baacc2"}
    passed = False
    before_bindings = None
    try:
        before_bindings = bindings(fixture)
        before = (fixture / "before-kart_video_visual_regression.gd.txt").read_bytes()
        after = (fixture / "scripts/tests/kart_video_visual_regression.gd").read_bytes()
        old = b"\tassert(env.adjustment_saturation >= 1.07)\n"
        new = b'\tassert(is_equal_approx(env.adjustment_saturation, float(visual.saturation)),\n\t\t"WorldEnvironment saturation must match the authored track profile")\n'
        if before.count(old) != 1 or before.replace(old, new) != after:
            raise ValueError("Unexpected change beyond the exact saturation assertion")
        profile = (fixture / "scripts/games/kart_visual_grade.gd").read_text()
        if '\t\t"sonnenhafen":\n\t\t\tprofile.contrast = 1.10\n\t\t\tprofile.saturation = 1.02\n' not in profile:
            raise ValueError("The unchanged Sonnenhafen profile lost its authored 1.02 saturation")
        project_bytes = (fixture / "project.godot").read_bytes()
        engine_sha = hashlib.sha256(engine.read_bytes()).hexdigest()
        if engine_sha != EXPECTED_ENGINE_SHA256:
            raise ValueError("Unexpected actual Godot engine bytes")
        report.update({"engine_sha256": engine_sha, "engine_expected_version": EXPECTED_ENGINE_VERSION,
                       "source_bindings_before": before_bindings, "single_exact_assertion_substitution": True,
                       "unchanged_source_sonnenhafen_saturation": 1.02,
                       "fixture_project_sha256": hashlib.sha256(project_bytes).hexdigest()})
        version = invoke([str(engine), "--version"], output / "engine-version.log", 15)
        report["commands"].append({key: value for key, value in version.items() if key != "text"})
        if version["returncode"] != 0 or version["text"].strip() != EXPECTED_ENGINE_VERSION:
            raise ValueError("Unexpected actual Godot version")
        checked = invoke([str(engine), "--headless", "--single-threaded-scene",
                          "--path", str(fixture), "--check-only",
                          "--script", "res://scripts/tests/kart_video_visual_regression.gd"],
                         output / "parser.log", 60)
        report["commands"].append({key: value for key, value in checked.items() if key != "text"})
        if checked["returncode"] != 0 or ERROR.search(checked["text"]):
            raise ValueError("The exact corrected video test failed its isolated parser check")
        after_bindings = bindings(fixture)
        if after_bindings != before_bindings:
            raise ValueError("Source bytes changed during the parser check")
        report.update({"source_bindings_after": after_bindings, "sources_unchanged": True,
                       "status": "PASS", "actual_video_runtime": "PENDING_FOLLOWUP_CI"})
        passed = True
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report.update({"status": "FAIL", "failure": str(error)})
    finally:
        report["runner_git_blob"] = git_blob(Path(__file__).read_bytes())
        (output / "result.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if passed else 1

if __name__ == "__main__":
    raise SystemExit(main())
