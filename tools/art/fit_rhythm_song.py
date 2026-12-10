#!/usr/bin/env python3
"""Fit a produced song master onto the fixed beat grid of a rhythm chart.

The rhythm game judges notes on an exact tempo lattice that starts at the
first sample of the track (scripts/creative/rhythm_state.gd). A produced
master only promises a tempo "around" the requested one and starts wherever
it likes. This tool measures the real tempo and beat phase, reports how far
the beats wander over the song, then cuts the three difficulty tracks so that
beat 0 is the first sample and the tempo is exactly the chart tempo.

    python3 tools/art/fit_rhythm_song.py MASTER --song funkelreise [--write]

Without --write it only measures. Nothing is listened to here: the report is
numbers (tempo, phase, drift, loudness), not a judgement of the music.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TRACKS = ROOT / "assets/audio/rhythm"
MANIFEST = TRACKS / "manifest.json"
RATE = 22050
HOP = 256
FINE = 0.002  # seconds per step of the upsampled onset curve


def decode(path: Path) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        check=True,
        capture_output=True,
    ).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def onset_curves(samples: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Spectral-flux onset strength: (all bands, low band), one value per FINE."""
    size = 1024
    window = np.hanning(size)
    count = 1 + (len(samples) - size) // HOP
    index = np.arange(size)[None, :] + HOP * np.arange(count)[:, None]
    spectrum = np.abs(np.fft.rfft(samples[index] * window, axis=1))
    level = np.log1p(40.0 * spectrum)
    rise = np.maximum(0.0, np.diff(level, axis=0))
    frequency = np.fft.rfftfreq(size, 1.0 / RATE)
    full = rise.sum(axis=1)
    low = rise[:, frequency < 180.0].sum(axis=1)
    frame_time = (np.arange(1, count) * HOP + size / 2) / RATE
    fine_time = np.arange(0.0, frame_time[-1], FINE)
    curves = []
    for curve in (full, low):
        curve = curve / (curve.std() + 1e-9)
        fine = np.interp(fine_time, frame_time, curve)
        width = int(0.012 / FINE)
        kernel = np.exp(-0.5 * (np.arange(-3 * width, 3 * width + 1) / width) ** 2)
        curves.append(np.convolve(fine, kernel / kernel.sum(), mode="same"))
    return curves[0], curves[1]


def comb(curve: np.ndarray, period: float, phase: np.ndarray, start: float, end: float) -> np.ndarray:
    """Mean onset strength on the beats of each phase candidate."""
    beats = np.arange(0, int((end - start) / period) - 1)
    at = start + phase[:, None] + beats[None, :] * period
    position = np.clip((at / FINE).astype(int), 0, len(curve) - 1)
    return curve[position].mean(axis=1)


def measure(samples: np.ndarray, target_bpm: float) -> dict:
    full, low = onset_curves(samples)
    curve = full + 1.5 * low
    end = len(curve) * FINE
    best = (-1.0, target_bpm, 0.0)
    for bpm in np.arange(target_bpm * 0.94, target_bpm * 1.06, 0.01):
        period = 60.0 / bpm
        phase = np.arange(0.0, period, 0.004)
        score = comb(curve, period, phase, 0.0, end)
        top = int(score.argmax())
        if score[top] > best[0]:
            best = (float(score[top]), float(bpm), float(phase[top]))
    strength, bpm, phase = best
    period = 60.0 / bpm
    # Local phase per window of eight beats: how far do the beats wander?
    wander = []
    shift = np.arange(-0.09, 0.0901, 0.002)
    for first in np.arange(phase, end - 9 * period, 4 * period):
        local = [
            curve[np.clip(((first + s + np.arange(8) * period) / FINE).astype(int), 0, len(curve) - 1)].mean()
            for s in shift
        ]
        if max(local) > 0.6 * strength:
            wander.append((float(first), float(shift[int(np.argmax(local))])))
    drift = np.array([w[1] for w in wander]) if wander else np.zeros(1)
    # Bar phase: claps and snares (everything but the low band) sit on 2 and 4.
    high = full - low
    beat_times = np.arange(phase, end - period, period)
    energy = high[np.clip((beat_times / FINE).astype(int), 0, len(high) - 1)]
    backbeat = [float(energy[(k + 1) % 4 :: 4].mean() + energy[(k + 3) % 4 :: 4].mean()) for k in range(4)]
    downbeat = int(np.argmax(backbeat))
    if downbeat in (2, 3) and backbeat[downbeat - 2] > 0.97 * backbeat[downbeat]:
        downbeat -= 2
    return {
        "bpm": round(bpm, 3),
        "phase": round(phase, 4),
        "strength": round(strength, 3),
        "mean_level": round(float(curve.mean()), 3),
        "windows": len(wander),
        "drift_max_ms": round(float(np.abs(drift).max()) * 1000, 1),
        "drift_rms_ms": round(float(np.sqrt((drift**2).mean())) * 1000, 1),
        "drift_trend_ms": round(float(drift[-3:].mean() - drift[:3].mean()) * 1000, 1) if len(drift) >= 6 else 0.0,
        "first_downbeat": round(phase + downbeat * period, 4),
        "backbeat": [round(b, 2) for b in backbeat],
        "length": round(len(samples) / RATE, 3),
    }


def loudness(path: Path) -> tuple[float, float]:
    log = subprocess.run(
        ["ffmpeg", "-hide_banner", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
    ).stderr
    summary = log[log.rfind("Summary:") :]
    lufs = float(re.search(r"I:\s+(-?[\d.]+) LUFS", summary).group(1))
    peak = float(re.search(r"Peak:\s+(-?[\d.]+) dBFS", summary).group(1))
    return lufs, peak


def write_tracks(master: Path, song: str, found: dict, credit: str) -> None:
    manifest = json.loads(MANIFEST.read_text())
    for difficulty in range(3):
        name = f"{song}_{difficulty}"
        entry = manifest["tracks"][name]
        target = float(entry["bpm"])
        tempo = target / found["bpm"]
        duration = float(entry["duration"])
        length = duration + 0.9
        chain = [
            f"atrim=start={found['first_downbeat']:.4f}",
            "asetpts=PTS-STARTPTS",
            f"atempo={tempo:.6f}",
            f"atrim=end={length:.4f}",
            "loudnorm=I=-15:TP=-1.5:LRA=11",
            f"afade=t=out:st={duration - 0.3:.4f}:d=1.2",
            "afade=t=in:d=0.004",
        ]
        target_file = TRACKS / f"{name}.ogg"
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", str(master), "-af", ",".join(chain), "-ar", "44100",
             "-ac", "2", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", str(target_file)],
            check=True,
        )
        lufs, peak = loudness(target_file)
        data = target_file.read_bytes()
        entry.update(
            {
                "lufs": round(lufs, 1),
                "true_peak_dbfs": round(peak, 1),
                "bytes": len(data),
                "sha256": hashlib.sha256(data).hexdigest(),
                "source": credit,
                "measured_bpm": found["bpm"],
                "beat_drift_max_ms": found["drift_max_ms"],
            }
        )
        print(f"  {name}: {len(data)} bytes, {lufs:.1f} LUFS, peak {peak:.1f} dBFS")
    manifest["generator"] = "tools/art/fit_rhythm_song.py"
    manifest["note"] = (
        "Eigene Lieder mit eigenem Text, als Master erzeugt und mit diesem Werkzeug aufs Taktraster "
        "der Notenbilder gelegt. Nicht abgehört; Tempo, Taktlage und Lautheit sind gemessen."
    )
    MANIFEST.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("master", type=Path)
    parser.add_argument("--song", required=True)
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--credit", default="Master: Musikgenerator, eigener Text")
    parser.add_argument("--max-drift-ms", type=float, default=45.0)
    arguments = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text())
    entry = manifest["tracks"][f"{arguments.song}_0"]
    found = measure(decode(arguments.master), float(entry["bpm"]))
    print(json.dumps(found, indent=1))
    stretched = (found["length"] - found["first_downbeat"]) * found["bpm"] / float(entry["bpm"])
    problems = []
    if found["strength"] < 1.35 * max(found["mean_level"], 0.2):
        problems.append("beat grid is weak: tempo fit not trustworthy")
    if found["drift_max_ms"] > arguments.max_drift_ms:
        problems.append(f"beats wander up to {found['drift_max_ms']} ms")
    if stretched < float(entry["duration"]) + 0.9:
        problems.append(f"master too short: {stretched:.1f} s for a {entry['duration']} s round")
    for problem in problems:
        print("PROBLEM:", problem)
    if problems:
        return 1
    if arguments.write:
        write_tracks(arguments.master, arguments.song, found, arguments.credit)
    return 0


if __name__ == "__main__":
    sys.exit(main())
