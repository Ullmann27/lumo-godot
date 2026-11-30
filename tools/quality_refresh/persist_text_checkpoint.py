#!/usr/bin/env python3
"""Keep a small, explicit text-source checkpoint outside a volatile checkout."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess
import time


TEXT_TYPES = {".gd", ".gdshader", ".gdshaderinc", ".json", ".md", ".py", ".sh", ".yml", ".yaml", ".tres", ".cfg", ".godot", ".uid", ".log"}


def git_paths(root: Path, *args: str) -> set[str]:
    return set(filter(None, subprocess.check_output(["git", "-C", str(root), *args], text=True).split("\0")))


def checkpoint(root: Path, destination: Path, manifest: Path) -> dict:
    recorded = json.loads(manifest.read_text())
    paths = {item["path"] for snapshot in recorded.get("manifests", []) for item in snapshot["files"]}
    paths |= git_paths(root, "diff", "HEAD", "--name-only", "-z")
    untracked = git_paths(root, "ls-files", "--others", "--exclude-standard", "-z")
    original = git_paths(root, "ls-tree", "-r", "--name-only", "-z", "HEAD")
    for name in untracked:
        if name.startswith(("scripts/", "tools/quality_refresh/", "docs/quality_refresh/")):
            if name.endswith(".gd.uid") and name.removesuffix(".uid") in original:
                continue
            paths.add(name)
    records = []
    skipped = []
    for name in sorted(paths):
        source = root / name
        if not source.is_file() or source.suffix not in TEXT_TYPES or "__pycache__" in source.parts:
            skipped.append({"path": name, "reason": "not an available selected text source"})
            continue
        if root not in source.resolve().parents or source.stat().st_size > 8 * 1024 * 1024:
            skipped.append({"path": name, "reason": "outside source root or exceeds checkpoint file budget"})
            continue
        before = source.stat()
        data = source.read_bytes()
        after = source.stat()
        if (before.st_mtime_ns, before.st_size) != (after.st_mtime_ns, after.st_size):
            skipped.append({"path": name, "reason": "concurrent write; retain prior checkpoint and retry next interval"})
            continue
        data.decode("utf-8")
        target = destination / "files" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        temporary = target.with_name(target.name + ".checkpoint-new")
        temporary.write_bytes(data)
        temporary.replace(target)
        records.append({"path": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
    report = {
        "captured_utc": datetime.now(timezone.utc).isoformat(),
        "source": str(root),
        "head": subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip(),
        "scope": "Selected source text only; not a complete repository, asset backup, Git publication or acceptance result",
        "files": records,
        "skipped": skipped,
    }
    temporary = destination / "latest.checkpoint-new.json"
    temporary.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    temporary.replace(destination / "latest.json")
    return {"files": len(records), "bytes": sum(item["bytes"] for item in records), "skipped": len(skipped), "destination": str(destination)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--watch", action="store_true")
    parser.add_argument("--interval", type=float, default=60.0)
    args = parser.parse_args()
    root, destination = args.root.resolve(), args.destination.resolve()
    if root == destination or root in destination.parents:
        parser.error("The checkpoint must be outside the volatile checkout")
    destination.mkdir(parents=True, exist_ok=True)
    while True:
        try:
            print(json.dumps(checkpoint(root, destination, args.manifest.resolve())), flush=True)
        except (OSError, subprocess.CalledProcessError, ValueError) as error:
            print(json.dumps({"status": "CHECKPOINT_ERROR", "error": str(error)}), flush=True)
            if not args.watch:
                raise
        if not args.watch:
            break
        time.sleep(max(5.0, args.interval))


if __name__ == "__main__":
    main()
