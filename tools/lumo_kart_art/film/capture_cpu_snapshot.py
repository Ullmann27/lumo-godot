#!/usr/bin/env python3
"""Bounded real Godot snapshot producer for the existing CPU film authoring path."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import resource
import shutil
import signal
import subprocess
import sys
import time

from snapshot_contract import (
    ENGINE_SHA256, ENGINE_VERSION, GIT_SHA, TRACKS, file_record, log_errors,
    read_json, sha256, snapshot_problems, validate_supervised_snapshot, verified_file,
)

GDSCRIPTS = ("action_storyboard.gd", "capture_action_section.gd", "scene_snapshot.gd",
             "label_raster_transfer.gd", "export_action_snapshot.gd")


def memory_available() -> int:
    for line in Path("/proc/meminfo").read_text().splitlines():
        if line.startswith("MemAvailable:"):
            return int(line.split()[1]) * 1024
    raise RuntimeError("Actual available-memory observation missing")


def fresh_directory(path: Path) -> Path:
    path = path.absolute()
    if path.exists() or path.is_symlink() or any(parent.is_symlink() for parent in path.parents):
        raise ValueError("Fresh output under real directories required")
    if not path.parent.is_dir():
        raise ValueError("Existing output parent required")
    path.mkdir()
    return path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--section", type=int, choices=range(3), required=True)
    parser.add_argument("--frame", type=int, choices=range(144), required=True)
    parser.add_argument("--timeout", type=int, default=120)
    args = parser.parse_args()
    if not 1 <= args.timeout <= 120:
        raise ValueError("This authoring step is limited to 120 seconds")
    candidate_root = args.candidate.resolve(strict=True)
    candidate_path = candidate_root / "candidate.json"
    candidate = read_json(candidate_path)
    commit = candidate.get("source", {}).get("commit", "")
    if (candidate.get("schema") != "game.native-candidate/v1"
            or candidate.get("status") != "candidate_available"
            or candidate.get("source", {}).get("repository") != "Ullmann27/lumo-godot"
            or not isinstance(commit, str) or not GIT_SHA.fullmatch(commit)
            or candidate.get("minimum_runtime", {}).get("status") != "passed"
            or candidate.get("minimum_runtime", {}).get("source_integrity", {}).get("passed") is not True
            or candidate.get("engine") != {"version": ENGINE_VERSION, "binary_sha256": ENGINE_SHA256}):
        raise ValueError("Verified original native candidate required")
    artifact = candidate.get("artifact", {})
    if artifact.get("path") != "lumo3d.pck" or artifact.get("kind") != "pck" or artifact.get("source_commit") != commit:
        raise ValueError("Exact original PCK required")
    pck = verified_file(candidate_root, {key: artifact[key] for key in ("path", "bytes", "sha256")})
    sidecar = verified_file(candidate_root, candidate["source_sidecar"])
    manifest = verified_file(candidate_root, candidate["source_manifest"])
    engine = args.engine.resolve(strict=True)
    if sha256(engine) != ENGINE_SHA256:
        raise ValueError("Engine bytes differ from reviewed Godot4.6.3")
    available = memory_available()
    free = shutil.disk_usage(args.output.absolute().parent).free
    if available < 2 * 1024 ** 3 or free < 512 * 1024 ** 2:
        raise RuntimeError("Conservative snapshot resource reservation unavailable")
    version = subprocess.run([str(engine), "--version"], capture_output=True, text=True, timeout=10, check=True)
    if version.stdout.strip() != ENGINE_VERSION or version.stderr.strip():
        raise ValueError("Unexpected engine version observation")
    root = fresh_directory(args.output)
    authoring = root / "authoring"
    authoring.mkdir()
    inputs = [candidate_path, sidecar, manifest, pck, engine]
    before = {str(path): sha256(path) for path in inputs}
    shutil.copyfile(candidate_path, root / "native-candidate.json")
    shutil.copyfile(sidecar, root / "native-source.json")
    shutil.copyfile(manifest, root / "native-source-files.json")
    tool_root = Path(__file__).resolve().parent
    for name in (*GDSCRIPTS, "capture_cpu_snapshot.py", "snapshot_contract.py"):
        source = tool_root / name
        if source.is_symlink():
            raise ValueError("Authoring source symlink rejected")
        before[str(source)] = sha256(source)
        shutil.copyfile(source, authoring / name)
    cwd, profile = root / "empty-cwd", root / "profile"
    cwd.mkdir()
    profile.mkdir()
    argv = [str(engine), "--headless", "--single-threaded-scene", "--audio-driver", "Dummy",
            "--max-fps", "60", "--main-pack", str(pck), "--script", str(authoring / "export_action_snapshot.gd"),
            "--", "--output=" + str(root / "scene"), "--section=" + str(args.section),
            "--sample-frame=" + str(args.frame), "--source-commit=" + commit]
    environment = {**os.environ, "XDG_DATA_HOME": str(profile)}
    log_path = root / "capture.log"
    started = time.monotonic()
    timed_out = False
    with log_path.open("xb") as log:
        process = subprocess.Popen(argv, cwd=cwd, env=environment, stdout=log,
                                   stderr=subprocess.STDOUT, start_new_session=True)
        try:
            code = process.wait(timeout=args.timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            os.killpg(process.pid, signal.SIGTERM)
            try:
                code = process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                code = process.wait(timeout=5)
    failures = []
    if code != 0 or timed_out:
        failures.append(f"Capture exit={code}, timed_out={timed_out}")
    text = log_path.read_text(encoding="utf-8", errors="strict")
    failures.extend(log_errors(text))
    marker = f"[KartActionCapture] SAMPLE track={TRACKS[args.section]} frames=1"
    if text.splitlines().count(marker) != 1:
        failures.append("Missing unique real capture completion marker")
    snapshot_path, glb_path = root / "scene/snapshot.json", root / "scene/original-scene.glb"
    if not snapshot_path.is_file() or not glb_path.is_file():
        failures.append("Missing actual snapshot or GLB")
    else:
        snapshot = read_json(snapshot_path)
        failures.extend(snapshot_problems(snapshot, commit=commit, section=args.section, frame=args.frame))
        if sha256(glb_path) != snapshot.get("glb_sha256"):
            failures.append("GLB differs from exporter report")
    for path, digest in before.items():
        if not Path(path).is_file() or sha256(Path(path)) != digest:
            failures.append("Original input changed: " + path)
    files = [file_record(path, root) for path in sorted(root.rglob("*"))
             if path.is_file() and not path.is_relative_to(profile)]
    receipt = {
        "schema": "lumo.kart-cpu-snapshot-execution/v1",
        "status": "captured" if not failures else "failed", "exit_code": code,
        "timed_out": timed_out, "failures": failures, "product_commit": commit,
        "pck_sha256": artifact["sha256"], "engine": {"version": ENGINE_VERSION, "sha256": ENGINE_SHA256},
        "section": args.section, "frame": args.frame, "argv": argv,
        "finished_at": datetime.now(timezone.utc).isoformat(),
        "elapsed_seconds": time.monotonic() - started,
        "children_peak_rss_kib": resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,
        "preflight": {"available_memory_bytes": available, "output_free_bytes": free},
        "input_sha256_before_and_after": before, "files": files,
        "native_raster_equivalent": False, "full_film_accepted": False,
    }
    receipt_path = root / "execution.json"
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
    if not failures:
        try:
            validate_supervised_snapshot(root)
        except (OSError, ValueError, TypeError, KeyError) as error:
            receipt["status"] = "failed"
            failures.append("Final evidence validation: " + str(error))
            receipt_path.write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"receipt": str(receipt_path), "status": receipt["status"], "failures": failures}))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
