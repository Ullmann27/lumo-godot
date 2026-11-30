#!/usr/bin/env python3
"""Verify a supervised CPU authoring snapshot; never grants product acceptance."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re

ENGINE_SHA256 = "f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3"
ENGINE_VERSION = "4.6.3.stable.official.7d41c59c4"
TRACKS = ("windwerk_3000", "apex_lagune", "tiefenrausch")
ERROR_LINE = re.compile(
    r"^\s*(?:SCRIPT ERROR|ERROR|WARNING)\s*:|ObjectDB instances leaked|resources still in use at exit",
    re.IGNORECASE | re.MULTILINE,
)
SHA256 = re.compile(r"[a-f0-9]{64}\Z")
GIT_SHA = re.compile(r"[a-f0-9]{40}\Z")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def read_json(path: Path):
    def unique_pairs(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"Duplicate JSON key: {key}")
            result[key] = value
        return result
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_pairs)


def file_record(path: Path, root: Path) -> dict:
    return {"path": path.relative_to(root).as_posix(), "bytes": path.stat().st_size,
            "sha256": sha256(path)}


def verified_file(root: Path, row: dict) -> Path:
    if not isinstance(row, dict) or set(row) != {"path", "bytes", "sha256"}:
        raise ValueError("Complete file binding required")
    relative = row["path"]
    if not isinstance(relative, str) or not relative or "\\" in relative:
        raise ValueError("Invalid artifact path")
    path = Path(relative)
    if path.is_absolute() or any(part in (".", "..") for part in path.parts):
        raise ValueError("Artifact escapes snapshot directory")
    target = root / path
    current = target
    while current != root:
        if current.is_symlink():
            raise ValueError("Snapshot artifact symlink rejected")
        current = current.parent
    if not target.is_file() or not isinstance(row["bytes"], int) or isinstance(row["bytes"], bool):
        raise ValueError("Regular bound file required")
    if not isinstance(row["sha256"], str) or not SHA256.fullmatch(row["sha256"]):
        raise ValueError("Invalid artifact digest")
    if target.stat().st_size != row["bytes"] or sha256(target) != row["sha256"]:
        raise ValueError("Artifact changed: " + relative)
    return target


def log_errors(text: str) -> list[str]:
    return [line for line in text.splitlines() if ERROR_LINE.search(line)]


def snapshot_problems(snapshot: dict, *, commit: str, section: int, frame: int) -> list[str]:
    problems = []
    expected = {
        "schema": "lumo.kart-cpu-snapshot/v1", "source_commit_argument": commit,
        "section": section, "frame": frame, "track": TRACKS[section],
        "failures": [], "nonmesh_visual_nodes_not_transferred": [],
        "native_raster_equivalent": False, "complete_film_accepted": False,
    }
    for key, value in expected.items():
        if type(snapshot.get(key)) is not type(value) or snapshot.get(key) != value:
            problems.append("Snapshot mismatch: " + key)
    if snapshot.get("actual_skinned_vertices", 0) < 1000 or snapshot.get("mesh_instances", 0) < 3:
        problems.append("Original driver and fleet geometry missing")
    return problems


def validate_supervised_snapshot(directory: Path) -> tuple[dict, dict, Path]:
    """Recompute log/artifact checks even when a producer claimed exit zero."""
    root = directory.absolute()
    if root.is_symlink() or any(parent.is_symlink() for parent in root.parents):
        raise ValueError("Real snapshot directory required")
    if (root / "execution.json").is_symlink():
        raise ValueError("Execution receipt symlink rejected")
    receipt = read_json(root / "execution.json")
    if receipt.get("schema") != "lumo.kart-cpu-snapshot-execution/v1":
        raise ValueError("Supervised execution receipt required")
    if (receipt.get("status") != "captured" or receipt.get("exit_code") != 0
            or receipt.get("timed_out") is not False or receipt.get("failures") != []
            or receipt.get("full_film_accepted") is not False
            or receipt.get("native_raster_equivalent") is not False):
        raise ValueError("Snapshot execution did not pass")
    if receipt.get("engine") != {"version": ENGINE_VERSION, "sha256": ENGINE_SHA256}:
        raise ValueError("Reviewed Godot binary binding required")
    commit = receipt.get("product_commit", "")
    if not isinstance(commit, str) or not GIT_SHA.fullmatch(commit):
        raise ValueError("Exact original source commit required")
    section, frame = receipt.get("section"), receipt.get("frame")
    if type(section) is not int or section not in range(3) or type(frame) is not int or frame not in range(144):
        raise ValueError("Explicit storyboard frame required")
    rows = receipt.get("files")
    if not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows):
        raise ValueError("Bound execution files required")
    paths = [row.get("path") for row in rows]
    if len(paths) != len(set(paths)):
        raise ValueError("Duplicate artifact binding")
    required = {"capture.log", "scene/snapshot.json", "scene/capture.json", "scene/original-scene.glb",
                "native-candidate.json", "native-source.json", "native-source-files.json"}
    if not required.issubset(paths):
        raise ValueError("Incomplete snapshot evidence")
    verified = {row["path"]: verified_file(root, row) for row in rows}
    log = verified["capture.log"].read_text(encoding="utf-8", errors="strict")
    if log_errors(log):
        raise ValueError("Real engine diagnostics reject snapshot")
    marker = f"[KartActionCapture] SAMPLE track={TRACKS[section]} frames=1"
    if log.splitlines().count(marker) != 1:
        raise ValueError("Missing unique actual capture marker")
    snapshot = read_json(verified["scene/snapshot.json"])
    problems = snapshot_problems(snapshot, commit=commit, section=section, frame=frame)
    if problems:
        raise ValueError("; ".join(problems))
    glb = verified["scene/original-scene.glb"]
    if sha256(glb) != snapshot.get("glb_sha256"):
        raise ValueError("Scene differs from exporter receipt")
    candidate = read_json(verified["native-candidate.json"])
    sidecar = read_json(verified["native-source.json"])
    artifact = candidate.get("artifact", {})
    if (candidate.get("schema") != "game.native-candidate/v1"
            or candidate.get("source", {}).get("repository") != "Ullmann27/lumo-godot"
            or candidate.get("source", {}).get("commit") != commit
            or artifact.get("sha256") != receipt.get("pck_sha256")
            or artifact.get("source_commit") != commit or artifact.get("kind") != "pck"
            or sidecar.get("revision") != commit or sidecar.get("pck_sha256") != receipt.get("pck_sha256")
            or sidecar.get("bytes") != artifact.get("bytes")):
        raise ValueError("Original native candidate binding differs")
    for key, name in (("source_sidecar", "native-source.json"),
                      ("source_manifest", "native-source-files.json")):
        record = candidate.get(key, {})
        path = verified[name]
        if path.stat().st_size != record.get("bytes") or sha256(path) != record.get("sha256"):
            raise ValueError("Original candidate evidence changed: " + name)
    for key, name in (("exporter_sha256", "export_action_snapshot.gd"),
                      ("transfer_sha256", "scene_snapshot.gd"),
                      ("storyboard_sha256", "action_storyboard.gd")):
        path = verified.get("authoring/" + name)
        if path is None or sha256(path) != snapshot.get(key):
            raise ValueError("Actual authoring source binding missing: " + name)
    return receipt, snapshot, glb
