#!/usr/bin/env python3
"""Run a pinned Godot review on the existing native desktop and retain evidence.

This uses the desktop's normal display connection. It does not start a display
server, change access permissions, or treat replay timings as device FPS.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import resource
import shutil
import subprocess
import time


ENGINE_SHA256 = "f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3"
PARTS = ("water_and_drift", "water_active", "water_clear", "water_recovery", "coast_drift",
         "tiefenrausch", "apex_lagune", "bay", "states")


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(project: Path, *arguments: str) -> str:
    return subprocess.check_output(
        ["git", "-C", str(project), *arguments], text=True
    ).strip()


def memory_available() -> int | None:
    for line in Path("/proc/meminfo").read_text().splitlines():
        if line.startswith("MemAvailable:"):
            return int(line.split()[1]) * 1024
    return None


def capture_file_counts(files: list[dict]) -> dict[str, int]:
    """Count retained capture files independently of the final runtime report.

    These are file counts, not a gameplay, image-quality or device-FPS verdict.
    A terminated process may have written valid partial evidence already.
    """
    paths = [row["path"] for row in files if row["path"].startswith("captures/")]
    return {
        "saved_capture_png_count": sum(path.endswith(".png") for path in paths),
        "saved_capture_jpeg_count": sum(path.endswith((".jpg", ".jpeg")) for path in paths),
        "saved_capture_frame_metadata_count": sum(path.endswith("_frame.json") for path in paths),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=("import", "boost_owner", *PARTS))
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--summary", type=Path, required=True)
    args = parser.parse_args()
    project, engine = args.project.resolve(), args.engine.resolve()
    output, summary = args.output.resolve(), args.summary.resolve()
    if output.exists() and any(output.iterdir()):
        parser.error("Use a new output directory; earlier evidence is never overwritten.")
    if digest(engine) != ENGINE_SHA256:
        parser.error("Executable does not match the verified official Godot 4.6.3 binary.")
    version = subprocess.check_output([str(engine), "--version"], text=True).strip()
    if version != "4.6.3.stable.official.7d41c59c4":
        parser.error(f"Unexpected engine version: {version}")
    output.mkdir(parents=True, exist_ok=True)
    summary.parent.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(output / "isolated_userdata")
    command = [str(engine), "--path", str(project)]
    report_path: Path | None = None
    if args.stage == "import":
        command += ["--headless", "--editor", "--import"]
    elif args.stage == "boost_owner":
        command += ["--headless", "--script",
                    "res://scripts/tests/kart_drive_fx_regression.gd",
                    "--", "--boost-owner-only"]
    else:
        if not env.get("DISPLAY"):
            parser.error("A normal existing desktop display is required for rendered evidence.")
        command += ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy",
                    "--resolution", "1280x720", "--position", "0,0", "--script",
                    "res://scripts/tests/kart_reference_runtime_capture.gd", "--",
                    "--part=" + args.stage, "--capture=" + str(output / "captures"),
                    "--scene-inventory"]
        report_path = output / "captures" / ("runtime_" + args.stage + ".json")
    facts = {
        "stage": args.stage, "source_commit": git(project, "rev-parse", "HEAD"),
        "engine": version, "engine_sha256": ENGINE_SHA256,
        "os": platform.platform(), "command": command,
        "tracked_changes_before": git(project, "status", "--porcelain", "--untracked-files=no"),
        "mem_available_before_bytes": memory_available(),
        "device_fps_measured": False, "fold7_tested": False,
        "input": "scripted fixture or deterministic controller; no human playtest",
        "state": "running",
    }
    summary.write_text(json.dumps(facts, indent=2) + "\n")
    log_path = output / "engine.log"
    start = time.monotonic()
    with log_path.open("wb") as log:
        try:
            process = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT,
                                     cwd=project, env=env, timeout=1800)
            exit_code = process.returncode
        except subprocess.TimeoutExpired:
            exit_code = 124
    log_text = log_path.read_text(errors="replace")
    errors = [line for line in log_text.splitlines()
              if re.search(r"(?:SCRIPT ERROR|ERROR:|Assertion failed)", line)]
    report = json.loads(report_path.read_text()) if report_path and report_path.exists() else None
    output_files = [{"path": str(p.relative_to(output)), "bytes": p.stat().st_size}
                    for p in sorted(output.rglob("*")) if p.is_file()]
    facts.update({
        "state": "completed", "exit_code": exit_code,
        "wall_seconds": time.monotonic() - start,
        "process_peak_rss_linux_kib": resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,
        "mem_available_after_bytes": memory_available(),
        "engine_error_count": len(errors), "engine_error_lines": errors[:30],
        "tracked_changes_after": git(project, "status", "--porcelain", "--untracked-files=no"),
        "log": str(log_path), "log_sha256": digest(log_path),
        "output_files": output_files,
        "probe_sha256": digest(Path(__file__)),
        "runtime_report_available": report is not None,
        "runtime_report_passed": report.get("passed") if report else None,
        "report_rendered_frame_count": len(report.get("rendered_frame_observations", [])) if report else None,
        "adapter": report.get("adapter") if report else None,
        "renderer": report.get("rendering_method") if report else None,
    })
    facts.update(capture_file_counts(output_files))
    facts["passed"] = exit_code == 0 and not errors and not facts["tracked_changes_after"]
    if args.stage == "boost_owner":
        facts["passed"] &= "[KartDriveFxOwner] PASS" in log_text
    elif report_path is not None:
        facts["passed"] &= bool(report and report.get("passed") and
                                report.get("image_capture_available") and facts["report_rendered_frame_count"])
    summary.write_text(json.dumps(facts, indent=2) + "\n")
    shutil.copy2(summary, output / "run_summary.json")
    print(json.dumps({key: facts[key] for key in ("stage", "source_commit", "exit_code", "passed",
                     "engine_error_count", "report_rendered_frame_count", "saved_capture_png_count",
                     "saved_capture_jpeg_count", "saved_capture_frame_metadata_count", "adapter")}, indent=2))
    return 0 if facts["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
