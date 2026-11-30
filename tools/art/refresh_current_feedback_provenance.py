#!/usr/bin/env python3
"""Bind a reviewed runtime edit to existing resources without rebaking geometry.

All inputs and unaffected decompressed/compressed bytes are verified before
any output is written. This does not establish renderer or release acceptance.
"""
import argparse
import copy
import json
from pathlib import Path
from refresh_meshy_feedback_provenance import MANIFEST, RUNTIME, SOURCE_PATHS, refresh_resource, require, sha


def refresh(root: Path, destination: Path, previous_digest: str) -> dict:
    root = root.resolve(strict=True)
    require(not destination.exists(), "Output directory must be new")
    original = (root / MANIFEST).read_bytes()
    manifest = json.loads(original)
    require(manifest["schema_version"] == 3 and manifest["complete"] is True and manifest["failures"] == [], "Incomplete manifest")
    sources = manifest["generator_sources"]
    require(tuple(sources) == SOURCE_PATHS and sources[RUNTIME] == previous_digest, "Unexpected source provenance")
    for relative in SOURCE_PATHS:
        path = root / relative
        require(path.is_file() and not path.is_symlink(), "Unsafe generator source")
        if relative != RUNTIME:
            require(sha(path.read_bytes()) == sources[relative], "Other generator changed: " + relative)
    new_digest = sha((root / RUNTIME).read_bytes())
    require(new_digest != previous_digest, "No runtime change to bind")
    updated = copy.deepcopy(manifest)
    updated["generator_sources"][RUNTIME] = new_digest
    require(len(manifest["vehicles"]) == 14, "Expected fourteen families")
    planned, records = {}, []
    for vehicle, next_vehicle in zip(manifest["vehicles"], updated["vehicles"]):
        require(len(vehicle["outputs"]) == 3 and {item["lod"] for item in vehicle["outputs"]} == {0, 1, 2}, "Incomplete LOD family")
        for item, next_item in zip(vehicle["outputs"], next_vehicle["outputs"]):
            relative = item["path"]
            expected = f"assets/kart/production/meshy_feedback/{vehicle['id']}_lod{int(item['lod'])}.res"
            require(relative == expected and relative not in planned, "Unsafe or duplicate resource")
            path = root / relative
            require(path.is_file() and not path.is_symlink(), "Missing prepared resource")
            raw = path.read_bytes()
            require(sha(raw) == item["sha256"], "Resource SHA differs: " + relative)
            replacement, record = refresh_resource(raw, sources, new_digest, previous_digest=previous_digest)
            planned[relative] = replacement
            next_item["sha256"] = sha(replacement)
            record["path"] = relative
            records.append(record)
    require(len(planned) == 42, "Expected exactly 42 resources")
    updated["metadata_refresh"] = {"method": "fixed-width runtime SHA replacement in typed metadata only",
        "previous_manifest_sha256": sha(original), "previous_runtime_sha256": previous_digest,
        "runtime_sha256": new_digest, "resources": 42, "geometry_mounts_material_bindings_uids_unchanged": True,
        "renderer_and_device_acceptance": "NOT_ESTABLISHED_BY_METADATA_REFRESH"}
    planned[MANIFEST] = (json.dumps(updated, ensure_ascii=False, indent=2) + "\n").encode()
    report = {"schema": "lumo.feedback-provenance-refresh/v1", "runtime_before_sha256": previous_digest,
        "runtime_after_sha256": new_digest, "manifest_before_sha256": sha(original),
        "manifest_after_sha256": sha(planned[MANIFEST]), "release_accepted": False,
        "geometry_unchanged": all(record["outside_digest_bytes_exact"] for record in records), "resources": records}
    destination.mkdir(parents=True, exist_ok=False)
    for relative, content in planned.items():
        path = destination / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
    (destination / "refresh-report.json").write_text(json.dumps(report, indent=2) + "\n")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--output-directory", type=Path, required=True)
    parser.add_argument("--expected-runtime-before", required=True)
    args = parser.parse_args()
    result = refresh(args.root, args.output_directory, args.expected_runtime_before)
    print("[FeedbackProvenance] PASS 42 metadata-only resources; runtime=" + result["runtime_after_sha256"])
