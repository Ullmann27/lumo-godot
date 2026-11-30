#!/usr/bin/env python3
"""Isolate renderer/import-thread settings without changing production resources.

The GLBs/import profiles are pinned to measured commit 72cd. The helper and
prepared resources use the explicitly pinned schema-3 object IDs below. This
captures differences; a completed matrix never asserts production acceptance.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import time

BASE_COMMIT = "72cd124f37d7bca04bcb4d772718176cf0baacc2"
ENGINE_SHA256 = "f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3"
EXPECTED = {
    "assets/kart/production/meshy/comet.glb": "f82dc389b0d3f6498e0b5331b8e26c45c4b1fc60",
    "assets/kart/production/meshy_lods/comet_lod1.glb": "dda7f71c51995017ffb94d380ca3d8a3e5c7c261",
    "assets/kart/production/meshy_lods/comet_lod2.glb": "0d5a1b08be29253f5e636cd8447057da3cf4b0b5",
    "assets/kart/production/meshy_feedback/comet_lod0.res": "1e2628d20864ec5d44b3baa6d15e61efb7c3bcb0",
    "assets/kart/production/meshy_feedback/comet_lod1.res": "328ad32b6cc8c8d3fff4961603cec90856f33caa",
    "assets/kart/production/meshy_feedback/comet_lod2.res": "6716e6518763ca0637ae2c7f17370c38e3d230ff",
    "scripts/games/kart_meshy_feedback.gd": "9b7f87e7aadc5285c883cf59eabff6b35c4b0a25",
    "scripts/games/kart_meshy_feedback.gd.uid": "246f8791204d92fb73decfde91a86c4d415d0d24",
    "assets/kart/production/meshy/comet.glb.import": "9ac57741e8dd9dbf05d47a1454c2d3aabb9d1f3f",
    "assets/kart/production/meshy_lods/comet_lod1.glb.import": "58a4b73f54245fe37a213537aa028305ad4606bd",
    "assets/kart/production/meshy_lods/comet_lod2.glb.import": "75a2b602859e5c4d30d641db6cd575d13d271e66"
}
ERROR_PATTERN = re.compile(r"SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:|\] FAIL")


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_record(path: Path) -> dict:
    data = path.read_bytes()
    return {
        "bytes": len(data),
        "sha256": digest(data),
        "git_blob": hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest(),
    }


def snapshot(root: Path, paths: list[str]) -> dict:
    return {name: file_record(root / name) if (root / name).is_file() else None for name in paths}


def emit(kind: str, value: dict) -> None:
    print("[MeshyFreshImport] " + kind + " " + json.dumps(value, separators=(",", ":"), allow_nan=False), flush=True)


def run_process(command: list[str], log_path: Path, timeout: int, env: dict) -> dict:
    started = time.monotonic()
    timed_out = False
    with log_path.open("wb") as stream:
        try:
            process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout, env=env, check=False)
            returncode = process.returncode
        except subprocess.TimeoutExpired:
            returncode = 124
            timed_out = True
    log = log_path.read_text(errors="replace")
    errors = [line for line in log.splitlines() if ERROR_PATTERN.search(line)]
    return {
        "exit_code": returncode, "timed_out": timed_out,
        "elapsed_seconds": round(time.monotonic() - started, 6),
        "log_file": log_path.name, "log_sha256": digest(log_path.read_bytes()),
        "engine_errors": errors, "accepted": returncode == 0 and not errors,
    }


def numeric_difference(left: bytes, right: bytes, integer: bool = False) -> dict:
    if left == right:
        return {"equal": True, "bytes": len(left), "changed_components": 0, "max_absolute_delta": 0.0}
    result = {"equal": False, "left_bytes": len(left), "right_bytes": len(right)}
    if len(left) != len(right) or len(left) % 4:
        return result
    code = "<i" if integer else "<f"
    count = 0
    maximum = 0.0
    first = []
    finite = True
    for offset in range(0, len(left), 4):
        a = struct.unpack_from(code, left, offset)[0]
        b = struct.unpack_from(code, right, offset)[0]
        if not math.isfinite(a) or not math.isfinite(b):
            finite = False
            continue
        if a != b:
            count += 1
            maximum = max(maximum, abs(a - b))
            if len(first) < 5:
                first.append({"component": offset // 4, "left": a, "right": b})
    result.update(changed_components=count, max_absolute_delta=maximum, all_finite=finite, first_differences=first)
    return result


def compare_cells(left: dict, right: dict, output_root: Path) -> dict:
    comparisons = []
    for a, b in zip(left["probe"]["levels"], right["probe"]["levels"]):
        channels = []
        for sa, sb in zip(a["surfaces"], b["surfaces"]):
            decoded = {}
            for name, va in sa["decoded_channels"].items():
                vb = sb["decoded_channels"].get(name, {})
                entry = {"equal": va["variant_sha256"] == vb.get("variant_sha256")}
                if "numeric_file" in va and "numeric_file" in vb:
                    entry.update(numeric_difference(
                        (output_root / left["cell"] / va["numeric_file"]).read_bytes(),
                        (output_root / right["cell"] / vb["numeric_file"]).read_bytes(),
                        name in {"index", "bones"}))
                decoded[name] = entry
            channels.append({
                "surface": sa["surface"],
                "same_format": sa["format"] == sb["format"],
                "same_aabb": sa["aabb_variant_sha256"] == sb["aabb_variant_sha256"],
                "same_uv_scale": sa["uv_scale_variant_sha256"] == sb["uv_scale_variant_sha256"],
                "same_ordered_geometry": sa["ordered_geometry_sha256"] == sb["ordered_geometry_sha256"],
                "raw_equal": {k: v["sha256"] == sb["raw_buffers"][k]["sha256"] for k, v in sa["raw_buffers"].items()},
                "packed_parts_equal": {k: v["sha256"] == sb["packed_parts"].get(k, {}).get("sha256") for k, v in sa["packed_parts"].items()},
                "decoded": decoded,
            })
        comparisons.append({
            "lod": a["lod"], "same_body_fingerprint": a["actual_body_fingerprint"] == b["actual_body_fingerprint"],
            "same_frame": a["mesh_frame"] == b["mesh_frame"], "same_faces": a["faces_sha256"] == b["faces_sha256"],
            "same_surface_count": len(a["surfaces"]) == len(b["surfaces"]), "surfaces": channels,
        })
    return {"left": left["cell"], "right": right["cell"], "levels": comparisons}


def valid_probe_report(report: dict) -> bool:
    """A historical raw-hash mismatch is allowed only with the real bounded gate."""
    if not isinstance(report, dict) or report.get("errors") != []:
        return False
    levels = report.get("levels")
    if not isinstance(levels, list) or len(levels) != 3:
        return False
    if any(not isinstance(row, dict) for row in levels):
        return False
    return (
        [row.get("lod") for row in levels] == [0, 1, 2]
        and all(row.get("body_binding_matches") is True for row in levels)
        and all(row.get("prepared_geometry_fingerprint_matches") is True for row in levels)
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--probe", type=Path, required=True)
    parser.add_argument("--work-root", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    source = args.source_root.resolve()
    engine = args.godot.resolve()
    probe = args.probe.resolve()
    work = args.work_root.resolve()
    output = args.output_dir.resolve()
    if not source.is_dir() or not engine.is_file() or not probe.is_file():
        raise RuntimeError("source, engine and probe must exist")
    if work == source or source in work.parents or work == output:
        raise RuntimeError("matrix work directory must be separate from source and output")
    if work.exists():
        raise RuntimeError("matrix work directory already exists; fresh import is required")
    output.mkdir(parents=True, exist_ok=True)
    work.mkdir(parents=True)
    engine_record = file_record(engine)
    if engine_record["sha256"] != ENGINE_SHA256:
        raise RuntimeError("engine binary does not match the actually observed 4.6.3 release")
    paths = list(EXPECTED)
    baseline = snapshot(source, paths)
    invalid = [p for p, expected in EXPECTED.items() if baseline[p] is None or baseline[p]["git_blob"] != expected]
    if invalid:
        raise RuntimeError("source differs from the pinned geometry/schema-3 objects: " + ", ".join(invalid))
    provenance = {
        "geometry_base_commit": BASE_COMMIT, "feedback_schema": 3, "engine": engine_record,
        "source": baseline, "probe": file_record(probe), "runner": file_record(Path(__file__)),
        "scope": "Three identical Comet GLBs/import profiles; two requested headless renderers by two importer thread settings.",
    }
    (output / "provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")
    emit("PROVENANCE", provenance)
    records = []
    failures = []
    for renderer in ("gl_compatibility", "forward_plus"):
        for threads in (False, True):
            cell = renderer + ("_threads_true" if threads else "_threads_false")
            project = work / cell
            result_dir = output / cell
            project.mkdir()
            result_dir.mkdir()
            for relative in paths:
                target = project / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source / relative, target)
            config = (
                'config_version=5\n[application]\nconfig/name="Lumo isolated import diagnosis"\n'
                '[editor]\nimport/use_multiple_threads=' + str(threads).lower() + '\n'
                '[rendering]\nrenderer/rendering_method="' + renderer + '"\n'
            )
            (project / "project.godot").write_text(config)
            checked_paths = paths + ["project.godot"]
            before = snapshot(project, checked_paths)
            env = dict(os.environ)
            env.update(XDG_DATA_HOME=str(project / "user-data"), XDG_CONFIG_HOME=str(project / "user-config"), XDG_CACHE_HOME=str(project / "user-cache"))
            base = [str(engine), "--headless", "--single-threaded-scene", "--path", str(project), "--rendering-method", renderer]
            imported = run_process(base + ["--editor", "--quit"], result_dir / "import.log", 180, env)
            after_import = snapshot(project, checked_paths)
            changed_import = [p for p in checked_paths if before[p] != after_import[p]]
            record = {
                "cell": cell, "renderer": renderer, "import_threads": threads, "import": imported,
                "source_before": before, "source_after_import": after_import,
                "source_changed_on_import": changed_import, "probe": None,
            }
            if not imported["accepted"]:
                failures.append(cell + ": import exited unsuccessfully or logged an engine error")
            elif changed_import:
                failures.append(cell + ": source changed during fresh import")
            else:
                parsed = run_process(base + ["--check-only", "--script", str(probe)], result_dir / "parse.log", 60, env)
                record["parse"] = parsed
                if not parsed["accepted"]:
                    failures.append(cell + ": probe parsing failed")
                else:
                    executed = run_process(base + ["--script", str(probe), "--", "--cell=" + cell, "--output-dir=" + str(result_dir)], result_dir / "probe.log", 120, env)
                    record["execution"] = executed
                    if not executed["accepted"]:
                        failures.append(cell + ": probe execution failed")
                    elif (result_dir / "report.json").is_file():
                        record["probe"] = json.loads((result_dir / "report.json").read_text())
                        if not valid_probe_report(record["probe"]):
                            failures.append(cell + ": schema-3 body or prepared-geometry binding did not pass for all three levels")
                    else:
                        failures.append(cell + ": probe did not write its report")
            after_probe = snapshot(project, checked_paths)
            record["source_after_probe"] = after_probe
            record["source_changed_after_probe"] = [p for p in checked_paths if before[p] != after_probe[p]]
            if record["source_changed_after_probe"]:
                failures.append(cell + ": source changed during probe")
            records.append(record)
            (result_dir / "cell.json").write_text(json.dumps(record, indent=2) + "\n")
            emit("CELL", record)
    complete = [r for r in records if r["probe"] is not None]
    comparisons = [compare_cells(complete[0], other, output) for other in complete[1:]] if complete else []
    original_after = snapshot(source, paths)
    unchanged = original_after == baseline
    if not unchanged:
        failures.append("original source changed during matrix")
    report = {
        "geometry_base_commit": BASE_COMMIT, "feedback_schema": 3, "cells": len(records), "completed_cells": len(complete),
        "original_source_unchanged": unchanged, "original_source_after": original_after,
        "comparisons": comparisons, "failures": failures,
        "interpretation": "Capture only. Actual production body-hash agreement is reported per level and is not waived.",
    }
    (output / "summary.json").write_text(json.dumps(report, indent=2) + "\n")
    emit("SUMMARY", report)
    print("[MeshyFreshImport] " + ("FAIL" if failures else "CAPTURED") + ": 4 fresh-import cells", flush=True)
    return 1 if failures or len(complete) != 4 else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print("[MeshyFreshImport] FAIL: " + str(error), file=sys.stderr, flush=True)
        raise SystemExit(1)
