#!/usr/bin/env python3
"""Transport original pinned renderer PNGs through bounded hash-labelled CI logs."""
from __future__ import annotations
import argparse, base64, hashlib, json, os, struct, tempfile
from pathlib import Path
import urllib.error, urllib.parse, urllib.request
import zipfile

API = "https://api.github.com/repos/Ullmann27/lumo-godot"
MANIFEST = Path(__file__).with_name("visual_artifact_tasks.json")
MAX_PNG_BYTES = 5 * 1024 * 1024

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, target):
        return None

def request(path):
    token = os.environ.get("GH_TOKEN", "")
    if not token:
        raise RuntimeError("Read-only Actions token is required")
    return urllib.request.Request(API + path, headers={
        "Accept": "application/vnd.github+json", "Authorization": "Bearer " + token,
        "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "lumo-original-frame-review"})

def check_metadata(task):
    with urllib.request.urlopen(request("/actions/artifacts/" + str(task["artifact_id"])), timeout=60) as stream:
        data = json.load(stream)
    run = data["workflow_run"]
    if (data["id"] != task["artifact_id"] or data["expired"]
            or data["size_in_bytes"] != task["archive_bytes"]
            or data["digest"] != "sha256:" + task["archive_sha256"]
            or run["id"] != task["run_id"] or run["head_sha"] != task["source_commit"]
            or run["repository_id"] != 1251414584):
        raise ValueError("Artifact identity, source commit or digest differs from the pinned task")
    return data

def download(task, destination):
    opener = urllib.request.build_opener(NoRedirect)
    try:
        stream = opener.open(request("/actions/artifacts/" + str(task["artifact_id"]) + "/zip"), timeout=60)
    except urllib.error.HTTPError as error:
        if error.code not in (301, 302, 303, 307, 308):
            raise
        target = error.headers.get("Location", "")
        if urllib.parse.urlsplit(target).scheme != "https":
            raise ValueError("Artifact redirect must use HTTPS")
        # The API authorization header is never forwarded to artifact storage.
        stream = urllib.request.urlopen(target, timeout=60)
    digest, count = hashlib.sha256(), 0
    with stream, destination.open("wb") as output:
        while chunk := stream.read(1024 * 1024):
            count += len(chunk)
            if count > task["archive_bytes"]:
                raise ValueError("Artifact exceeds its pinned archive size")
            output.write(chunk)
            digest.update(chunk)
    if count != task["archive_bytes"] or digest.hexdigest() != task["archive_sha256"]:
        raise ValueError("Downloaded archive differs from the pinned original")

def read_member(archive, name, limit):
    info = archive.getinfo(name)
    if info.is_dir() or not 0 < info.file_size <= limit:
        raise ValueError("Unexpected member size: " + name)
    return archive.read(info)

def emit_png(archive, task_id, task, name):
    data = read_member(archive, name, MAX_PNG_BYTES)
    if not data.startswith(b"\x89PNG\r\n\x1a\n") or data[12:16] != b"IHDR":
        raise ValueError("Selected member is not a PNG: " + name)
    dimensions = list(struct.unpack(">II", data[16:24]))
    if not all(0 < value <= 4096 for value in dimensions):
        raise ValueError("PNG dimensions exceed the review bounds")
    frame_name = name.removesuffix(".png") + "_frame.json"
    raw_frame = read_member(archive, frame_name, 128 * 1024)
    frame = json.loads(raw_frame)
    if (frame.get("image") != Path(name).name or frame.get("track") != task["track"]
            or frame.get("pixels") != dimensions):
        raise ValueError("Original frame facts do not identify this PNG")
    encoded = base64.b64encode(data).decode("ascii")
    chunks = [encoded[index:index + 12000] for index in range(0, len(encoded), 12000)]
    digest = hashlib.sha256(data).hexdigest()
    blob = hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()
    identity = task_id + "/" + Path(name).name
    begin = {"id": identity, "member": name, "bytes": len(data), "sha256": digest,
        "git_blob_sha1": blob, "dimensions": dimensions, "chunks": len(chunks),
        "archive_crc32": format(archive.getinfo(name).CRC, "08x"),
        "artifact_id": task["artifact_id"], "archive_sha256": task["archive_sha256"],
        "source_run_id": task["run_id"], "source_commit": task["source_commit"],
        "frame_member": frame_name, "frame_sha256": hashlib.sha256(raw_frame).hexdigest(),
        "frame": frame, "scope": "Original unmodified renderer PNG; no gameplay or visual acceptance inferred"}
    print("LUMO_VISUAL_BEGIN " + json.dumps(begin, separators=(",", ":")), flush=True)
    for index, chunk in enumerate(chunks):
        print("LUMO_VISUAL_CHUNK " + json.dumps(
            {"id": identity, "index": index, "base64": chunk}, separators=(",", ":")), flush=True)
    print("LUMO_VISUAL_END " + json.dumps(
        {"id": identity, "chunks": len(chunks), "sha256": digest, "git_blob_sha1": blob},
        separators=(",", ":")), flush=True)

def main():
    tasks = json.loads(MANIFEST.read_text())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--task", required=True, choices=sorted(tasks))
    task_id = parser.parse_args().task
    task = tasks[task_id]
    if not 1 <= len(task["members"]) <= 2 or len(set(task["members"])) != len(task["members"]):
        raise ValueError("Each task requires one or two distinct PNG members")
    source = check_metadata(task)
    with tempfile.TemporaryDirectory(prefix="lumo-frame-", dir=os.environ.get("RUNNER_TEMP")) as folder:
        destination = Path(folder) / "source.zip"
        download(task, destination)
        with zipfile.ZipFile(destination) as archive:
            names = archive.namelist()
            if len(names) != len(set(names)):
                raise ValueError("Duplicate archive member names are ambiguous")
            for member in task["members"]:
                if not member.startswith("legacy/") or not member.endswith(".png"):
                    raise ValueError("Only explicit legacy PNG members are allowed")
                emit_png(archive, task_id, task, member)
    print("LUMO_VISUAL_TRANSPORT_OK " + json.dumps(
        {"task": task_id, "artifact": source["id"], "source_commit": task["source_commit"],
         "original_images": len(task["members"]), "does_not_claim_visual_acceptance": True}), flush=True)
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
