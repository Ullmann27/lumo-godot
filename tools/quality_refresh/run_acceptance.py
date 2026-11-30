#!/usr/bin/env python3
"""Execute pinned Godot checks and record exact, reproducible source evidence.

The existing strict run_godot_probe.py rejects engine errors, unsuccessful exits,
timeouts and missing success markers. This wrapper records source hashes and
keeps test save files isolated. Headless runs never claim graphical acceptance.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import time


ENGINE = "4.6.3.stable.official.7d41c59c4"


def snapshot(root: Path) -> dict:
    hashes = {}
    for directory in (root / "scripts/games", root / "scripts/characters/lumo", root / "assets/shaders"):
        for path in sorted(directory.rglob("*")):
            if path.is_file() and path.suffix in (".gd", ".gdshader", ".gdshaderinc"):
                hashes[str(path.relative_to(root))] = hashlib.sha256(path.read_bytes()).hexdigest()
    return {
        "commit": subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip(),
        "tracked_changes": subprocess.check_output(
            ["git", "-C", str(root), "diff", "HEAD", "--name-only"], text=True
        ).splitlines(),
        "sha256": hashes,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--import-project", action="store_true")
    parser.add_argument("--case", action="append", default=[], metavar="SCRIPT:SUCCESS_MARKER")
    parser.add_argument("--timeout", type=float, default=600.0)
    args = parser.parse_args()
    root = args.root.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    engine = subprocess.check_output([str(args.godot), "--version"], text=True).strip()
    if engine != ENGINE:
        raise RuntimeError("Refusing unreviewed engine: " + engine)
    if not args.import_project and not args.case:
        parser.error("Select --import-project and/or at least one --case")
    environment = dict(os.environ)
    environment["XDG_DATA_HOME"] = str(output / "isolated-user-data")
    environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
    report = {
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "engine": engine,
        "host": {"system": platform.system(), "release": platform.release(), "machine": platform.machine()},
        "renderer": "headless dummy; no image rendering",
        "android_device_measurement": False,
        "visual_acceptance": "NOT_MEASURED",
        "fold7_60_fps": "NOT_MEASURED",
        "runs": [],
    }
    cases: list[tuple[str, str, list[str]]] = []
    common = [str(args.godot), "--headless", "--single-threaded-scene", "--audio-driver", "Dummy", "--path", str(root)]
    if args.import_project:
        cases.append(("import", "Godot Engine v4.6.3", [*common, "--editor", "--import", "--quit"]))
    for value in args.case:
        if ":" not in value:
            parser.error("Each --case needs SCRIPT:SUCCESS_MARKER")
        filename, marker = value.split(":", 1)
        if not filename.endswith(".gd") or Path(filename).name != filename or not marker:
            parser.error("Use a script basename in scripts/tests and a nonempty success marker")
        if not (root / "scripts/tests" / filename).is_file():
            raise FileNotFoundError(filename)
        cases.append((filename.removesuffix(".gd"), marker, [*common, "--script", "res://scripts/tests/" + filename]))
    result = 0
    for name, marker, command in cases:
        before = snapshot(root)
        started = time.monotonic()
        log = output / (name + ".log")
        wrapper = [
            sys.executable, str(root / "tools/run_godot_probe.py"), "--timeout", str(args.timeout),
            "--required", marker, "--log", str(log), "--", *command,
        ]
        completed = subprocess.run(wrapper, cwd=root, env=environment, check=False)
        after = snapshot(root)
        source_changed = before["sha256"] != after["sha256"]
        success = completed.returncode == 0 and not source_changed
        report["runs"].append({
            "name": name, "command": command, "required_success_marker": marker,
            "exit_code": completed.returncode, "wall_seconds": round(time.monotonic() - started, 3),
            "source_changed_during_run": source_changed, "source": before,
            "status": "PASS" if success else "FAIL", "log": log.name,
            "log_sha256": hashlib.sha256(log.read_bytes()).hexdigest() if log.exists() else None,
        })
        report["status"] = "PASS" if all(item["status"] == "PASS" for item in report["runs"]) else "FAIL"
        (output / "acceptance.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
        if not success:
            result = 1
            if name == "import":
                break
    print(json.dumps({"status": report.get("status", "NOT_RUN"), "runs": len(report["runs"]), "report": str(output / "acceptance.json")}))
    return result


if __name__ == "__main__":
    raise SystemExit(main())
