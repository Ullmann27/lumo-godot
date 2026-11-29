#!/usr/bin/env python3
"""Build the five licensed LUMO racing-music masters without dynamic compression.

The pinned source downloads are authored loops by MintoDog, released as CC0 on
OpenGameArt. This tool changes only linear level and Vorbis encoding: no tempo
shift, rearrangement, inserted pause, loop cut, compressor, or synthetic layer.
Requires Python 3.10+, FFmpeg/ffprobe and NumPy. Compressed sources are cached in
a temporary directory unless --source-cache is supplied. No PCM file is written.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import subprocess
import tempfile
import urllib.request
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parents[2]
DESTINATION = ROOT / "assets/audio/kart/music_refresh"
TARGET_LUFS = -16.5
MAX_TRUE_PEAK_DBFS = -2.0
ENCODER_PEAK_MARGIN_DB = 0.4
LICENSE_URL = "https://creativecommons.org/publicdomain/zero/1.0/"


@dataclass(frozen=True)
class Track:
    slot: str
    title: str
    source_page: str
    source_file: str
    source_sha256: str
    source_bpm: int
    character: str

    @property
    def download_url(self) -> str:
        return "https://opengameart.org/sites/default/files/" + self.source_file


TRACKS = (
    Track(
        "menu", "Sunny City", "https://opengameart.org/content/sunny-city",
        "sunny_city_bpm120_0.ogg",
        "76c025ea1ea5bce1d7f3fd881e64fca7d73e0f886e778c97c03af05d0614fde1",
        120, "Bright piano and saxophone racing theme for the menu and garage.",
    ),
    Track(
        "coast", "Cool Highway [Remake]",
        "https://opengameart.org/content/cool-highway-remake",
        "cool_highway_remake_bpm140_0.ogg",
        "33dfa0ed9bdf535469f15a7e12f720d3e5d117a42d1e680bb93a20fd1c57929c",
        140, "Driving electronic highway theme for coastal racing.",
    ),
    Track(
        "forest", "Joyful Jungle", "https://opengameart.org/content/joyful-jungle",
        "joyful_jungle_bpm140_0.ogg",
        "cb51965c9f2ee728cf30d6dce3d9b43e88921ed93f8e82782d94f695a02ae21c",
        140, "Bright jungle racing theme for woodland and jungle courses.",
    ),
    Track(
        "mountain", "Hot Roadway [Remake]",
        "https://opengameart.org/content/hot-roadway-remake",
        "hot_roadway_remake_bpm160_0.ogg",
        "a49119be84ec5d4daefd3983a7609a3482e725056d2209f1138fbf202ed501b8",
        160, "Upbeat electric-guitar racing theme for mountain and action courses.",
    ),
    Track(
        "neon", "Pure Raceway", "https://opengameart.org/content/pure-raceway",
        "pure_raceway_bpm160_0.ogg",
        "e384208fc0bed123b68fd31e28df2d7bc3e8463551e49d681d700b2c21565e5d",
        160, "Positive fast synth racing theme for futuristic courses.",
    ),
)


def command(arguments: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(arguments, check=True, text=True, capture_output=True)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def source_for(track: Track, cache: Path) -> Path:
    target = cache / (track.slot + ".ogg")
    if not target.exists():
        request = urllib.request.Request(
            track.download_url, headers={"User-Agent": "LUMO-Music-Asset-Builder/1.0"}
        )
        with urllib.request.urlopen(request, timeout=45) as response:
            data = response.read()
        if not data.startswith(b"OggS"):
            raise ValueError(f"{track.slot}: the source did not return an Ogg file")
        target.write_bytes(data)
    actual = sha256(target)
    if actual != track.source_sha256:
        raise ValueError(f"{track.slot}: source SHA256 changed: {actual}")
    return target


def loudness(path: Path) -> dict[str, float]:
    result = command([
        "ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af",
        f"loudnorm=I={TARGET_LUFS}:TP={MAX_TRUE_PEAK_DBFS}:LRA=11:print_format=json",
        "-f", "null", "-",
    ])
    start = result.stderr.rfind("{")
    end = result.stderr.rfind("}")
    if start < 0 or end < start:
        raise ValueError(f"{path.name}: FFmpeg did not produce loudness measurements")
    data = json.loads(result.stderr[start:end + 1])
    values = {
        "integrated_lufs": float(data["input_i"]),
        "true_peak_dbfs": float(data["input_tp"]),
        "loudness_range_lu": float(data["input_lra"]),
    }
    if not all(math.isfinite(value) for value in values.values()):
        raise ValueError(f"{path.name}: non-finite loudness measurements")
    return values


def audio_properties(path: Path) -> dict[str, int | float]:
    result = command([
        "ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
        "format=duration:stream=sample_rate,channels", "-of", "json", str(path),
    ])
    data = json.loads(result.stdout)
    stream = data["streams"][0]
    return {
        "duration_seconds": float(data["format"]["duration"]),
        "sample_rate_hz": int(stream["sample_rate"]),
        "channels": int(stream["channels"]),
    }


def seam_properties(path: Path) -> dict[str, float]:
    """Measure the actual decoded seam; do not invent or alter loop endpoints."""
    result = subprocess.run([
        "ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2",
        "-ar", "44100", "-acodec", "pcm_f32le", "-",
    ], check=True, capture_output=True)
    pcm = np.frombuffer(result.stdout, dtype="<f4").reshape(-1, 2)
    if pcm.shape[0] < 44100:
        raise ValueError(f"{path.name}: music master is too short")
    edge = np.concatenate((pcm[:4410], pcm[-4410:]), axis=0)
    return {
        "loop_boundary_step_peak": round(float(np.max(np.abs(pcm[0] - pcm[-1]))), 8),
        "first_100ms_rms": round(float(np.sqrt(np.mean(pcm[:4410] ** 2))), 8),
        "last_100ms_rms": round(float(np.sqrt(np.mean(pcm[-4410:] ** 2))), 8),
        "edge_adjacent_step_99_percentile": round(
            float(np.quantile(np.abs(np.diff(edge, axis=0)), 0.99)), 8
        ),
    }


def encode(track: Track, source: Path, target: Path, gain_db: float) -> None:
    command([
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(source),
        "-vn", "-map_metadata", "-1", "-af", f"volume={gain_db:.6f}dB,asetpts=N/SR/TB",
        "-ac", "2", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5",
        "-fflags", "+bitexact", "-flags:a", "+bitexact",
        "-metadata", f"title={track.title} - LUMO master",
        "-metadata", "artist=MintoDog",
        "-metadata", "license=CC0-1.0",
        "-metadata", f"source={track.source_page}",
        "-metadata", "comment=Original complete loop; linear gain only; no tempo change",
        str(target),
    ])


def build(track: Track, cache: Path, output: Path) -> dict[str, object]:
    source = source_for(track, cache)
    source_level = loudness(source)
    source_info = audio_properties(source)
    gain_db = min(
        TARGET_LUFS - source_level["integrated_lufs"],
        MAX_TRUE_PEAK_DBFS - ENCODER_PEAK_MARGIN_DB - source_level["true_peak_dbfs"],
    )
    target = output / (track.slot + ".ogg")
    encode(track, source, target, gain_db)
    result_level = loudness(target)
    # A different Vorbis build may move the intersample peak slightly. Correct
    # solely by reducing gain; never conceal it with a hard limiter.
    if result_level["true_peak_dbfs"] > MAX_TRUE_PEAK_DBFS:
        gain_db -= result_level["true_peak_dbfs"] - MAX_TRUE_PEAK_DBFS + 0.15
        encode(track, source, target, gain_db)
        result_level = loudness(target)
    result_info = audio_properties(target)
    if result_info["duration_seconds"] <= 55.0:
        raise ValueError(f"{track.slot}: music must exceed 55 seconds")
    if abs(result_info["duration_seconds"] - source_info["duration_seconds"]) > 0.001:
        raise ValueError(f"{track.slot}: original loop duration changed")
    if result_level["true_peak_dbfs"] > MAX_TRUE_PEAK_DBFS:
        raise ValueError(f"{track.slot}: output exceeds the true-peak ceiling")
    if result_level["integrated_lufs"] > -16.0:
        raise ValueError(f"{track.slot}: output is louder than the music-master target")
    entry: dict[str, object] = asdict(track)
    entry.update({
        "creator": "MintoDog",
        "license": "CC0-1.0",
        "license_url": LICENSE_URL,
        "download_url": track.download_url,
        "license_verified_on": "2026-11-29",
        "license_evidence": "Author's OpenGameArt upload explicitly lists CC0.",
        "loop_evidence": "Author's upload explicitly describes this music as loopable.",
        "source_bpm_basis": "BPM in the original download filename; not independently beat-tracked.",
        "additional_sample_credits_on_source_page": [],
        "output_file": target.name,
        "output_sha256": sha256(target),
        "output_bytes": target.stat().st_size,
        "source_audio": source_info | source_level,
        "output_audio": result_info | result_level | seam_properties(target),
        "processing": {
            "linear_gain_db": round(gain_db, 6),
            "codec": "Ogg Vorbis / libvorbis quality 5",
            "sample_rate_hz": 44100,
            "channels": 2,
            "tempo_changed": False,
            "arrangement_changed": False,
            "loop_endpoints_changed": False,
            "dynamic_compression_or_limiter": False,
        },
    })
    print(json.dumps({
        "slot": track.slot, "output": str(target),
        "seconds": result_info["duration_seconds"],
        "lufs": result_level["integrated_lufs"],
        "true_peak_dbfs": result_level["true_peak_dbfs"],
    }), flush=True)
    return entry


def run(cache: Path, output: Path) -> None:
    cache.mkdir(parents=True, exist_ok=True)
    output.mkdir(parents=True, exist_ok=True)
    entries = [build(track, cache, output) for track in TRACKS]
    manifest = {
        "schema_version": 1,
        "generated_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "collection": "LUMO racing music refresh",
        "target_integrated_lufs": TARGET_LUFS,
        "maximum_true_peak_dbfs": MAX_TRUE_PEAK_DBFS,
        "tracks": entries,
    }
    (output / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-cache", type=Path)
    parser.add_argument("--output", type=Path, default=DESTINATION)
    args = parser.parse_args()
    if args.source_cache is not None:
        run(args.source_cache.resolve(), args.output.resolve())
    else:
        with tempfile.TemporaryDirectory(prefix="lumo-music-sources-") as folder:
            run(Path(folder), args.output.resolve())


if __name__ == "__main__":
    main()
