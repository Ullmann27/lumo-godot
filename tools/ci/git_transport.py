#!/usr/bin/env python3
"""Preserve real Git identity when synchronizing one canonical LUMO branch.

Only the explicitly selected branch is pushed, with normal fast-forward rules.
Before any push, all visible target heads/tags are captured in a verified,
self-contained Git bundle. The bundle is a Git-object backup, not permission to
delete repositories, external assets, LFS storage or submodule repositories.
Authentication uses the caller's existing Git credential setup. No credentials
are read, generated, embedded in URLs, written to receipts or printed here.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

SOURCE = "https://github.com/Ullmann27/lumo-godot.git"
TARGETS = {
    "88341388": "https://gitlab.com/continuum-devicce-ai-group1/lumo-godot.git",
    "89650561": "https://gitlab.com/continuum-devicce-ai-group1/lumo-godot-import-20261130.git",
}
SHA = re.compile(r"[0-9a-f]{40}\Z")


class TransportError(ValueError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise TransportError(message)


def git(repo: Path | None, *arguments: str, allow_failure: bool = False) -> subprocess.CompletedProcess:
    command = ["git"] + (["-C", str(repo)] if repo is not None else []) + list(arguments)
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"}, timeout=1800)
    if result.returncode and not allow_failure:
        lower = result.stderr.lower()
        if any(text in lower for text in (b"authentication", b"could not read username", b"access denied", b"403", b"401")):
            category = "authentication_or_permission"
        elif b"no space left" in lower:
            category = "resources"
        elif any(text in lower for text in (b"could not resolve", b"could not connect", b"timed out")):
            category = "network"
        else:
            category = "git_transport"
        # Provider error text is deliberately not emitted: credential helpers
        # or remote server diagnostics can contain sensitive values.
        raise TransportError(f"{category}: git {arguments[0]} failed (exit {result.returncode})")
    return result


def refs(url: str) -> dict[str, str]:
    raw = git(None, "ls-remote", "--refs", "--heads", "--tags", url).stdout.decode()
    result = {}
    for line in raw.splitlines():
        oid, name = line.split("\t")
        require(SHA.fullmatch(oid) is not None and name.startswith(("refs/heads/", "refs/tags/")),
                "Unexpected remote ref")
        require(name not in result, "Duplicate remote ref")
        result[name] = oid
    return result


def branch_ref(branch: str) -> str:
    require(branch.startswith("integration/lumo-") and not branch.endswith("/"),
            "Only an isolated LUMO integration branch may be synchronized")
    full = "refs/heads/" + branch
    require(git(None, "check-ref-format", full, allow_failure=True).returncode == 0, "Invalid branch")
    return full


def save_new(path: Path, value: dict) -> None:
    with path.open("x") as stream:
        stream.write(json.dumps(value, indent=2, sort_keys=True) + "\n")


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def backup_target(target: str, before: dict[str, str], directory: Path) -> tuple[Path, dict]:
    require(bool(before), "An empty target needs a separately reviewed initialization")
    directory.mkdir(parents=True, exist_ok=False)
    repo = directory / "objects.git"
    git(None, "init", "--bare", str(repo))
    git(repo, "fetch", "--no-tags", target,
        "refs/heads/*:refs/snapshot/heads/*", "refs/tags/*:refs/snapshot/tags/*")
    raw = git(repo, "for-each-ref", "--format=%(objectname) %(refname)", "refs/snapshot").stdout.decode()
    copied = {name.replace("refs/snapshot/", "refs/", 1): oid
              for oid, name in (line.split(" ", 1) for line in raw.splitlines())}
    require(copied == before, "Target changed during backup; preserve this snapshot and inspect again")
    require(git(repo, "rev-parse", "--is-shallow-repository").stdout.strip() == b"false", "Shallow backup is forbidden")
    git(repo, "fsck", "--full")
    bundle = directory / "target-before.bundle"
    git(repo, "bundle", "create", str(bundle.resolve()), "--all")
    empty = directory / "verification.git"
    git(None, "init", "--bare", str(empty))
    # Verification in an empty repository rejects a bundle needing prerequisites.
    git(empty, "bundle", "verify", str(bundle.resolve()))
    bundled = git(repo, "bundle", "list-heads", str(bundle.resolve())).stdout.decode()
    heads = {name.replace("refs/snapshot/", "refs/", 1): oid
             for oid, name in (line.split(" ", 1) for line in bundled.splitlines())}
    require(heads == before, "Backup bundle does not preserve every target head and tag")
    record = {"path": bundle.name, "bytes": bundle.stat().st_size, "sha256": digest(bundle),
              "refs": before, "self_contained_git_bundle": True,
              "external_inputs_backed_up": False, "repository_deletion_authorized": False}
    save_new(directory / "backup.json", record)
    return repo, record


def require_materialized_git_content(repo: Path, commit: str) -> dict:
    """Reject unresolved current-tree LFS/submodules before transferring refs."""
    rows = git(repo, "ls-tree", "-r", "-l", "-z", commit).stdout
    total = count = 0
    for row in rows.split(b"\0"):
        if not row:
            continue
        metadata, raw_path = row.split(b"\t", 1)
        mode, kind, oid, size = metadata.decode().split()
        path = raw_path.decode("utf-8")
        require(kind == "blob" and mode != "160000", "Submodule dependency requires its own exact transport: " + path)
        amount = int(size)
        if amount <= 1024:
            content = git(repo, "cat-file", "blob", oid).stdout
            require(not content.startswith(b"version https://git-lfs.github.com/spec/v1\n"),
                    "LFS payload transport must be configured before reference synchronization: " + path)
        total += amount
        count += 1
    return {"tracked_entries": count, "git_blob_bytes": total,
            "unresolved_lfs_or_gitlinks": 0, "product_validation": False}


def synchronize(source: str, target: str, ref: str, expected: str, directory: Path) -> dict:
    source_refs, before = refs(source), refs(target)
    require(source_refs.get(ref) == expected, "Canonical branch moved or expected full source SHA is absent")
    repo, backup = backup_target(target, before, directory)
    git(repo, "fetch", "--no-tags", source, expected)
    observed = git(repo, "rev-parse", "FETCH_HEAD^{commit}").stdout.decode().strip()
    require(observed == expected, "Git transport fetched a different source identity")
    tree = git(repo, "rev-parse", expected + "^{tree}").stdout.decode().strip()
    inputs = require_materialized_git_content(repo, expected)
    old = before.get(ref)
    if old and old != expected:
        ancestry = git(repo, "merge-base", "--is-ancestor", old, expected, allow_failure=True)
        require(ancestry.returncode == 0, "Divergent destination preserved; return repair through a GitHub PR first")
    require(refs(source).get(ref) == expected, "Canonical source advanced during preparation")
    immediately_before = refs(target)
    require(immediately_before.get(ref) == old, "Selected destination changed concurrently; no push attempted")
    plan = {"source": source, "target": target, "ref": ref, "source_commit": expected,
            "source_tree": tree, "destination_before": old, "backup": backup,
            "inputs": inputs, "push_mode": "single-ref-fast-forward-only", "release_accepted": False}
    save_new(directory / "push-plan.json", plan)
    if old != expected:
        # No force, mirror, prune, deletion, wildcard push or API-created commit.
        git(repo, "push", "--atomic", "--porcelain", target, expected + ":" + ref)
    after = refs(target)
    require(after.get(ref) == expected, "Post-push readback does not match the exact canonical SHA")
    unrelated = {name: {"before": value, "after": after.get(name)}
                 for name, value in before.items() if name != ref and after.get(name) != value}
    result = {**plan, "status": "EXACT_COMMIT_PRESENT", "destination_after": after[ref],
              "other_ref_changes_observed": unrelated,
              "checked_at_utc": datetime.now(timezone.utc).isoformat()}
    save_new(directory / "transport-result.json", result)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-id", choices=sorted(TARGETS), required=True)
    parser.add_argument("--branch", required=True)
    parser.add_argument("--source-commit", required=True)
    parser.add_argument("--backup-directory", type=Path)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    try:
        ref = branch_ref(args.branch)
        require(SHA.fullmatch(args.source_commit) is not None, "Full canonical GitHub commit required")
        target = TARGETS[args.project_id]
        if args.apply:
            require(args.backup_directory is not None, "An unused backup directory is required before writing")
            result = synchronize(SOURCE, target, ref, args.source_commit, args.backup_directory.resolve())
        else:
            source, destination = refs(SOURCE), refs(target)
            require(source.get(ref) == args.source_commit, "Canonical branch does not match requested source")
            result = {"status": "READ_ONLY_INVENTORY", "source_refs": source, "target_refs": destination,
                      "source_commit": args.source_commit, "destination_commit": destination.get(ref),
                      "ancestry_and_payload_verification": "NOT_RUN", "push_performed": False,
                      "release_accepted": False}
        print(json.dumps(result, sort_keys=True))
        return 0
    except (TransportError, OSError, subprocess.TimeoutExpired) as error:
        detail = str(error) if isinstance(error, TransportError) else type(error).__name__
        print(json.dumps({"status": "BLOCKED", "detail": detail, "release_accepted": False}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
