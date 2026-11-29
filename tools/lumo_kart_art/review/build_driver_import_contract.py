"""Bind the measured, explicit authored-LOD import to exact candidate files.

This packages existing independent Godot/Float32 evidence. It does not replace
the source-surface comparison, current visible-skin checks, or visual review.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath


REVISION = "closed_driver_surface_explicit_lods_v2"
OWNER_STATUS = "EXPLICIT_AUTHORED_LODS_ONLY_BASE_GEOMETRY_UNCHANGED"
COMPRESSION_STATUSES = {
    "COMPRESSION_SEAM_CAUSE_CONFIRMED_AND_CONTROLLED_IMPORT_CLOSED",
    "EXACT_IMPORT_ALREADY_CLOSED",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def unique_assets(rows: list[dict]) -> dict[str, dict]:
    selected = {row["path"]: row for row in rows}
    if not selected or len(selected) != len(rows):
        raise ValueError("Empty or duplicate explicit production-asset set")
    return selected


def selected_file(root: Path, path: str) -> tuple[Path, str]:
    if not path.startswith("res://assets/kart/production/"):
        raise ValueError("Import contract selected a non-production resource")
    relative = PurePosixPath(path.removeprefix("res://"))
    if relative.is_absolute() or ".." in relative.parts or relative.suffix != ".glb":
        raise ValueError("Invalid explicit production-asset path")
    # Isolated harnesses may link unchanged source bytes while retaining their
    # own adjacent import configuration. Bind the selected bytes by hash and
    # keep that explicit resource path; do not follow a link before selecting
    # its .import file in this project.
    selected = root.resolve() / relative
    if not selected.is_file():
        raise ValueError("Missing explicitly selected production asset: " + path)
    return selected, relative.as_posix()


def build(root: Path, owner_path: Path, compression_path: Path, capture_path: Path) -> dict:
    owner, compression, capture = read(owner_path), read(compression_path), read(capture_path)
    if owner.get("status") != OWNER_STATUS or owner.get("failures") != []:
        raise ValueError("The independent explicit-LOD comparison has not passed")
    if compression.get("status") not in COMPRESSION_STATUSES or compression.get("failures") != []:
        raise ValueError("The separate compression comparison has not passed")
    if owner["compression_cause_report_sha256"] != digest(compression_path):
        raise ValueError("Compression report does not match the measured LOD-owner comparison")
    if owner["actual_capture_sha256"] != digest(capture_path):
        raise ValueError("Actual import capture does not match the measured LOD-owner comparison")
    if owner["engine"] != compression["engine"] or capture["engine"] != owner["engine"]:
        raise ValueError("Source reports used different engine versions")
    measured = unique_assets(owner["assets"])
    original = unique_assets(compression["assets"])
    captured = unique_assets(capture["assets"])
    if set(measured) != set(original) or set(measured) != set(captured):
        raise ValueError("The exact measured production-asset sets differ")
    result = {
        "schema_version": 2,
        "revision": REVISION,
        "engine": owner["engine"],
        "compression_before_report_sha256": compression.get("before_report_sha256", digest(compression_path)),
        "compression_after_report_sha256": digest(compression_path),
        "compression_cause_status": compression["status"],
        "lod_owner_report_sha256": digest(owner_path),
        "lod_owner_status": owner["status"],
        "capture_sha256": digest(capture_path),
        "files": [],
        "limits": "Exact source-bound primary hulls only. The compression-only cause comparison remains separate and unchanged. The subsequent import preserves material-separated oriented Float32 base triangles and contains zero automatic index LODs. Buffer sizes exclude textures and unrelated vehicle parts. Current driver/body/tail/support, actual images, full-race integration and device performance are separate acceptance gates.",
    }
    for path in sorted(measured):
        row, source, raw = measured[path], original[path], captured[path]
        selected, relative = selected_file(root, path)
        configuration = selected.with_name(selected.name + ".import")
        if not configuration.is_file():
            raise ValueError("Missing measured import configuration: " + relative)
        source_digest = digest(selected)
        if any(entry["source_sha256"] != source_digest for entry in (row, source, raw)):
            raise ValueError("Source GLB differs from its measured import: " + relative)
        config_digest = digest(configuration)
        if row["import_configuration_sha256"] != config_digest or raw["import_configuration_sha256"] != config_digest:
            raise ValueError("Import configuration differs from the measured import: " + relative)
        options = raw["import_options"]
        if options.get("meshes/force_disable_compression") is not True or options.get("meshes/generate_lods") is not False:
            raise ValueError("Explicit Float32 preservation and authored-LOD ownership are both required")
        surfaces = [surface for mesh in raw["meshes"] for surface in mesh["surfaces"]]
        if not surfaces or any(surface["compressed_attributes"] or surface["generated_lod_entries"] != 0 for surface in surfaces):
            raise ValueError("Compressed attributes or internal index LODs remain in the actual import")
        required = ("base_triangles_unchanged", "material_surface_identity_unchanged", "float32_positions_exact", "closed_before_and_after")
        if any(row.get(key) is not True for key in required):
            raise ValueError("The exact closed base surface was not preserved")
        if row["generated_lod_entries_after"] != [0] * len(surfaces):
            raise ValueError("The surface count or explicit LOD-owner result differs")
        buffer_bytes = sum(surface["render_buffer_bytes"] for surface in surfaces)
        if buffer_bytes != row["render_base_buffer_bytes_after"] or buffer_bytes != row["render_base_buffer_bytes_before"]:
            raise ValueError("The actual base buffer sizes changed after the measured LOD control")
        result["files"].append({
            "source_path": relative, "source_sha256": source_digest,
            "source_bytes": selected.stat().st_size,
            "path": relative + ".import", "sha256": config_digest,
            "bytes": configuration.stat().st_size,
            "force_disable_compression": True, "generate_lods": False,
            "generated_lod_entries": [0] * len(surfaces),
            "render_buffer_bytes": buffer_bytes,
        })
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--owner-report", type=Path, required=True)
    parser.add_argument("--compression-report", type=Path, required=True)
    parser.add_argument("--surface-capture", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    contract = build(args.source_root, args.owner_report, args.compression_report, args.surface_capture)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(contract, indent=2) + "\n", encoding="utf-8")
    print("[DriverImportContract] PASS", len(contract["files"]), "exact authored hulls", flush=True)
