#!/usr/bin/env python3
"""Refresh one SHA-256 provenance value without reserializing mesh contents.

This deliberately narrow offline tool consumes the verified Native-76 archive.
It changes one fixed-width String value in each of the 42 Godot RSCC resources
and the corresponding 43 manifest values. No Godot import or geometry bake runs.
The resulting files still require the real engine/runtime and raster CI gates.

RSCC framing follows Godot FileAccessCompressed::open_after_magic/_close:
https://github.com/godotengine/godot/blob/4.6.3-stable/core/io/file_access_compressed.cpp
Inspected source blob: 8062d97b7afe0cbc2ae4d45b0c39412cfff60078.
Build dependency: Python zstandard (this preparation used version 0.25.0).
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct
import zipfile

import zstandard

BASE = "76d7f0ab8996728e294665ef2c9dc3f8b84c6bed"
TREE = "71200bffce7a30b10d68324aa4ccd37858854e51"
PREFIX = "lumo-godot-import-20261130-integration-lumo-fleet-audio-20261129/"
MANIFEST = "assets/kart/production/meshy_feedback/manifest.json"
MANIFEST_SHA = "375ffb84b3d0ad7d71de737d9d41c9e69c57ebd2bd874265c718d97a0ab4e284"
RUNTIME = "scripts/games/kart_production_vehicle.gd"
OLD_RUNTIME = "ea6d24d8875c354facdebb8898c836834a43cc79b882ca2edb9c618faa49d4d7"
CANDIDATE_RUNTIME = "f1b37b83c5d9b028880d65344b98505f89fd33dccf7277b676b145d330ecf61a"
SOURCE_PATHS = ("scripts/games/kart_meshy_feedback.gd", RUNTIME,
                "tools/art/build_meshy_feedback.gd")


def require(value: object, message: str) -> None:
    if not value:
        raise ValueError(message)


def sha(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def blob(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def decode_resource(raw: bytes) -> tuple[bytes, list[bytes], list[bytes]]:
    require(len(raw) >= 24 and raw[:4] == raw[-4:] == b"RSCC", "Invalid RSCC framing")
    mode, block_size, total = struct.unpack_from("<III", raw, 4)
    require(mode == 2 and block_size == 4096 and 0 < total <= 8 * 1024 * 1024,
            "Unexpected resource compression profile")
    count = total // block_size + 1
    start = 16 + 4 * count
    require(start < len(raw) - 4, "Truncated block table")
    sizes = struct.unpack_from("<" + "I" * count, raw, 16)
    require(all(size > 0 for size in sizes) and start + sum(sizes) == len(raw) - 4,
            "Invalid block lengths or trailing data")
    blocks, decoded = [], []
    for index, size in enumerate(sizes):
        block = raw[start:start + size]
        expected = block_size if index < count - 1 else total % block_size
        data = zstandard.ZstdDecompressor().decompress(
            block, max_output_size=block_size, allow_extra_data=False)
        require(len(data) == expected, "Decompressed block length differs")
        blocks.append(block)
        decoded.append(data)
        start += size
    body = b"".join(decoded)
    require(len(body) == total, "Decompressed resource length differs")
    return body, blocks, decoded


def string_value(value: str) -> bytes:
    encoded = value.encode("utf-8") + b"\0"
    # Godot binary resource String variant tag and its NUL-terminated byte count.
    return struct.pack("<II", 5, len(encoded)) + encoded


def refresh_resource(raw: bytes, sources: dict[str, str], new_digest: str, *,
                     previous_digest: str = OLD_RUNTIME) -> tuple[bytes, dict]:
    require(len(previous_digest) == 64 and all(char in "0123456789abcdef" for char in previous_digest),
            "Invalid original digest")
    require(tuple(sources) == SOURCE_PATHS and sources[RUNTIME] == previous_digest,
            "Unexpected original generator provenance")
    require(len(new_digest) == 64 and all(char in "0123456789abcdef" for char in new_digest)
            and new_digest != previous_digest, "Invalid replacement digest")
    body, blocks, decoded = decode_resource(raw)
    pattern = b"".join(string_value(path) + string_value(sources[path]) for path in SOURCE_PATHS)
    require(body.count(b"feedback_generator_sha256\0") == 1 and body.count(pattern) == 1,
            "Expected typed generator metadata dictionary is missing or ambiguous")
    old = previous_digest.encode("ascii")
    require(body.count(old) == 1 and body.count(new_digest.encode("ascii")) == 0,
            "Original runtime provenance is missing or ambiguous")
    offset = body.index(old)
    require(body.index(pattern) <= offset < body.index(pattern) + len(pattern),
            "Runtime digest is not inside the declared provenance dictionary")
    replacement = new_digest.encode("ascii")
    changed_body = body[:offset] + replacement + body[offset + 64:]
    new_blocks, changed_indices = [], []
    for index, (block, data) in enumerate(zip(blocks, decoded)):
        changed = changed_body[index * 4096:index * 4096 + len(data)]
        if changed == data:
            new_blocks.append(block)
            continue
        parameters = zstandard.get_frame_parameters(block)
        require(parameters.dict_id == 0, "Unexpected compression dictionary")
        compressor = zstandard.ZstdCompressor(
            level=3, write_checksum=parameters.has_checksum,
            write_content_size=parameters.content_size != zstandard.CONTENTSIZE_UNKNOWN)
        new_blocks.append(compressor.compress(changed))
        changed_indices.append(index)
    output = (raw[:16] + struct.pack("<" + "I" * len(new_blocks), *(len(part) for part in new_blocks))
              + b"".join(new_blocks) + raw[-4:])
    observed, observed_blocks, _ = decode_resource(output)
    require(observed == changed_body and observed[:offset] == body[:offset]
            and observed[offset + 64:] == body[offset + 64:], "Unrelated resource bytes changed")
    require(observed[offset:offset + 64] == replacement and len(observed) == len(body),
            "Replacement changed the resource layout")
    require(changed_indices and len(changed_indices) <= 2
            and all(observed_blocks[index] == blocks[index] for index in range(len(blocks))
                    if index not in changed_indices), "Unrelated compressed block changed")
    outside_before = body[:offset] + body[offset + 64:]
    outside_after = observed[:offset] + observed[offset + 64:]
    return output, {
        "before_sha256": sha(raw), "after_sha256": sha(output),
        "before_blob": blob(raw), "after_blob": blob(output),
        "before_bytes": len(raw), "after_bytes": len(output),
        "decompressed_bytes": len(body), "digest_offset": offset, "digest_bytes": 64,
        "before_decompressed_sha256": sha(body), "after_decompressed_sha256": sha(observed),
        "before_outside_digest_sha256": sha(outside_before),
        "after_outside_digest_sha256": sha(outside_after),
        "outside_digest_bytes_exact": outside_before == outside_after,
        "changed_decompressed_bytes": sum(a != b for a, b in zip(body, observed)),
        "compressed_blocks": len(blocks), "recompressed_blocks": changed_indices,
        "other_compressed_blocks_byte_identical": True,
        "all_mesh_arrays_mounts_frames_bindings_uids_unchanged": True,
    }


def refresh_archive(archive: Path, candidate: Path, destination: Path) -> dict:
    require(not destination.exists(), "Output directory must be new")
    runtime_raw = candidate.read_bytes()
    require(sha(runtime_raw) == CANDIDATE_RUNTIME, "Wrong reviewed material candidate")
    planned: dict[str, bytes] = {}
    records = []
    with zipfile.ZipFile(archive) as source:
        require(source.comment.decode("ascii") == BASE, "Wrong source archive commit")
        raw_manifest = source.read(PREFIX + MANIFEST)
        require(sha(raw_manifest) == MANIFEST_SHA, "Wrong original feedback manifest")
        manifest = json.loads(raw_manifest)
        require(manifest["schema_version"] == 3 and manifest["complete"] is True
                and manifest["failures"] == [], "Original family manifest is incomplete")
        sources = manifest["generator_sources"]
        require(tuple(sources) == SOURCE_PATHS, "Wrong generator-source inventory")
        for path in SOURCE_PATHS:
            require(sha(source.read(PREFIX + path)) == sources[path], "Original generator source differs: " + path)
        expected = copy.deepcopy(manifest)
        new_manifest = raw_manifest
        require(new_manifest.count(OLD_RUNTIME.encode()) == 1, "Ambiguous manifest runtime digest")
        new_manifest = new_manifest.replace(OLD_RUNTIME.encode(), CANDIDATE_RUNTIME.encode(), 1)
        expected["generator_sources"][RUNTIME] = CANDIDATE_RUNTIME
        seen = set()
        require(len(manifest["vehicles"]) == 14, "Expected fourteen complete families")
        for before_vehicle, after_vehicle in zip(manifest["vehicles"], expected["vehicles"]):
            require(len(before_vehicle["outputs"]) == 3
                    and {item["lod"] for item in before_vehicle["outputs"]} == {0, 1, 2}, "Incomplete LOD family")
            for before_item, after_item in zip(before_vehicle["outputs"], after_vehicle["outputs"]):
                path = before_item["path"]
                expected_path = f"assets/kart/production/meshy_feedback/{before_vehicle['id']}_lod{int(before_item['lod'])}.res"
                require(path == expected_path and path not in seen, "Wrong or duplicate resource path")
                seen.add(path)
                raw = source.read(PREFIX + path)
                require(sha(raw) == before_item["sha256"], "Original resource SHA differs: " + path)
                changed, record = refresh_resource(raw, sources, CANDIDATE_RUNTIME)
                record["path"] = path
                record["original_mode"] = "100644"
                record["mode"] = "100644"
                records.append(record)
                planned[path] = changed
                previous = before_item["sha256"].encode()
                require(new_manifest.count(previous) == 1, "Ambiguous manifest resource digest")
                new_manifest = new_manifest.replace(previous, sha(changed).encode(), 1)
                after_item["sha256"] = sha(changed)
        require(len(planned) == 42 and json.loads(new_manifest) == expected
                and len(new_manifest) == len(raw_manifest), "Unrelated manifest change")
        planned[MANIFEST] = new_manifest
    report = {
        "status": "METADATA_BYTES_VERIFIED_ENGINE_AND_RASTER_ACCEPTANCE_PENDING",
        "base_commit": BASE, "base_tree": TREE,
        "original_runtime_sha256": OLD_RUNTIME, "candidate_runtime_sha256": CANDIDATE_RUNTIME,
        "generator_source_code_changed": False, "geometry_regenerated": False,
        "resource_count": 42, "resource_metadata_values_changed": 42, "manifest_provenance_values_changed": 1,
        "manifest_resource_hashes_updated": 42,
        "allowed_resource_field": "feedback_generator_sha256[scripts/games/kart_production_vehicle.gd]",
        "engine_execution_performed": False, "zstandard_version": zstandard.__version__,
        "all_unrelated_decompressed_bytes_exact": all(record["outside_digest_bytes_exact"] for record in records),
        "total_resource_bytes_before": sum(record["before_bytes"] for record in records),
        "total_resource_bytes_after": sum(record["after_bytes"] for record in records),
        "manifest": {"path": MANIFEST, "before_sha256": sha(raw_manifest), "after_sha256": sha(new_manifest),
                     "before_blob": blob(raw_manifest), "after_blob": blob(new_manifest),
                     "before_bytes": len(raw_manifest), "after_bytes": len(new_manifest),
                     "original_mode": "100644", "mode": "100644",
                     "unchanged_semantics_except_runtime_and_resource_hashes": True},
        "resources": records,
    }
    destination.mkdir(parents=True)
    for path, raw in planned.items():
        target = destination / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
    (destination / "provenance-refresh-report.json").write_text(json.dumps(report, indent=2) + "\n")
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--runtime-candidate", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    options = parser.parse_args()
    report = refresh_archive(options.archive, options.runtime_candidate, options.output_dir)
    print(json.dumps({key: value for key, value in report.items() if key not in {"resources"}}, indent=2))


if __name__ == "__main__":
    main()
