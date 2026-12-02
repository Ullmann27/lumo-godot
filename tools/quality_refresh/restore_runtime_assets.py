#!/usr/bin/env python3
"""Restore sparse-checkout runtime files only when their Git blob matches HEAD.

This utility never edits existing files, never writes application scripts, and
never accepts a visually similar or older binary as a replacement. Local source
repositories are read only. Missing files remain explicit failures in the report.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile


def blob_hash(data: bytes) -> str:
    header = b"blob " + str(len(data)).encode("ascii") + b"\0"
    return hashlib.sha1(header + data).hexdigest()


def git(root: Path, *args: str) -> bytes:
    environment = dict(os.environ)
    environment["GIT_NO_LAZY_FETCH"] = "1"
    return subprocess.check_output(
        ["git", "-C", str(root), *args], env=environment, stderr=subprocess.DEVNULL
    )


def restore(root: Path, sources: list[Path], prefixes: list[str], reference: str) -> dict:
    commit = git(root, "rev-parse", reference).decode().strip()
    entries: dict[str, str] = {}
    for record in git(root, "ls-tree", "-rz", commit).split(b"\0"):
        if not record:
            continue
        metadata, raw_path = record.split(b"\t", 1)
        mode, kind, raw_sha = metadata.split()
        path = raw_path.decode("utf-8")
        if kind != b"blob" or mode not in (b"100644", b"100755"):
            continue
        if path.endswith((".gd", ".py", ".sh", ".gdshader", ".gdshaderinc")) and not path.startswith("assets/"):
            continue
        if any(path == prefix or path.startswith(prefix.rstrip("/") + "/") for prefix in prefixes):
            entries[path] = raw_sha.decode("ascii")

    restored: list[dict] = []
    unchanged: list[str] = []
    mismatched: list[dict] = []
    missing: list[str] = []
    byte_count = 0
    for relative, expected in sorted(entries.items()):
        destination = root / relative
        if destination.exists():
            actual = blob_hash(destination.read_bytes())
            if actual == expected:
                unchanged.append(relative)
            else:
                mismatched.append({"path": relative, "expected": expected, "actual": actual})
            continue
        data = None
        origin = None
        for source in sources:
            candidate = source / relative
            if not candidate.is_file():
                continue
            candidate_data = candidate.read_bytes()
            if blob_hash(candidate_data) == expected:
                data, origin = candidate_data, str(source)
                break
        if data is None:
            for source in [root, *sources]:
                try:
                    candidate_data = git(source, "cat-file", "blob", expected)
                except subprocess.CalledProcessError:
                    continue
                if blob_hash(candidate_data) == expected:
                    data, origin = candidate_data, "git-object:" + str(source)
                    break
        if data is None:
            missing.append(relative)
            continue
        destination.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as handle:
            temporary = Path(handle.name)
            handle.write(data)
        try:
            if destination.exists():
                raise RuntimeError("Concurrent file creation: " + str(destination))
            temporary.replace(destination)
        finally:
            temporary.unlink(missing_ok=True)
        byte_count += len(data)
        restored.append({"path": relative, "blob_sha1": expected, "bytes": len(data), "source": origin})
    return {
        "reference_commit": commit,
        "reference_tree": git(root, "rev-parse", commit + "^{tree}").decode().strip(),
        "prefixes": prefixes,
        "restored_bytes": byte_count,
        "restored": restored,
        "unchanged": unchanged,
        "existing_mismatch": mismatched,
        "missing": missing,
        "status": "PASS" if not missing and not mismatched else "INCOMPLETE",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--source", type=Path, action="append", required=True)
    parser.add_argument("--prefix", action="append", required=True)
    parser.add_argument("--reference", default="HEAD")
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    report = restore(args.root.resolve(), [p.resolve() for p in args.source], args.prefix, args.reference)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    print(json.dumps({
        "status": report["status"], "restored": len(report["restored"]),
        "bytes": report["restored_bytes"], "unchanged": len(report["unchanged"]),
        "missing_count": len(report["missing"]), "first_missing": report["missing"][:10],
        "existing_mismatch": report["existing_mismatch"],
        "report": str(args.report),
    }, ensure_ascii=False))
    raise SystemExit(0 if report["status"] == "PASS" else 1)


if __name__ == "__main__":
    main()
