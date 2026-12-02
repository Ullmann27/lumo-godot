#!/usr/bin/env python3
"""Build the 24 CC0 sample-based kart motor voices from their checked-in recipes.

Requirements: Python 3.10+, numpy, scipy, and ffmpeg on PATH.
Run from any directory, for example:
  python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources
  python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources --offline

Source recordings are checksum pinned in assets/audio/kart/motors/manifest.json.
The cache holds the original downloaded bytes; the game ships only the processed
mono PCM16 loops. Public Freesound HQ MP3s are identified as such in the manifest.
The recipe records exact segments, blends, playback rates, filters and output
levels. The build uses no cloud audio generation and no paid assets or API keys.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import urllib.request
import wave
import zipfile

import numpy as np
import scipy


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "assets/audio/kart/motors"
RATE = 24_000
BUILD_VERSION = 1


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def source_bytes(
    source: dict, cache: Path, archives: dict[str, bytes], offline: bool
) -> bytes:
    """Return only verified source bytes; never silently replace a changed source."""
    cached = cache / source["cache_filename"]
    if cached.is_file():
        data = cached.read_bytes()
    elif offline:
        raise RuntimeError(f"Missing cached source in offline mode: {cached}")
    else:
        url = source["download_url"]
        print(f"Downloading {source['cache_filename']} from {source['source_url']}", flush=True)
        if source.get("archive_member"):
            if url not in archives:
                with urllib.request.urlopen(url, timeout=45) as response:
                    archives[url] = response.read()
            with zipfile.ZipFile(io.BytesIO(archives[url])) as archive:
                data = archive.read(source["archive_member"])
        else:
            with urllib.request.urlopen(url, timeout=45) as response:
                data = response.read()
        if sha256(data) != source["source_sha256"]:
            raise RuntimeError(f"Source checksum changed: {source['cache_filename']}")
        cached.write_bytes(data)
    if sha256(data) != source["source_sha256"]:
        raise RuntimeError(f"Cached source checksum mismatch: {cached}")
    return data


def decode(path: Path) -> np.ndarray:
    """Decode without integer clipping, then use ffmpeg's normal mono downmix."""
    result = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE),
         "-f", "f32le", "pipe:1"],
        check=True, capture_output=True,
    )
    audio = np.frombuffer(result.stdout, dtype="<f4").astype(np.float64)
    if audio.size < RATE // 10 or not np.all(np.isfinite(audio)):
        raise RuntimeError(f"Invalid decoded audio: {path}")
    return audio


def rms(audio: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(audio))))


def dbfs(level: float) -> float:
    return 20.0 * math.log10(max(level, 1e-12))


def periodic_filter(
    audio: np.ndarray, highpass: float, lowpass: float,
    gains: list[float] | None = None, centers: list[float] | None = None,
) -> np.ndarray:
    """Circular FFT filtering keeps filter-state discontinuities out of the seam."""
    frequencies = np.fft.rfftfreq(audio.size, 1.0 / RATE)
    nonzero = np.maximum(frequencies, 1.0)
    response = 1.0 / np.sqrt(1.0 + np.power(highpass / nonzero, 6))
    response *= 1.0 / np.sqrt(1.0 + np.power(nonzero / lowpass, 10))
    if gains is not None and centers is not None:
        equalizer = np.zeros_like(frequencies)
        for center, gain in zip(centers, gains, strict=True):
            distance = np.log2(nonzero / center) / 0.72
            equalizer += gain * np.exp(-0.5 * np.square(distance))
        response *= np.power(10.0, equalizer / 20.0)
    response[0] = 0.0
    return np.fft.irfft(np.fft.rfft(audio) * response, n=audio.size)


def overlap_loop(audio: np.ndarray, overlap_frames: int) -> np.ndarray:
    """Blend the continuation into the head; the wrap keeps adjacent source samples.

    Input has N + overlap_frames samples. The output has N samples. Its head
    begins at original sample N and its tail ends at N-1, so no arbitrary end
    sample is joined to the start. The half-cosine blend has zero end slopes.
    """
    count = audio.size - overlap_frames
    if count <= overlap_frames:
        raise ValueError("Audio segment is too short for its loop overlap")
    result = audio[:count].copy()
    blend = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, overlap_frames))
    result[:overlap_frames] = (
        audio[count:] * (1.0 - blend) + audio[:overlap_frames] * blend
    )
    return result


def layer_audio(
    decoded: dict[str, np.ndarray], layer: dict, frames: int, overlap: int,
    prepared: dict[tuple, np.ndarray],
) -> np.ndarray:
    key = (layer["source_id"], layer["start_seconds"], layer["duration_seconds"])
    if key not in prepared:
        source = decoded[layer["source_id"]]
        begin = round(float(layer["start_seconds"]) * RATE)
        end = begin + round(float(layer["duration_seconds"]) * RATE)
        if begin < 0 or end > source.size:
            raise ValueError(f"Segment lies outside source recording: {key}")
        region = source[begin:end].copy()
        region -= float(np.mean(region))
        region = overlap_loop(region, min(RATE // 10, region.size // 8))
        region = periodic_filter(region, 24.0, 4_200.0)
        level = rms(region)
        if level < 1e-7:
            raise ValueError(f"Silent source region: {key}")
        prepared[key] = region / level
    region = prepared[key]
    positions = np.arange(frames + overlap) * float(layer["playback_rate"])
    indices = np.floor(positions).astype(np.int64)
    fraction = positions - indices
    first = region[indices % region.size]
    second = region[(indices + 1) % region.size]
    resampled = first + (second - first) * fraction
    return overlap_loop(resampled, overlap) * float(layer["gain"])


def finish_loop(audio: np.ndarray, target_db: float, peak_limit: float) -> np.ndarray:
    """Set equal perceived foundation levels while leaving mixer headroom."""
    audio -= float(np.mean(audio))
    current_rms = rms(audio)
    if current_rms < 1e-8:
        raise ValueError("Silent motor mix")
    gain = min(
        math.pow(10.0, target_db / 20.0) / current_rms,
        peak_limit / max(float(np.max(np.abs(audio))), 1e-8),
    )
    audio *= gain
    # Locate a naturally flat place in the already continuous periodic waveform.
    # Rotation changes no sound; it makes an editor's displayed start/end easy
    # to inspect and avoids quantized endpoint jumps in loop importers.
    derivative = np.abs(audio - np.roll(audio, 1))
    curvature = np.abs(np.roll(audio, -1) - 2.0 * audio + np.roll(audio, 1))
    seam = int(np.argmin(derivative + 0.05 * curvature))
    return np.roll(audio, -seam)


def make_motor(
    profile: dict, layer_name: str, decoded: dict[str, np.ndarray],
    prepared: dict[tuple, np.ndarray],
) -> np.ndarray:
    processing = profile["processing"]
    frames = round(float(processing["output_duration_seconds"]) * RATE)
    overlap = round(float(processing["loop_overlap_seconds"]) * RATE)
    result = np.zeros(frames, dtype=np.float64)
    for layer in profile["layers"][layer_name]:
        result += layer_audio(decoded, layer, frames, overlap, prepared)
    result /= max(rms(result), 1e-8)
    lowpass = float(processing[f"{layer_name}_lowpass_hz"])
    result = periodic_filter(
        result, float(processing["highpass_hz"]), lowpass,
        processing[f"{layer_name}_eq_db"], processing["eq_centers_hz"],
    )
    # The modest saturation adds body from the recordings, rather than replacing
    # every car with the same oscillator. A final low-pass removes bright edges.
    drive = float(processing["saturation_drive"]) * (1.08 if layer_name == "load" else 1.0)
    result = np.tanh(result * 0.35 * drive) / max(0.35 * drive, 0.01)
    air_mix = float(processing["procedural_air_mix"])
    generator = np.random.Generator(np.random.PCG64(int(processing["seed"]) + (1 if layer_name == "load" else 0)))
    air = periodic_filter(generator.standard_normal(frames), 160.0, lowpass * 0.8)
    result += air / max(rms(air), 1e-8) * rms(result) * air_mix
    result = periodic_filter(result, float(processing["highpass_hz"]), lowpass)
    return finish_loop(
        result, float(processing[f"{layer_name}_rms_dbfs"]),
        float(processing["peak_limit"]),
    )


def make_shift(recipe: dict, decoded: dict[str, np.ndarray]) -> np.ndarray:
    source = decoded[recipe["source_id"]]
    start = round(float(recipe["start_seconds"]) * RATE)
    frames = round(float(recipe["duration_seconds"]) * RATE)
    source_frames = round(frames * float(recipe["playback_rate"]))
    region = source[start:start + source_frames]
    if region.size != source_frames:
        raise ValueError("Gear-shift segment lies outside source recording")
    positions = np.linspace(0, source_frames - 1, frames)
    result = np.interp(positions, np.arange(source_frames), region)
    result = periodic_filter(result, float(recipe["highpass_hz"]), float(recipe["lowpass_hz"]))
    attack = round(RATE * 0.006)
    release = round(RATE * 0.025)
    result[:attack] *= np.linspace(0.0, 1.0, attack) ** 2
    result[-release:] *= np.linspace(1.0, 0.0, release) ** 2
    gain = min(
        math.pow(10.0, float(recipe["rms_dbfs"]) / 20.0) / max(rms(result), 1e-8),
        float(recipe["peak_limit"]) / max(float(np.max(np.abs(result))), 1e-8),
    )
    return result * gain


def write_audio(path: Path, audio: np.ndarray, loop: bool, source_ids: list[str]) -> dict:
    pcm = np.rint(audio * 32767.0).astype("<i2")
    quantized = pcm.astype(np.float64) / 32768.0
    if float(np.max(np.abs(quantized))) > 0.9 or rms(quantized) < 0.025:
        raise ValueError(f"Audio level outside delivery gate: {path.name}")
    step_rms = rms(np.diff(quantized))
    seam_jump = abs(float(quantized[0] - quantized[-1]))
    if loop and seam_jump > max(0.02, 1.5 * step_rms):
        raise ValueError(f"Loop seam outside delivery gate: {path.name}")
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(pcm.tobytes())
    write_import_settings(path, loop, int(pcm.size))
    return {
        "sha256": sha256(path.read_bytes()), "frames": int(pcm.size),
        "duration_seconds": round(pcm.size / RATE, 6),
        "rms_dbfs": round(dbfs(rms(quantized)), 4),
        "peak_dbfs": round(dbfs(float(np.max(np.abs(quantized)))), 4),
        "dc_offset": round(float(np.mean(quantized)), 8),
        "loop_seam_jump": round(seam_jump, 8), "loop": loop,
        "source_ids": sorted(set(source_ids)),
    }


def resource_uid(source_uri: str) -> str:
    """Stable positive 63-bit UID in Godot 4.6's exact base-34 alphabet.

    Godot intentionally excludes z and 9 for compatibility (resource_uid.cpp).
    Namespacing the complete resource path keeps regeneration independent of
    an editor cache and prevents the first import from modifying tracked files.
    """
    raw = hashlib.sha256(("lumo-kart-motor-v1:" + source_uri).encode("utf-8")).digest()
    number = int.from_bytes(raw[:8], "big") & 0x7FFFFFFFFFFFFFFF
    alphabet = "abcdefghijklmnopqrstuvwxy012345678"
    encoded = ""
    while True:
        number, digit = divmod(number, len(alphabet))
        encoded = alphabet[digit] + encoded
        if number == 0:
            return "uid://" + encoded


def write_import_settings(path: Path, loop: bool, frames: int) -> None:
    """Keep Godot's imported data as PCM16 for the runtime tuning filters.

    Godot's default QOA import is unsuitable for code reading decode_s16(). The
    checked-in sidecar also prevents normalization, trimming, or resampling from
    changing the tested levels and loop boundaries. Godot 4.6 can read the loop
    endpoint itself, so it must be the last stored frame rather than the count.
    The resource URI is always
    the final game path, including when building into a temporary output folder.
    """
    source_uri = f"res://assets/audio/kart/motors/{path.name}"
    suffix = hashlib.md5(source_uri.encode("utf-8"), usedforsecurity=False).hexdigest()
    imported_uri = f"res://.godot/imported/{path.name}-{suffix}.sample"
    settings = (
        '[remap]\n\n'
        'importer="wav"\n'
        'type="AudioStreamWAV"\n'
        f'uid="{resource_uid(source_uri)}"\n'
        f'path="{imported_uri}"\n\n'
        '[deps]\n\n'
        f'source_file="{source_uri}"\n'
        f'dest_files=["{imported_uri}"]\n\n'
        '[params]\n\n'
        'force/8_bit=false\n'
        'force/mono=false\n'
        'force/max_rate=false\n'
        'force/max_rate_hz=24000\n'
        'edit/trim=false\n'
        'edit/normalize=false\n'
        f'edit/loop_mode={2 if loop else 1}\n'
        'edit/loop_begin=0\n'
        f'edit/loop_end={max(0, frames - 1)}\n'
        'compress/mode=0\n'
    )
    Path(str(path) + ".import").write_text(settings, encoding="utf-8")


def write_credits(output: Path, manifest: dict) -> None:
    lines = [
        "# LUMO Kart – Motoraufnahmen und Klanggestaltung", "",
        "Alle hier verwendeten Fremdaufnahmen sind auf ihren Quellseiten als CC0 1.0 gekennzeichnet.",
        "Die 24 Fahrzeugstimmen sind eigens abgestimmte Mischungen dieser Aufnahmen. Sie sind keine Behauptung von 24 separat aufgenommenen Fahrzeugen.",
        "",
        "Freesound-Dateien stammen aus den öffentlich bereitgestellten HQ-MP3-Fassungen. Sie sind nicht die verlustfreien Original-WAVs. Die Ziph-Dateien wurden als Original-WAV aus dem veröffentlichten ZIP entnommen.",
        "",
        "Es wurden nur stabile Motorabschnitte verwendet; die übersteuerten Gasstöße der V8- und Suzuki-Aufnahmen und Anlassergeräusche liegen außerhalb der gewählten Segmente. Es gibt keine künstlichen Schaltgeräusche innerhalb der Motorloops. Schaltgeräusche liegen separat vor und werden vom tatsächlichen Schaltzustand ausgelöst.",
        "",
        "## Quellen", "",
        "| Quelle | Urheber | Lizenz | Verwendung |",
        "| --- | --- | --- | --- |",
    ]
    used = {sid for item in manifest["files"].values() for sid in item["source_ids"]}
    for sid in sorted(used):
        source = manifest["sources"][sid]
        lines.append(
            f"| [{sid}]({source['source_url']}) | {source['author']} | "
            f"[CC0 1.0]({source['license_url']}) | {source['description']} |"
        )
    lines += [
        "", "## Reproduzierbarkeit", "",
        "Die Datei manifest.json dokumentiert für jede Quelle die exakte Download-URL und SHA-256-Prüfsumme. Für jede Fahrzeugstimme sind Segment, Mischung, Wiedergaberate, Filter, Zielpegel und Zufallsstartwert festgehalten.",
        "",
        "Mit Python 3, NumPy und SciPy sowie ffmpeg im Suchpfad:", "",
        "```sh", "python tools/art/build_kart_motor_samples.py --cache-dir /tmp/lumo-motor-sources", "```", "",
        "Mit bereits vorhandenem Quellcache zusätzlich --offline verwenden. Der Build bricht bei abweichenden Quellprüfsummen ab. Für bitgenau gleiche Ausgaben müssen auch die dokumentierten Decoder- und NumPy-Versionen übereinstimmen.",
        "",
        "Das Ergebnis besteht aus mono PCM16-WAVs mit 24 kHz. Body und Load sind separat gemischt und können auf Motordrehzahl und Gaslast reagieren. Die Loops haben 100 ms Überlappung, zirkuläre Filterung, keinen Gleichspannungsanteil und Pegelreserve. Die Elektrovarianten sind zusätzlich leiser abgestimmt.",
        "",
        "Die Klangqualität auf echten Lautsprechern, insbesondere dem Zielhandy, muss nach der Integration angehört werden. Messwerte belegen Pegel und Nahtkontinuität; sie ersetzen keine Hörabnahme.",
        "",
    ]
    (output / "CREDITS.md").write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache-dir", type=Path, default=Path("/tmp/lumo-motor-sources"))
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_OUTPUT / "manifest.json")
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()
    if shutil.which("ffmpeg") is None:
        parser.error("ffmpeg is required to decode the checksum-pinned source files")
    manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    if manifest.get("format_version") != 1 or manifest.get("sample_rate") != RATE:
        parser.error("Unsupported motor manifest format or sample rate")
    args.cache_dir.mkdir(parents=True, exist_ok=True)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    used_sources = {
        layer["source_id"]
        for profile in manifest["profiles"].values()
        for layers in profile["layers"].values()
        for layer in layers
    }
    used_sources.update(recipe["source_id"] for recipe in manifest["one_shots"].values())
    archives: dict[str, bytes] = {}
    decoded: dict[str, np.ndarray] = {}
    for sid in sorted(used_sources):
        source = manifest["sources"][sid]
        source_bytes(source, args.cache_dir, archives, args.offline)
        decoded[sid] = decode(args.cache_dir / source["cache_filename"])
    archives.clear()
    prepared: dict[tuple, np.ndarray] = {}
    manifest["files"] = {}
    for sid, profile in manifest["profiles"].items():
        for layer_name in ("body", "load"):
            name = profile[f"{layer_name}_file"]
            result = make_motor(profile, layer_name, decoded, prepared)
            manifest["files"][name] = write_audio(
                args.output_dir / name, result, True,
                [layer["source_id"] for layer in profile["layers"][layer_name]],
            )
        print(f"Built {sid}: {profile['character']}", flush=True)
    for name, recipe in manifest["one_shots"].items():
        result = make_shift(recipe, decoded)
        manifest["files"][name] = write_audio(
            args.output_dir / name, result, False, [recipe["source_id"]],
        )
    manifest["build"] = {
        "pipeline_version": BUILD_VERSION,
        "python": sys.version.split()[0], "numpy": np.__version__, "scipy": scipy.__version__,
        "ffmpeg": subprocess.check_output(["ffmpeg", "-version"], text=True).splitlines()[0],
        "recipe_note": "Each blend is normalized before filtering; all DSP is deterministic. Source MP3s remain lossy after conversion to PCM16.",
    }
    (args.output_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8",
    )
    write_credits(args.output_dir, manifest)
    total = sum((args.output_dir / name).stat().st_size for name in manifest["files"])
    print(f"Built {len(manifest['files'])} files, {total / 1_000_000:.2f} MB; no clipping or seam-gate failures.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
