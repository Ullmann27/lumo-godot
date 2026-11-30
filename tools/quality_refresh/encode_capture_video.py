#!/usr/bin/env python3
"""Encode consecutive real runtime captures without claiming device frame rate."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from fractions import Fraction
import hashlib
import json
from pathlib import Path
import re
import subprocess


def digest(path: Path) -> str:
    hasher = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            hasher.update(chunk)
    return hasher.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--frames", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--remove-frames", action="store_true")
    parser.add_argument("--source-acceptance", choices=("success", "failure", "cancelled", "skipped"), default=None)
    args = parser.parse_args()
    directory = args.frames.resolve()
    output = args.output.resolve()
    metadata_path = directory / "video.json"
    metadata = json.loads(metadata_path.read_text())
    fps = metadata.get("fps")
    if fps not in (15, 30):
        raise ValueError("Runtime metadata must explicitly declare a 15 or 30 fps capture interval")
    if metadata.get("mode") != "deterministic_input_replay" or metadata.get("measured_device_fps") is not False:
        raise ValueError("Runtime must identify deterministic capture and explicitly reject a measured device FPS claim")
    frames = sorted(directory.glob("frame_*.jpg"))
    if not frames:
        raise ValueError("No actual runtime frames found")
    if metadata.get("frames") != len(frames):
        raise ValueError("Runtime-reported frame count differs from the files actually written")
    for index, path in enumerate(frames, start=1):
        if path.name != f"frame_{index:06d}.jpg" or not re.fullmatch(r"frame_\d{6}\.jpg", path.name):
            raise ValueError("Capture sequence must begin at 1 and contain no gaps: " + path.name)
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError("Refusing to replace prior video evidence: " + str(output))
    frame_provenance = [{"path": path.name, "sha256": digest(path), "bytes": path.stat().st_size} for path in frames]
    command = [
        "ffmpeg", "-hide_banner", "-loglevel", "warning", "-nostdin", "-n",
        "-framerate", str(fps), "-start_number", "1", "-i", str(directory / "frame_%06d.jpg"),
        "-frames:v", str(len(frames)), "-c:v", "libx264", "-preset", "medium", "-crf", "18",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(output),
    ]
    subprocess.run(command, check=True)
    probe = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames",
        "-show_entries", "stream=width,height,nb_read_frames,r_frame_rate,avg_frame_rate,duration",
        "-of", "json", str(output),
    ], text=True))
    streams = probe.get("streams", [])
    if len(streams) != 1:
        raise ValueError("Encoded video must contain exactly one selected video stream")
    stream = streams[0]
    if int(stream.get("nb_read_frames", -1)) != len(frames):
        raise ValueError("Encoded frame count differs from actual source captures")
    for dimension in ("width", "height"):
        if stream.get(dimension) != metadata.get(dimension):
            raise ValueError("Encoded resolution differs from declared runtime capture: " + dimension)
    if Fraction(stream["avg_frame_rate"]) != fps or Fraction(stream["r_frame_rate"]) != fps:
        raise ValueError("Encoded frame interval differs from the runtime metadata")
    expected_seconds = len(frames) / fps
    if abs(float(stream["duration"]) - expected_seconds) > 1.0 / fps:
        raise ValueError("Encoded duration differs from the continuous capture sequence")
    report = {
        "status": "PASS",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "scope": "Continuous images of deterministic input replay from the actual game renderer. Capture FPS is simulated-time sampling, not device-performance evidence.",
        "metadata": metadata,
        "metadata_sha256": digest(metadata_path),
        "frames": frame_provenance,
        "frame_count": len(frames),
        "simulated_seconds": expected_seconds,
        "command": command,
        "ffprobe": probe,
        "output": {"path": output.name, "sha256": digest(output), "bytes": output.stat().st_size},
        "removed_source_frames_after_verified_encoding": args.remove_frames,
        "measured_device_fps": False,
        "source_acceptance": args.source_acceptance,
        "acceptance_scope": "PASS verifies encoding integrity only; a failed race or mechanic remains failed.",
    }
    report_path = output.with_suffix(".encoding.json")
    report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    if args.remove_frames:
        for path in frames:
            path.unlink()
    print(json.dumps({"status": "PASS", "frames": len(frames), "capture_fps": fps, "video": str(output), "report": str(report_path)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
