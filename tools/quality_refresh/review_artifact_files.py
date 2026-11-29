#!/usr/bin/env python3
"""Relay explicitly pinned, untouched JSON/PNG artifact bytes using GET only.

No extraction, execution, image conversion or implicit acceptance. Large JSON
files are split into explicitly numbered parts; each retains the whole hash.
"""
from __future__ import annotations
import argparse
import base64
import hashlib
import json
import os
import tempfile
import zipfile
from review_artifact_images import GitHubReader, ReviewError, require, read_member, png_dimensions, REPOSITORY

REVIEW_REF = "refs/heads/feature/kart-file-review-20261129"
PREFIX = "LUMO_FILE_REVIEW_V1 "
CHUNK_BYTES = 3072
PART_BYTES = 1536 * 1024
MAX_BYTES = 16 * 1024 * 1024
FIXTURES = json.loads("{\"mine_4ce\":{\"source_run_id\":46306611283,\"source_run_attempt\":1,\"source_head_sha\":\"4ce5a11c18e406ce9aa830e2c1240ba230ae04e9\",\"source_workflow\":\".github/workflows/lumo-kart-reference-quality.yml\",\"artifact_id\":15328864578,\"artifact_name\":\"LUMO-KART-REFERENCE-tiefenrausch-46306611283\",\"size\":138436458,\"sha256\":\"692bd7a2cec0e7f34e6be25f25bda105e876a30d18ae82563824ac8ea9737d32\",\"files\":{\"race\":\"captures/runtime_tiefenrausch.json\"}},\"comet_13b\":{\"source_run_id\":46310958944,\"source_run_attempt\":1,\"source_head_sha\":\"13b590208a1e588b2ee6808625ea4d914d45761a\",\"source_workflow\":\".github/workflows/lumo-driver-authoring-review.yml\",\"artifact_id\":15329659668,\"artifact_name\":\"LUMO-DRIVER-AUTHORING-comet-review-46310958944\",\"size\":61034531,\"sha256\":\"dc4e4c9013f7b8ee5645f0eda2cab287324bcff637ba69a62216dcc3268f720f\",\"files\":{\"clearance\":\"driver-authoring/current_clearance.json\",\"authoring\":\"driver-authoring/authoring_review.json\",\"lod\":\"driver-authoring/lod_build.json\",\"skin\":\"driver-authoring/current_engine_skin/captures.json\",\"cockpit\":\"driver-authoring/current_engine_views/comet_seated_lod0_cockpit.png\",\"rear\":\"driver-authoring/current_engine_views/comet_seated_lod0_rear.png\",\"lod1_side\":\"driver-authoring/current_engine_views/comet_seated_lod1_side.png\",\"lod2_side\":\"driver-authoring/current_engine_views/comet_seated_lod2_side.png\"}},\"water_03016\":{\"source_run_id\":46313471638,\"source_run_attempt\":1,\"source_head_sha\":\"03016b235de81333d94c74adf55c93d6badc2b9f\",\"source_workflow\":\".github/workflows/lumo-kart-water-finish-review.yml\",\"artifact_id\":15331665074,\"artifact_name\":\"LUMO-WATER-FINISH-46313471638-1\",\"size\":26059847,\"sha256\":\"8f3fa57f1a830390fb5cd6c76f49175931188273663f6cf60060c40a7114dc21\",\"files\":{\"report\":\"states/runtime_water_and_drift.json\",\"active\":\"states/water_active_before.png\",\"active_frame\":\"states/water_active_before_frame.json\",\"clear\":\"states/water_clear_before.png\",\"clear_frame\":\"states/water_clear_before_frame.json\",\"boost\":\"states/apex_coast_drift_release_drift_release.png\",\"boost_frame\":\"states/apex_coast_drift_release_drift_release_frame.json\"}},\"mine_81b\":{\"source_run_id\":46313698864,\"source_run_attempt\":1,\"source_head_sha\":\"81b2e07b358907cdc49e6b7c10e982d9545bcc76\",\"source_workflow\":\".github/workflows/lumo-kart-mine-rhythm-review.yml\",\"artifact_id\":15331280762,\"artifact_name\":\"LUMO-MINE-R3-HITCHES-46313698864-1\",\"size\":167849,\"sha256\":\"c08429f1a9d3d0a1ad224a30670071e098f672a70faf739b0e61bfa6de96223a\",\"files\":{\"race\":\"mine-hitches/runtime_tiefenrausch_hitches.json\",\"world\":\"mountain/world.json\",\"visibility\":\"mountain/visibility.json\",\"rhythm\":\"mine-rhythm.json\",\"source\":\"source/acceptance.json\"}},\"comet_df1\":{\"source_run_id\":46314619180,\"source_run_attempt\":1,\"source_head_sha\":\"df1ba481b298169b84b33748a157dc068e1c6f28\",\"source_workflow\":\".github/workflows/lumo-driver-authoring-review.yml\",\"artifact_id\":15331881328,\"artifact_name\":\"LUMO-DRIVER-AUTHORING-comet-review-46314619180\",\"size\":73578321,\"sha256\":\"3e70dc6a3e168d7267a2695d5ba9cbec1c11f712b24e50058218158fa010fecd\",\"files\":{\"before\":\"driver-authoring/import_surface_before.json\",\"after\":\"driver-authoring/import_surface_after.json\",\"contract\":\"driver-authoring/surface_import_contract.json\",\"authoring\":\"driver-authoring/authoring_review.json\",\"clearance\":\"driver-authoring/current_clearance.json\",\"lod\":\"driver-authoring/lod_build.json\",\"visual\":\"driver-authoring/current_engine_views/visual_index.json\",\"seated_lod0_cockpit\":\"driver-authoring/current_engine_views/comet_seated_lod0_cockpit.png\",\"seated_lod0_rear\":\"driver-authoring/current_engine_views/comet_seated_lod0_rear.png\",\"seated_lod0_side\":\"driver-authoring/current_engine_views/comet_seated_lod0_side.png\",\"seated_lod1_side\":\"driver-authoring/current_engine_views/comet_seated_lod1_side.png\",\"seated_lod2_side\":\"driver-authoring/current_engine_views/comet_seated_lod2_side.png\",\"left_lod0_rear_quarter\":\"driver-authoring/current_engine_views/comet_left_lod0_rear_quarter.png\",\"right_lod0_cockpit\":\"driver-authoring/current_engine_views/comet_right_lod0_cockpit.png\",\"drift_lod0_rear\":\"driver-authoring/current_engine_views/comet_drift_lod0_rear.png\",\"drift_lod0_side\":\"driver-authoring/current_engine_views/comet_drift_lod0_side.png\",\"drift_lod0_rear_quarter\":\"driver-authoring/current_engine_views/comet_drift_lod0_rear_quarter.png\",\"drift_lod2_rear_quarter\":\"driver-authoring/current_engine_views/comet_drift_lod2_rear_quarter.png\",\"boost_lod1_rear_quarter\":\"driver-authoring/current_engine_views/comet_boost_lod1_rear_quarter.png\",\"jump_lod1_side\":\"driver-authoring/current_engine_views/comet_jump_lod1_side.png\",\"landing_lod0_side\":\"driver-authoring/current_engine_views/comet_landing_lod0_side.png\",\"landing_lod0_rear\":\"driver-authoring/current_engine_views/comet_landing_lod0_rear.png\",\"landing_lod0_rear_quarter\":\"driver-authoring/current_engine_views/comet_landing_lod0_rear_quarter.png\",\"landing_lod2_rear_quarter\":\"driver-authoring/current_engine_views/comet_landing_lod2_rear_quarter.png\",\"hit_lod0_rear\":\"driver-authoring/current_engine_views/comet_hit_lod0_rear.png\",\"hit_lod0_side\":\"driver-authoring/current_engine_views/comet_hit_lod0_side.png\",\"hit_lod0_rear_quarter\":\"driver-authoring/current_engine_views/comet_hit_lod0_rear_quarter.png\",\"hit_lod2_rear_quarter\":\"driver-authoring/current_engine_views/comet_hit_lod2_rear_quarter.png\",\"celebrate_lod0_rear\":\"driver-authoring/current_engine_views/comet_celebrate_lod0_rear.png\",\"celebrate_lod0_side\":\"driver-authoring/current_engine_views/comet_celebrate_lod0_side.png\",\"celebrate_lod0_rear_quarter\":\"driver-authoring/current_engine_views/comet_celebrate_lod0_rear_quarter.png\",\"celebrate_lod2_rear_quarter\":\"driver-authoring/current_engine_views/comet_celebrate_lod2_rear_quarter.png\"}}}")


def emit(kind: str, **values) -> None:
    print(PREFIX + json.dumps({"kind": kind, **values}, separators=(",", ":"), ensure_ascii=True), flush=True)


def checked_source(reader: GitHubReader, fixture: dict) -> tuple[dict, dict]:
    run = reader.api("/actions/runs/" + str(fixture["source_run_id"]))
    require(run.get("id") == fixture["source_run_id"] and run.get("head_sha") == fixture["source_head_sha"],
            "source run identity changed")
    require(run.get("run_attempt") == fixture["source_run_attempt"], "source run attempt changed")
    require(run.get("repository", {}).get("full_name") == REPOSITORY, "wrong source repository")
    require(run.get("path") == fixture["source_workflow"], "wrong source workflow")
    artifact = reader.api("/actions/artifacts/" + str(fixture["artifact_id"]))
    identity = artifact.get("workflow_run", {})
    require(artifact.get("id") == fixture["artifact_id"] and artifact.get("name") == fixture["artifact_name"],
            "artifact identity changed")
    require(identity.get("id") == fixture["source_run_id"] and identity.get("head_sha") == fixture["source_head_sha"],
            "artifact source changed")
    require(not artifact.get("expired", True), "original artifact expired")
    require(artifact.get("size_in_bytes") == fixture["size"], "artifact size changed")
    require(artifact.get("digest") == "sha256:" + fixture["sha256"], "artifact digest changed")
    require(artifact.get("created_at", "") >= run.get("run_started_at", ""),
            "artifact predates this source attempt")
    return run, artifact


def read_checked(archive: zipfile.ZipFile, path: str) -> tuple[bytes, str, list[int] | None]:
    limit = 2 * 1024 * 1024 if path.endswith(".png") else MAX_BYTES
    raw = read_member(archive, path, limit)
    if path.endswith(".png"):
        return raw, "image/png", list(png_dimensions(raw))
    parsed = json.loads(raw.decode("utf-8", errors="strict"))
    require(isinstance(parsed, (dict, list)), "selected JSON has no structured root")
    return raw, "application/json", None


def relay_part(raw: bytes, identity: dict, part: int, mime: str, dimensions) -> None:
    count = (len(raw) + PART_BYTES - 1) // PART_BYTES
    require(0 <= part < count, "requested part is outside this original file")
    offset = part * PART_BYTES
    segment = raw[offset:offset + PART_BYTES]
    digest = hashlib.sha256(raw).hexdigest()
    segment_digest = hashlib.sha256(segment).hexdigest()
    chunks = (len(segment) + CHUNK_BYTES - 1) // CHUNK_BYTES
    emit("FILE_BEGIN", **identity, bytes=len(raw), sha256=digest, mime_type=mime, pixels=dimensions,
         part_index=part, part_count=count, part_offset=offset, part_bytes=len(segment),
         part_sha256=segment_digest, chunk_bytes=CHUNK_BYTES, chunk_count=chunks)
    for seq, start in enumerate(range(0, len(segment), CHUNK_BYTES)):
        chunk = segment[start:start + CHUNK_BYTES]
        emit("FILE_CHUNK", transfer_id=identity["transfer_id"], part_index=part, seq=seq,
             bytes=len(chunk), sha256=hashlib.sha256(chunk).hexdigest(),
             base64=base64.b64encode(chunk).decode("ascii"))
    emit("FILE_END", **identity, bytes=len(raw), sha256=digest, part_index=part,
         part_count=count, part_bytes=len(segment), part_sha256=segment_digest, chunk_count=chunks,
         transport_part_complete=True, transport_file_complete=count == 1,
         gameplay_acceptance=False, visual_acceptance=False, device_measurement=False)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fixture", choices=sorted(FIXTURES), required=True)
    parser.add_argument("--file", required=True)
    parser.add_argument("--part", type=int, default=0)
    args = parser.parse_args()
    require(os.environ.get("GITHUB_REPOSITORY") == REPOSITORY, "run only in LUMO")
    require(os.environ.get("GITHUB_REF") == REVIEW_REF, "run only on the dedicated file-review branch")
    fixture = FIXTURES[args.fixture]
    require(args.file in fixture["files"], "file is not in the explicit pinned selection")
    path = fixture["files"][args.file]
    reader = GitHubReader()
    run, artifact = checked_source(reader, fixture)
    with tempfile.TemporaryFile() as temporary:
        digest = reader.archive(artifact, temporary)
        require(digest == "sha256:" + fixture["sha256"], "ZIP differs from the pinned source")
        with zipfile.ZipFile(temporary) as archive:
            raw, mime, dimensions = read_checked(archive, path)
    identity = {"transfer_id": str(fixture["source_run_id"]) + ":" + str(fixture["artifact_id"]) + ":" + args.file,
                "repository": REPOSITORY, "source_run_id": fixture["source_run_id"],
                "source_run_attempt": fixture["source_run_attempt"], "source_head_sha": fixture["source_head_sha"],
                "artifact_id": fixture["artifact_id"], "artifact_name": fixture["artifact_name"],
                "artifact_zip_sha256": fixture["sha256"], "fixture": args.fixture, "file_key": args.file,
                "member_path": path, "selection_commit": os.environ.get("GITHUB_SHA", "")}
    emit("PROVENANCE", **identity, source_run_conclusion=run.get("conclusion"),
         operation="untouched original artifact bytes; no replay or reinterpretation")
    relay_part(raw, identity, args.part, mime, dimensions)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except ReviewError as error:
        emit("ERROR", reason=str(error), transport_complete=False)
        raise SystemExit(1) from None
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile):
        emit("ERROR", reason="input, archive or network processing failed; no sensitive detail logged",
             transport_complete=False)
        raise SystemExit(1) from None
