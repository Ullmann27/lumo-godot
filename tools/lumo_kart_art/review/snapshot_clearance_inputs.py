"""Bind real source/asset bytes before and after an isolated authoring/render run."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess


PREFIXES = ("assets/", "scripts/", "scenes/", "resources/", "shaders/", "tools/")
ROOT_FILES = {"project.godot", "export_presets.cfg"}


def snapshot(root):
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    rows = subprocess.check_output(["git", "ls-tree", "-r", "-z", "HEAD"], cwd=root).split(b"\0")
    files, mismatches = {}, []
    for row in rows:
        if not row:
            continue
        header, raw_path = row.split(b"\t", 1)
        mode, kind, expected = header.decode().split()
        path = os.fsdecode(raw_path)
        if not (path.startswith(PREFIXES) or path in ROOT_FILES):
            continue
        source = root / path
        if kind != "blob":
            raise ValueError("Unexpected source entry type: " + path)
        if mode == "120000":
            payload = os.fsencode(os.readlink(source))
            digest = hashlib.sha256(payload).hexdigest()
            actual = hashlib.sha1(b"blob " + str(len(payload)).encode() + b"\0" + payload).hexdigest()
            size = len(payload)
        else:
            size = source.stat().st_size
            git_hash = hashlib.sha1(b"blob " + str(size).encode() + b"\0")
            checksum = hashlib.sha256()
            with source.open("rb") as stream:
                for block in iter(lambda: stream.read(1024 * 1024), b""):
                    git_hash.update(block)
                    checksum.update(block)
            actual, digest = git_hash.hexdigest(), checksum.hexdigest()
        files[path] = {"git_blob": actual, "sha256": digest, "bytes": size, "mode": mode}
        if actual != expected:
            mismatches.append(path)
    if not any(path.startswith("assets/shaders/") for path in files):
        raise ValueError("The actual production shader directory was omitted")
    return {"source_commit": commit, "file_count": len(files),
            "total_bytes": sum(row["bytes"] for row in files.values()), "files": files,
            "git_blob_mismatches": mismatches}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compare", type=Path)
    args = parser.parse_args()
    result = snapshot(args.root.resolve())
    changed = []
    if args.compare:
        before = json.loads(args.compare.read_text())
        if before["source_commit"] != result["source_commit"]:
            changed.append("source_commit")
        changed.extend(path for path in set(before["files"]) | set(result["files"])
                       if before["files"].get(path) != result["files"].get(path))
    result["changed_since_before"] = sorted(changed)
    result["status"] = "FAIL" if changed or result["git_blob_mismatches"] else "SOURCE_BYTES_BOUND"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({key: value for key, value in result.items() if key != "files"}), flush=True)
    return 1 if result["status"] == "FAIL" else 0


if __name__ == "__main__":
    raise SystemExit(main())
