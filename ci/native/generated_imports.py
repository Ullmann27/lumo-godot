"""Bind fresh Godot import outputs before QA and reject every later mutation.

This module neither changes nor deletes product files. Its exact path policy is
specific to one source tree and one unchanged, successful import step.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import stat
import struct
import subprocess


def git_value(root: Path, *arguments: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *arguments], text=True).strip()


def regular_file(root: Path, name: str) -> Path:
    relative = PurePosixPath(name)
    if relative.is_absolute() or not relative.parts or ".." in relative.parts or str(relative) != name:
        raise ValueError(f"Unsafe import output path: {name}")
    path = root
    for component in relative.parts:
        path = path / component
        if path.is_symlink():
            raise ValueError(f"Import output uses a symbolic link: {name}")
    if not stat.S_ISREG(path.stat().st_mode):
        raise ValueError(f"Import output is not a regular file: {name}")
    return path


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def verify_binding(policy: dict, manifest: dict, job: dict, step: dict) -> None:
    expected = {
        "schema_version": 1,
        "product_commit": manifest["product_commit"],
        "product_tree": manifest["product_tree"],
        "job": job["key"],
        "workflow_blob": job["workflow_blob"],
        "import_step_index": step["index"],
        "import_step_sha256": step["run_sha256"],
        "engine_binary_sha256": manifest["engine"]["binary_sha256"],
    }
    for key, value in expected.items():
        if policy.get(key) != value:
            raise ValueError(f"Generated import policy binding mismatch: {key}")


def verify_output_format(root: Path, entry: dict) -> None:
    name = entry["path"]
    source_name = entry["source_path"]
    path = regular_file(root, name)
    regular_file(root, source_name)
    if git_value(root, "rev-parse", "HEAD:" + source_name) != entry["source_blob"]:
        raise ValueError(f"Generated output source blob mismatch: {name}")
    kind = entry["kind"]
    if kind == "script_uid":
        if source_name + ".uid" != name or not source_name.endswith((".gd", ".gdshader")):
            raise ValueError(f"Invalid UID/source pairing: {name}")
        if path.stat().st_size > 64 or not re.fullmatch(rb"uid://[a-z0-9]{1,20}\n", path.read_bytes()):
            raise ValueError(f"Invalid generated UID format: {name}")
    elif kind == "scene_import":
        if source_name + ".import" != name or not source_name.endswith(".glb") or path.stat().st_size > 65536:
            raise ValueError(f"Invalid scene import/source pairing: {name}")
        text = path.read_text(encoding="utf-8")
        required = ('[remap]', 'importer="scene"', 'type="PackedScene"', '[deps]',
                    'source_file=' + json.dumps("res://" + source_name), '[params]')
        if any(line not in text.splitlines() for line in required):
            raise ValueError(f"Generated scene import has incorrect source metadata: {name}")
        if not re.search(r'^uid="uid://[a-z0-9]{1,20}"$', text, re.MULTILINE):
            raise ValueError(f"Generated scene import has no valid UID: {name}")
    elif kind == "embedded_texture":
        if not source_name.endswith(".glb") or source_name[:-4] + "_0.png" != name:
            raise ValueError(f"Invalid embedded texture/source pairing: {name}")
        with path.open("rb") as stream:
            header = stream.read(33)
        if len(header) != 33 or header[:16] != b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR":
            raise ValueError(f"Generated texture is not a PNG: {name}")
        width, height = struct.unpack(">II", header[16:24])
        if not (0 < width <= 16384 and 0 < height <= 16384):
            raise ValueError(f"Generated texture dimensions are invalid: {name}")
    else:
        raise ValueError(f"Unknown generated import output kind: {kind}")


def record_outputs(root: Path, policy: dict, changes: list[dict]) -> dict:
    """Run exactly once after the bound fresh import, before any regression."""
    if git_value(root, "rev-parse", "HEAD") != policy["product_commit"]:
        raise ValueError("Fresh import product commit mismatch")
    if git_value(root, "rev-parse", "HEAD^{tree}") != policy["product_tree"]:
        raise ValueError("Fresh import product tree mismatch")
    entries = policy["files"]
    expected = {entry["path"] for entry in entries}
    observed = {entry["path"] for entry in changes if entry["status"] == "untracked"}
    if len(expected) != len(entries) or len(observed) != len(changes) or observed != expected:
        raise ValueError("Fresh import has a tracked mutation, unknown output, duplicate or missing expected output")
    records = []
    for entry in entries:
        verify_output_format(root, entry)
        path = regular_file(root, entry["path"])
        records.append({**entry, "bytes": path.stat().st_size, "sha256": digest(path)})
    return {"schema_version": 1, "product_commit": policy["product_commit"],
            "product_tree": policy["product_tree"], "workflow_blob": policy["workflow_blob"],
            "import_step_index": policy["import_step_index"],
            "import_step_sha256": policy["import_step_sha256"],
            "engine_binary_sha256": policy["engine_binary_sha256"],
            "scope": "Exact newly generated files observed after successful fresh import and before QA; no tracked file exemption",
            "files": records}


def check_outputs(root: Path, changes: list[dict], snapshot: dict) -> tuple[list[dict], list[dict]]:
    """Keep tracked/unknown changes fatal and hash-check the complete snapshot."""
    if (git_value(root, "rev-parse", "HEAD") != snapshot["product_commit"] or
            git_value(root, "rev-parse", "HEAD^{tree}") != snapshot["product_tree"]):
        raise ValueError("Product identity changed after import")
    expected = {entry["path"]: entry for entry in snapshot["files"]}
    if len(expected) != len(snapshot["files"]):
        raise ValueError("Duplicate generated import snapshot entry")
    rejected = []
    accepted = []
    seen = set()
    for change in changes:
        name = change["path"]
        entry = expected.get(name)
        if change["status"] != "untracked" or entry is None:
            rejected.append(change)
            continue
        seen.add(name)
        try:
            path = regular_file(root, name)
            if path.stat().st_size != entry["bytes"] or digest(path) != entry["sha256"]:
                raise ValueError("Generated output bytes changed after import")
        except (OSError, ValueError) as error:
            rejected.append({**change, "reason": str(error)})
        else:
            accepted.append(entry)
    for name in sorted(set(expected) - seen):
        rejected.append({"status": "missing_generated_import", "path": name})
    return rejected, accepted
