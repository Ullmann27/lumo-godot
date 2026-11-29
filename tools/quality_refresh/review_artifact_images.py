#!/usr/bin/env python3
"""Read pinned LUMO QA artifacts and relay one untouched PNG plus frame JSON.

Only GET requests are used. Artifact contents are never extracted or executed.
The log protocol reports transport integrity, never gameplay/visual acceptance.
"""
from __future__ import annotations

import argparse
import base64
import contextlib
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import struct
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile
import zlib

REPOSITORY = "Ullmann27/lumo-godot"
REVIEW_REF = "refs/heads/feature/kart-image-review-20261129"
SOURCE_WORKFLOW = ".github/workflows/lumo-kart-reference-quality.yml"
PREFIX = "LUMO_IMAGE_REVIEW_V1 "
MAX_PNG = 2 * 1024 * 1024
MAX_FRAME_JSON = 128 * 1024
MAX_ARCHIVE = 1024 * 1024 * 1024
CHUNK_BYTES = 3072
TRACKS = {
    "loop_crown": "tiefenrausch",
    "shark_contact": "apex_lagune",
    "precision_landing": "tiefenrausch",
    "apex_start": "apex_lagune",
    "mine_entry": "tiefenrausch",
    "winter_decision": "winter_sprint",
    "apex_water": "apex_lagune",
}
LEGACY_IDS = (
    "bergwelt", "candy_cloud", "crystal_canyon", "desert_drift",
    "galaxy_ringway", "holo_city", "jungle_emerald_3600", "jungle_temple",
    "kristallflut_2800", "learning_lab", "riesengarten_2400", "sonnenhafen",
    "volcano_night", "vulkanexpress_3100", "windwerk_3000", "winter_sprint",
    "wolkensturm_3300", "zauberwald",
)
LEGACY_MOTIFS = {
    "legacy_" + track + "_" + role: (track, role)
    for track in LEGACY_IDS for role in ("mechanic", "landmark")
}
TRACKS.update({motif: track for motif, (track, role) in LEGACY_MOTIFS.items()})


class ReviewError(Exception):
    """A controlled error whose text contains neither secrets nor signed URLs."""


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ReviewError(message)


def emit(kind: str, **fields) -> None:
    print(PREFIX + json.dumps({"kind": kind, **fields}, separators=(",", ":"), ensure_ascii=True), flush=True)


def positive_int(value, field: str) -> int:
    require(type(value) is int and value > 0, field + " must be a positive integer")
    return value


def member_path(value) -> str:
    require(isinstance(value, str) and 0 < len(value) <= 240, "invalid archive member name")
    require("\\" not in value and "\x00" not in value, "invalid archive member separator")
    path = PurePosixPath(value)
    require(not path.is_absolute() and str(path) == value and ".." not in path.parts,
            "archive member must be an exact relative POSIX path")
    require(all(ord(char) >= 32 for char in value), "control character in archive member")
    return value


def load_manifest(path: str) -> dict:
    raw = Path(path).read_bytes()
    require(len(raw) <= 16384, "selection manifest exceeds 16 KiB")
    data = json.loads(raw)
    require(isinstance(data, dict) and type(data.get("schema")) is int and data["schema"] == 1,
            "unsupported manifest schema")
    require(set(data) == {"schema", "repository", "source_run_id", "source_run_attempt",
                         "source_head_sha", "selections"}, "unexpected or missing manifest field")
    require(data.get("repository") == REPOSITORY, "manifest repository is not LUMO")
    positive_int(data.get("source_run_id"), "source_run_id")
    positive_int(data.get("source_run_attempt"), "source_run_attempt")
    require(isinstance(data.get("source_head_sha"), str)
            and re.fullmatch(r"[0-9a-f]{40}", data["source_head_sha"]) is not None,
            "source_head_sha must be an explicit full commit SHA")
    selections = data.get("selections")
    require(isinstance(selections, list) and 1 <= len(selections) <= 6,
            "select one to six exact original images")
    seen = set()
    for entry in selections:
        require(isinstance(entry, dict), "selection is not an object")
        require(set(entry) == {"motif", "artifact_id", "artifact_name", "png"},
                "unexpected or missing selection field")
        motif = entry.get("motif")
        require(motif in TRACKS and motif not in seen, "unknown or duplicate motif")
        seen.add(motif)
        positive_int(entry.get("artifact_id"), "artifact_id")
        name = entry.get("artifact_name")
        require(isinstance(name, str) and len(name) <= 160
                and name.startswith("LUMO-KART-REFERENCE-")
                and name.endswith("-" + str(data["source_run_id"])),
                "artifact_name must explicitly name this QA run")
        png = member_path(entry.get("png"))
        require(png.endswith(".png"), "selection must name an original PNG")
        if motif in LEGACY_MOTIFS:
            track, role = LEGACY_MOTIFS[motif]
            require(png == "legacy/" + track + "_catalog_" + role + ".png",
                    "legacy motif requires its exact first-passage original PNG path")
        if motif == "apex_water":
            require(png == "captures/apex_lagune_water.png",
                    "apex_water requires the exact full-race water section PNG")
        if motif == "loop_crown":
            require(PurePosixPath(png).name == "loop_complete_with_100ms_hitch_loop_04.png",
                    "loop_crown requires the captured overhead loop state")
        if motif == "shark_contact":
            require(re.fullmatch(r"shark_hit_and_safe_recovery_event_[0-9]+_shark_contact\.png",
                                 PurePosixPath(png).name) is not None,
                    "shark_contact requires the actual contact event")
        if motif == "precision_landing":
            require(re.fullmatch(r"precision_valid_event_[0-9]+_spatial_landing\.png",
                                 PurePosixPath(png).name) is not None,
                    "precision_landing requires the actual valid landing event")
        if motif == "apex_start":
            require(PurePosixPath(png).name == "apex_lagune_start.png",
                    "apex_start requires the actual start image")
    data["_manifest_sha256"] = hashlib.sha256(raw).hexdigest()
    return data


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, stream, code, message, headers, new_url):
        return None


class GitHubReader:
    def __init__(self):
        self.token = os.environ.get("GH_TOKEN", "")
        require(bool(self.token), "GH_TOKEN is required for read-only artifact access")
        self.opener = urllib.request.build_opener(NoRedirect())

    def api(self, suffix: str, redirect: bool = False):
        url = "https://api.github.com/repos/" + REPOSITORY + suffix
        request = urllib.request.Request(url, method="GET", headers={
            "Authorization": "Bearer " + self.token,
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "lumo-exact-artifact-image-review",
        })
        try:
            with self.opener.open(request, timeout=45) as response:
                require(not redirect, "artifact download did not provide a storage redirect")
                raw = response.read(2 * 1024 * 1024 + 1)
                require(len(raw) <= 2 * 1024 * 1024, "GitHub metadata exceeds limit")
                return json.loads(raw)
        except urllib.error.HTTPError as error:
            if redirect and error.code in (301, 302, 303, 307, 308):
                location = error.headers.get("Location", "")
                error.close()
                return location
            error.close()
            raise ReviewError("GitHub read returned HTTP " + str(error.code)) from None

    def archive(self, artifact: dict, target) -> str:
        location = self.api("/actions/artifacts/" + str(artifact["id"]) + "/zip", redirect=True)
        # Authorization is deliberately never forwarded to storage redirects.
        for _ in range(4):
            parsed = urllib.parse.urlsplit(location)
            host = (parsed.hostname or "").lower()
            require(parsed.scheme == "https" and parsed.username is None and parsed.password is None,
                    "artifact storage redirect is not an anonymous HTTPS URL")
            require(any(host.endswith("." + domain) for domain in
                        ("blob.core.windows.net", "githubusercontent.com", "amazonaws.com")),
                    "artifact redirect is outside GitHub artifact storage")
            try:
                request = urllib.request.Request(location, method="GET",
                                                 headers={"User-Agent": "lumo-exact-artifact-image-review"})
                with self.opener.open(request, timeout=60) as response:
                    stated = response.headers.get("Content-Length")
                    require(stated is None or int(stated) <= MAX_ARCHIVE, "artifact archive exceeds 1 GiB")
                    digest = hashlib.sha256()
                    total = 0
                    while True:
                        chunk = response.read(1024 * 1024)
                        if not chunk:
                            break
                        total += len(chunk)
                        require(total <= MAX_ARCHIVE, "artifact archive exceeds 1 GiB")
                        target.write(chunk)
                        digest.update(chunk)
                expected = artifact.get("digest", "")
                actual = "sha256:" + digest.hexdigest()
                require(expected == actual, "downloaded ZIP does not match the GitHub artifact SHA256")
                target.seek(0)
                return actual
            except urllib.error.HTTPError as error:
                if error.code in (301, 302, 303, 307, 308):
                    location = error.headers.get("Location", "")
                    error.close()
                    continue
                error.close()
                raise ReviewError("Artifact storage returned HTTP " + str(error.code)) from None
        raise ReviewError("too many artifact storage redirects")


def check_source(reader: GitHubReader, data: dict, entries: list[dict]) -> tuple[dict, dict]:
    run = reader.api("/actions/runs/" + str(data["source_run_id"]))
    require(run.get("id") == data["source_run_id"] and run.get("head_sha") == data["source_head_sha"],
            "source run ID/commit does not match the fixed selection")
    require(run.get("run_attempt") == data["source_run_attempt"], "source run attempt changed")
    require(run.get("path") == SOURCE_WORKFLOW, "source run is not the LUMO reference QA workflow")
    require(run.get("repository", {}).get("full_name") == REPOSITORY, "wrong source repository")
    artifacts = {}
    for entry in entries:
        artifact_id = entry["artifact_id"]
        artifact = artifacts.get(artifact_id)
        if artifact is None:
            artifact = reader.api("/actions/artifacts/" + str(artifact_id))
            artifacts[artifact_id] = artifact
        identity = artifact.get("workflow_run", {})
        require(artifact.get("id") == artifact_id and artifact.get("name") == entry["artifact_name"],
                "artifact ID/name does not match the fixed selection")
        require(identity.get("id") == data["source_run_id"]
                and identity.get("head_sha") == data["source_head_sha"],
                "artifact does not belong to the exact source run/commit")
        require(not artifact.get("expired", True), "selected original artifact expired")
        size = artifact.get("size_in_bytes")
        require(type(size) is int and 0 < size <= MAX_ARCHIVE, "invalid or oversized artifact archive")
        require(re.fullmatch(r"sha256:[0-9a-f]{64}", artifact.get("digest", "")) is not None,
                "artifact lacks an immutable SHA256 digest")
        require(artifact.get("created_at", "") >= run.get("run_started_at", ""),
                "artifact predates the selected run attempt")
    return run, artifacts


def read_member(archive: zipfile.ZipFile, name: str, limit: int) -> bytes:
    entries = [info for info in archive.infolist() if info.filename == name]
    require(len(entries) == 1, "selected archive member is missing or duplicated")
    info = entries[0]
    require(not info.is_dir() and 0 < info.file_size <= limit, "selected member exceeds its byte limit")
    require(not info.flag_bits & 1, "encrypted artifact members are unsupported")
    with archive.open(info) as stream:
        raw = stream.read(limit + 1)
    require(len(raw) == info.file_size and len(raw) <= limit, "member size mismatch")
    return raw


def png_dimensions(raw: bytes) -> tuple[int, int]:
    require(len(raw) <= MAX_PNG and raw.startswith(b"\x89PNG\r\n\x1a\n"), "not an original PNG within 2 MiB")
    cursor, width, height, chunks, saw_data, ended = 8, 0, 0, 0, False, False
    while cursor < len(raw):
        require(cursor + 12 <= len(raw), "truncated PNG chunk")
        size = struct.unpack_from(">I", raw, cursor)[0]
        kind = raw[cursor + 4:cursor + 8]
        end = cursor + 12 + size
        require(end <= len(raw), "PNG chunk exceeds file")
        actual = zlib.crc32(raw[cursor + 4:cursor + 8 + size]) & 0xFFFFFFFF
        require(actual == struct.unpack_from(">I", raw, cursor + 8 + size)[0], "PNG CRC mismatch")
        if chunks == 0:
            require(kind == b"IHDR" and size == 13, "PNG lacks its original IHDR")
            width, height = struct.unpack_from(">II", raw, cursor + 8)
            require(0 < width <= 8192 and 0 < height <= 8192 and width * height <= 33554432,
                    "PNG pixel dimensions exceed review budget")
        require(not (chunks > 0 and kind == b"IHDR"), "duplicate PNG IHDR")
        saw_data = saw_data or kind == b"IDAT"
        cursor, chunks = end, chunks + 1
        if kind == b"IEND":
            require(size == 0 and cursor == len(raw), "PNG has trailing or invalid end data")
            ended = True
            break
    require(ended and saw_data, "PNG has no complete original image data")
    return width, height


def validate_frame(raw: bytes, entry: dict, dimensions: tuple[int, int]) -> dict:
    frame = json.loads(raw)
    require(isinstance(frame, dict), "frame JSON is not an object")
    require(frame.get("image") == PurePosixPath(entry["png"]).name, "frame JSON names a different image")
    require(frame.get("pixels") == list(dimensions), "frame JSON/PNG pixel dimensions disagree")
    require(frame.get("track") == TRACKS[entry["motif"]], "frame JSON names a different track")
    distance = frame.get("road_distance")
    if entry["motif"] == "winter_decision":
        require(type(distance) in (int, float) and 800 <= distance <= 1000,
                "selected winter image does not show the actual ice approach/decision corridor")
    if entry["motif"] == "mine_entry":
        require(type(distance) in (int, float) and 100 <= distance <= 435.5,
                "selected mine image is outside the actual entrance corridor")
    return frame


def emit_file(raw: bytes, kind: str, path: str, identity: dict) -> None:
    digest = hashlib.sha256(raw).hexdigest()
    count = (len(raw) + CHUNK_BYTES - 1) // CHUNK_BYTES
    emit("FILE_BEGIN", **identity, file_kind=kind, path=path, bytes=len(raw),
         sha256=digest, chunk_bytes=CHUNK_BYTES, chunk_count=count)
    for seq, start in enumerate(range(0, len(raw), CHUNK_BYTES)):
        chunk = raw[start:start + CHUNK_BYTES]
        emit("FILE_CHUNK", transfer_id=identity["transfer_id"], file_kind=kind, seq=seq,
             bytes=len(chunk), sha256=hashlib.sha256(chunk).hexdigest(),
             base64=base64.b64encode(chunk).decode("ascii"))
    emit("FILE_END", transfer_id=identity["transfer_id"], file_kind=kind,
         bytes=len(raw), sha256=digest, chunk_count=count)


def relay(reader: GitHubReader, data: dict, entry: dict, run: dict, artifact: dict) -> None:
    identity = {
        "transfer_id": str(data["source_run_id"]) + ":" + str(entry["artifact_id"]) + ":" + entry["motif"],
        "repository": REPOSITORY, "source_run_id": data["source_run_id"],
        "source_run_attempt": data["source_run_attempt"], "source_head_sha": data["source_head_sha"],
        "artifact_id": entry["artifact_id"], "artifact_name": artifact["name"], "motif": entry["motif"],
        "selection_commit": os.environ.get("GITHUB_SHA", ""),
        "manifest_sha256": data["_manifest_sha256"],
    }
    with tempfile.TemporaryFile() as temporary:
        zip_digest = reader.archive(artifact, temporary)
        with zipfile.ZipFile(temporary) as archive:
            png = read_member(archive, entry["png"], MAX_PNG)
            frame_path = entry["png"][:-4] + "_frame.json"
            metadata = read_member(archive, frame_path, MAX_FRAME_JSON)
    dimensions = png_dimensions(png)
    frame = validate_frame(metadata, entry, dimensions)
    emit("PROVENANCE", **identity, source_run_status=run.get("status"),
         source_run_conclusion=run.get("conclusion"), artifact_zip_sha256=zip_digest[7:],
         png_path=entry["png"], frame_json_path=frame_path, pixels=list(dimensions),
         track=frame["track"], road_distance=frame.get("road_distance"),
         renderer=frame.get("renderer"), graphics_profile=frame.get("graphics_profile"),
         gameplay_acceptance=False, visual_acceptance=False, device_measurement=False,
         operation="unchanged artifact bytes; no image rendering, scaling or editing")
    emit_file(metadata, "frame_json", frame_path, identity)
    emit_file(png, "png", entry["png"], identity)
    emit("REVIEW_COMPLETE", **identity, transport_complete=True,
         gameplay_acceptance=False, visual_acceptance=False, device_measurement=False)


def self_test() -> None:
    payload = bytes(range(256)) * 25
    output = io.StringIO()
    with contextlib.redirect_stdout(output):
        emit_file(payload, "test_bytes", "test.bin", {"transfer_id": "selftest"})
    records = [json.loads(line[len(PREFIX):]) for line in output.getvalue().splitlines()]
    chunks = [record for record in records if record["kind"] == "FILE_CHUNK"]
    rebuilt = b"".join(base64.b64decode(record["base64"], validate=True) for record in chunks)
    require(rebuilt == payload, "self-test byte transfer failed")
    require([record["seq"] for record in chunks] == list(range(len(chunks))), "self-test ordering failed")
    require(records[0]["sha256"] == hashlib.sha256(rebuilt).hexdigest(), "self-test full hash failed")
    for record in chunks:
        raw = base64.b64decode(record["base64"], validate=True)
        require(len(record["base64"]) <= 4096 and record["sha256"] == hashlib.sha256(raw).hexdigest(),
                "self-test chunk integrity failed")
    for bad in ["../file.png", "/file.png", "a\\b.png", "a//b.png"]:
        try:
            member_path(bad)
        except ReviewError:
            continue
        raise ReviewError("self-test path guard failed")
    with io.BytesIO() as stream:
        with zipfile.ZipFile(stream, "w") as archive:
            archive.writestr("a.txt", b"original")
        stream.seek(0)
        with zipfile.ZipFile(stream) as archive:
            require(read_member(archive, "a.txt", 20) == b"original", "self-test ZIP bytes changed")
            for name, limit in [("missing.txt", 20), ("a.txt", 3)]:
                try:
                    read_member(archive, name, limit)
                except ReviewError:
                    continue
                raise ReviewError("self-test ZIP boundary guard failed")
    try:
        png_dimensions(b"not a PNG")
    except ReviewError:
        pass
    else:
        raise ReviewError("self-test PNG signature guard failed")

    # A fake response tests that even a valid storage redirect receives no token.
    payload_zip = b"transport-unit-test-not-an-image"
    class TestResponse(io.BytesIO):
        headers = {"Content-Length": str(len(payload_zip))}
    class TestOpener:
        def open(self, request, timeout):
            require(request.get_method() == "GET", "self-test used a non-read request")
            require("Authorization" not in request.headers, "token forwarded to storage")
            return TestResponse(payload_zip)
    reader = GitHubReader.__new__(GitHubReader)
    reader.opener = TestOpener()
    reader.api = lambda suffix, redirect=False: "https://unit-test.blob.core.windows.net/archive"
    with io.BytesIO() as target:
        expected = "sha256:" + hashlib.sha256(payload_zip).hexdigest()
        require(reader.archive({"id": 1, "digest": expected}, target) == expected,
                "self-test ZIP digest failed")
        require(target.read() == payload_zip, "self-test storage bytes changed")
    print("LUMO_ARTIFACT_IMAGE_RELAY_SELF_TEST_OK")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--manifest", default=".github/lumo-kart-image-review.json")
    parser.add_argument("--plan", action="store_true")
    parser.add_argument("--motif", choices=sorted(TRACKS))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    require(os.environ.get("GITHUB_REPOSITORY") == REPOSITORY, "run only in the LUMO repository")
    require(os.environ.get("GITHUB_REF") == REVIEW_REF, "run only on the dedicated image-review branch")
    require(bool(args.plan) != bool(args.motif), "choose either plan or exactly one motif")
    data = load_manifest(args.manifest)
    entries = data["selections"] if args.plan else [
        entry for entry in data["selections"] if entry["motif"] == args.motif]
    require(bool(entries), "requested motif is not in the fixed selection")
    reader = GitHubReader()
    run, artifacts = check_source(reader, data, entries)
    if args.plan:
        matrix = json.dumps({"include": [{"motif": entry["motif"]} for entry in entries]}, separators=(",", ":"))
        output = os.environ.get("GITHUB_OUTPUT")
        require(bool(output), "GITHUB_OUTPUT is required for the bounded review matrix")
        with open(output, "a", encoding="utf-8") as stream:
            stream.write("matrix=" + matrix + "\n")
        emit("PLAN", source_run_id=data["source_run_id"], source_run_attempt=data["source_run_attempt"],
             source_head_sha=data["source_head_sha"], source_run_status=run.get("status"),
             source_run_conclusion=run.get("conclusion"), manifest_sha256=data["_manifest_sha256"],
             selections=entries, visual_acceptance=False, gameplay_acceptance=False)
    else:
        relay(reader, data, entries[0], run, artifacts[entries[0]["artifact_id"]])
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except ReviewError as error:
        emit("ERROR", reason=str(error), transport_complete=False, visual_acceptance=False)
        raise SystemExit(1) from None
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile, RuntimeError):
        # Do not expose HTTP response bodies, signed storage URLs, headers or tokens.
        emit("ERROR", reason="input, archive or network processing failed; no sensitive detail logged",
             transport_complete=False, visual_acceptance=False)
        raise SystemExit(1) from None
