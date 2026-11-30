#!/usr/bin/env python3
"""Expose bounded, unchanged fleet images from this pipeline's own artifacts.

This is an evidence reader, not a renderer or an acceptance gate. It performs
no network requests, uses no credentials, and never substitutes another run.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import zipfile


JOB_KEY = "lumo-nextgen-fleet-review"
PROOF_PREFIX = "original-artifacts/runner-temp/fleet-proof/"
MAX_ARCHIVE_BYTES = 900_000_000
MAX_JSON_BYTES = 4_000_000
MAX_IMAGE_PAYLOAD = 1_900_000
GROUP_COUNT = 6
MAX_ARCHIVE_ENTRIES = 5_000
IMAGE_NAMES = tuple(sorted(
    [f"overview/feedback_lod{lod}_{view}_pairs.jpg"
     for lod in range(3) for view in ("rear_three_quarter", "side")]
    + ["overview/fleet_lod0_front_three_quarter.jpg",
       "overview/fleet_lod0_rear_three_quarter.jpg",
       "overview/fleet_lod0_side.jpg",
       "overview/fleet_lod1_front_three_quarter.jpg",
       "overview/fleet_lod2_front_three_quarter.jpg"]
    + [f"captures/{design}_lod{lod}_front_three_quarter.png"
       for design in ("glider", "nala_comet") for lod in range(3)]
))


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def positive_size(value: object, maximum: int, label: str) -> int:
    if type(value) is not int or not 0 < value <= maximum:
        raise ValueError(f"Invalid bounded size: {label}")
    return value


def checksum(value: object, label: str) -> str:
    if not isinstance(value, str) or not re.fullmatch(r"[0-9a-f]{64}", value):
        raise ValueError(f"Invalid SHA256: {label}")
    return value


def regular_file(path: Path) -> None:
    for parent in (path, *path.parents):
        if parent.is_symlink():
            raise ValueError(f"Evidence path contains a symbolic link: {path}")
    if not path.is_file():
        raise ValueError(f"Required evidence file is absent: {path}")


def read_json(path: Path) -> dict:
    regular_file(path)
    positive_size(path.stat().st_size, MAX_JSON_BYTES, path.name)
    value = json.loads(path.read_bytes())
    if not isinstance(value, dict):
        raise ValueError(f"Expected a JSON object: {path.name}")
    return value


def verify_identity(result: dict, manifest: dict, env: dict[str, str]) -> dict:
    if (not re.fullmatch(r"[0-9]+", env.get("CI_PIPELINE_ID", ""))
            or not re.fullmatch(r"[0-9a-f]{40}", env.get("CI_COMMIT_SHA", ""))
            or str(env.get("CI_PROJECT_ID")) != str(manifest.get("gitlab_project_id"))):
        raise ValueError("Current CI pipeline identity is absent or mismatched")
    matches = [job for job in manifest.get("jobs", []) if job.get("key") == JOB_KEY]
    if len(matches) != 1:
        raise ValueError("The immutable manifest must identify exactly one fleet job")
    job = matches[0]
    expected = {
        "schema_version": 1, "provider": "gitlab", "status": "passed", "job": JOB_KEY,
        "product_commit": manifest["product_commit"], "product_tree": manifest["product_tree"],
        "ci_harness_commit": env["CI_COMMIT_SHA"], "workflow": job["workflow"],
        "workflow_blob": job["workflow_blob"],
    }
    for key, value in expected.items():
        if result.get(key) != value:
            raise ValueError(f"Source fleet evidence binding mismatch: {key}")
    if str(result.get("pipeline_id")) != env["CI_PIPELINE_ID"]:
        raise ValueError("Evidence comes from a different pipeline")
    if (not re.fullmatch(r"[0-9]+", str(result.get("job_id", "")))
            or str(result["job_id"]) == env.get("CI_JOB_ID")):
        raise ValueError("Expected a distinct upstream fleet job identity")
    integrity = result.get("source_integrity", {})
    if integrity.get("passed") is not True or integrity.get("changes") != []:
        raise ValueError("Source fleet integrity did not pass")
    observed_steps = result.get("steps", [])
    if len(observed_steps) != len(job["steps"]):
        raise ValueError("Fleet step evidence is incomplete")
    for bound, observed in zip(job["steps"], observed_steps):
        for key in ("index", "kind", "run_sha256"):
            if observed.get(key) != bound.get(key):
                raise ValueError(f"Fleet step evidence mismatch: {bound['index']}/{key}")
        if bound["kind"] == "run" and observed.get("status") != "passed":
            raise ValueError("A required source fleet command did not pass")
    return expected


def archive_json(archive: zipfile.ZipFile, name: str) -> object:
    info = archive.getinfo(name)
    positive_size(info.file_size, MAX_JSON_BYTES, name)
    return json.loads(archive.read(info))


def verify_archive(archive: zipfile.ZipFile, result: dict) -> dict[str, dict]:
    infos = archive.infolist()
    if len(infos) > MAX_ARCHIVE_ENTRIES or len({i.filename for i in infos}) != len(infos):
        raise ValueError("Unexpected or duplicate archive entries")
    for info in infos:
        name = PurePosixPath(info.filename)
        if (name.is_absolute() or ".." in name.parts or str(name) != info.filename
                or stat.S_ISLNK(info.external_attr >> 16) or info.is_dir()):
            raise ValueError("Unsafe proof archive member")
    source = archive_json(archive, "runner/source.json")
    nested_result = archive_json(archive, "result.json")
    if not isinstance(source, dict) or not isinstance(nested_result, dict):
        raise ValueError("Missing archived source identity")
    for key in ("provider", "product_commit", "product_tree", "pipeline_id", "job_id",
                "ci_harness_commit", "workflow", "workflow_blob"):
        if source.get(key) != result.get(key) or nested_result.get(key) != result.get(key):
            raise ValueError(f"Nested source evidence mismatch: {key}")
    if nested_result.get("status") != "passed":
        raise ValueError("Archived fleet execution did not pass")
    manifest = archive_json(archive, "artifact-manifest.json")
    if not isinstance(manifest, list) or len(manifest) > MAX_ARCHIVE_ENTRIES:
        raise ValueError("Invalid archived file manifest")
    entries: dict[str, dict] = {}
    for entry in manifest:
        if not isinstance(entry, dict) or not isinstance(entry.get("path"), str):
            raise ValueError("Invalid archived file record")
        name = entry["path"]
        if name in entries:
            raise ValueError("Duplicate archived file record")
        entries[name] = entry
    for relative in IMAGE_NAMES:
        name = PROOF_PREFIX + relative
        record = entries.get(name)
        if record is None:
            raise ValueError(f"Required original image is missing: {relative}")
        positive_size(record.get("bytes"), MAX_IMAGE_PAYLOAD, relative)
        checksum(record.get("sha256"), relative)
        if archive.getinfo(name).file_size != record["bytes"]:
            raise ValueError(f"Image size does not match archived manifest: {relative}")
    return entries


def image_groups(entries: dict[str, dict]) -> list[list[str]]:
    groups: list[list[str]] = []
    used: list[int] = []
    sizes = {name: positive_size(entries[PROOF_PREFIX + name]["bytes"], MAX_IMAGE_PAYLOAD, name)
             for name in IMAGE_NAMES}
    # Deterministic first-fit decreasing keeps larger unmodified sheets within
    # the same trace budget without JPEG re-encoding or arbitrary truncation.
    for relative in sorted(IMAGE_NAMES, key=lambda name: (-sizes[name], name)):
        size = sizes[relative]
        index = next((i for i, count in enumerate(used) if count + size <= MAX_IMAGE_PAYLOAD), len(groups))
        if index == len(groups):
            groups.append([])
            used.append(0)
        groups[index].append(relative)
        used[index] += size
    if len(groups) > GROUP_COUNT:
        raise ValueError("Original images exceed the configured bounded reader groups")
    for group in groups:
        group.sort()
    return groups


def read_group(root: Path, manifest: dict, env: dict[str, str], group: int) -> tuple[dict, list[tuple[str, bytes, dict]]]:
    if type(group) is not int or not 0 <= group < GROUP_COUNT:
        raise ValueError("Invalid image group")
    proof_dir = root / "native-proof" / JOB_KEY
    result = read_json(proof_dir / "result.json")
    verify_identity(result, manifest, env)
    archive_path = proof_dir / "proof.zip"
    regular_file(archive_path)
    record = result.get("archive", {})
    expected_bytes = positive_size(record.get("bytes"), MAX_ARCHIVE_BYTES, "proof.zip")
    expected_sha = checksum(record.get("sha256"), "proof.zip")
    if archive_path.stat().st_size != expected_bytes or digest(archive_path) != expected_sha:
        raise ValueError("Original proof archive byte identity mismatch")
    with zipfile.ZipFile(archive_path) as archive:
        entries = verify_archive(archive, result)
        groups = image_groups(entries)
        selected = groups[group] if group < len(groups) else []
        images: list[tuple[str, bytes, dict]] = []
        for relative in selected:
            member = PROOF_PREFIX + relative
            image = archive.read(member)
            entry = entries[member]
            if len(image) != entry["bytes"] or hashlib.sha256(image).hexdigest() != entry["sha256"]:
                raise ValueError(f"Original image byte identity mismatch: {relative}")
            images.append((relative, image, entry))
    metadata = {
        "schema_version": 1, "status": "ORIGINAL_BYTES_READ" if images else "EMPTY_IMAGE_GROUP",
        "source_pipeline": result["pipeline_id"], "source_job": result["job_id"],
        "ci_harness_commit": result["ci_harness_commit"], "product_commit": result["product_commit"],
        "product_tree": result["product_tree"], "archive": record, "group": group,
        "actual_groups": len(groups), "configured_groups": GROUP_COUNT,
        "selected_images": [entry[0] for entry in images], "total_expected_images": len(IMAGE_NAMES),
        "original_bytes": sum(len(entry[1]) for entry in images), "reencoded": False,
        "renderer_executed": False, "visual_review_completed": False, "device_acceptance": False,
        "scope": "Byte-verified original artifacts from this same pipeline; no visual or release acceptance",
    }
    return metadata, images


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--manifest", type=Path, default=Path(__file__).with_name("jobs.json"))
    parser.add_argument("--group", type=int, required=True)
    args = parser.parse_args()
    metadata, images = read_group(args.root, read_json(args.manifest), dict(os.environ), args.group)
    output = args.root / "fleet-image-evidence" / f"group-{args.group}"
    output.mkdir(parents=True, exist_ok=False)
    for relative, data, record in images:
        path = output / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        image_metadata = {
            "file": relative, "bytes": len(data), "sha256": record["sha256"],
            "mime_type": "image/jpeg" if relative.endswith(".jpg") else "image/png",
            "product_source_commit": metadata["product_commit"],
            "source_pipeline": metadata["source_pipeline"], "source_job": metadata["source_job"],
        }
        print("LUMO_REVIEW_IMAGE_BEGIN " + json.dumps(image_metadata, sort_keys=True), flush=True)
        encoded = base64.b64encode(data).decode("ascii")
        for start in range(0, len(encoded), 12000):
            print("LUMO_REVIEW_IMAGE_DATA " + encoded[start:start + 12000], flush=True)
        print("LUMO_REVIEW_IMAGE_END", flush=True)
    (output / "READ-RESULT.json").write_text(json.dumps(metadata, indent=2) + "\n")
    print("[FleetEvidenceReader] " + json.dumps(metadata, sort_keys=True), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
