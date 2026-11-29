"""Offline checks of the packaged motor recordings and their provenance.

Run from the repository root:
    python -m unittest discover -s tools/tests -p test_kart_motor_samples.py -v

Only the committed WAVs, manifest and real fleet are read. No network access or
audio libraries are required. Numeric waveform distinction does not certify
subjective timbre quality; the runtime test separately exercises Godot's mixer.
"""

from __future__ import annotations

from array import array
import hashlib
import json
import math
from pathlib import Path
import re
import sys
import unittest
from urllib.parse import urlparse
import wave


ROOT = Path(__file__).resolve().parents[2]
MOTORS = ROOT / "assets/audio/kart/motors"
FLEET = ROOT / "scripts/games/kart_fleet.gd"


def read_pcm(path: Path) -> tuple[int, int, int, array]:
    with wave.open(str(path), "rb") as reader:
        channels = reader.getnchannels()
        width = reader.getsampwidth()
        rate = reader.getframerate()
        raw = reader.readframes(reader.getnframes())
    samples = array("h", raw)
    if sys.byteorder != "little":
        samples.byteswap()
    return channels, width, rate, samples


def rms(values: list[float] | array) -> float:
    return math.sqrt(sum(float(value) ** 2 for value in values) / max(1, len(values)))


class KartMotorSamplesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        fleet_source = FLEET.read_text(encoding="utf-8")
        fleet_build = fleet_source.split("static func _build()", 1)[1].split(
            "static func ids()", 1
        )[0]
        cls.fleet_ids = re.findall(r'"id"\s*:\s*"([a-z0-9_]+)"', fleet_build)
        cls.manifest = json.loads((MOTORS / "manifest.json").read_text(encoding="utf-8"))
        cls.profiles = cls.manifest["profiles"]
        cls.sources = cls.manifest["sources"]
        cls.files = cls.manifest["files"]
        cls.decoded = {name: read_pcm(MOTORS / name) for name in cls.files}

    def test_every_selectable_kart_has_two_packaged_layers(self) -> None:
        self.assertEqual(len(self.fleet_ids), 24)
        self.assertEqual(len(set(self.fleet_ids)), len(self.fleet_ids))
        self.assertEqual(set(self.profiles), set(self.fleet_ids))
        expected = {"gear_up.wav", "gear_down.wav"}
        for kart_id in self.fleet_ids:
            with self.subTest(kart=kart_id):
                profile = self.profiles[kart_id]
                self.assertTrue(profile["character"].strip())
                for layer in ("body", "load"):
                    name = f"{kart_id}_{layer}.wav"
                    self.assertEqual(profile[f"{layer}_file"], name)
                    expected.add(name)
                    self.assertTrue(self.files[name]["loop"])
        self.assertEqual(set(self.files), expected)
        self.assertEqual({path.name for path in MOTORS.glob("*.wav")}, expected)
        self.assertFalse(self.files["gear_up.wav"]["loop"])
        self.assertFalse(self.files["gear_down.wav"]["loop"])

    def test_import_contract_preserves_pcm_and_stable_unique_uids(self) -> None:
        uids = set()
        alphabet = "abcdefghijklmnopqrstuvwxy012345678"
        for name, metadata in self.files.items():
            with self.subTest(file=name):
                text = (MOTORS / (name + ".import")).read_text(encoding="utf-8")
                values = dict(re.findall(r'^([^=\n]+)=(.*)$', text, flags=re.MULTILINE))
                self.assertEqual(values['importer'], '"wav"')
                self.assertEqual(values['type'], '"AudioStreamWAV"')
                self.assertEqual(values['compress/mode'], '0')
                for key in ('force/8_bit', 'force/max_rate', 'edit/trim', 'edit/normalize'):
                    self.assertEqual(values[key], 'false', key)
                self.assertEqual(values['edit/loop_mode'], '2' if metadata['loop'] else '1')
                self.assertEqual(int(values['edit/loop_end']), len(self.decoded[name][3]) - 1)
                uid = values['uid'].strip('"')
                self.assertRegex(uid, r'^uid://[a-y0-8]{1,13}$')
                self.assertNotIn(uid, uids)
                uids.add(uid)
                number = 0
                for character in uid.removeprefix('uid://'):
                    number = number * len(alphabet) + alphabet.index(character)
                self.assertLessEqual(number, 0x7FFFFFFFFFFFFFFF)
        self.assertEqual(len(uids), 50)

    def test_sources_have_concrete_free_licenses_and_byte_identity(self) -> None:
        self.assertGreaterEqual(len(self.sources), 5)
        for source_id, source in self.sources.items():
            with self.subTest(source=source_id):
                self.assertEqual(source["license"], "CC0-1.0")
                for field in ("author", "description", "cache_filename", "download_kind"):
                    self.assertIsInstance(source[field], str)
                    self.assertTrue(source[field].strip(), field)
                for field in ("license_url", "source_url", "download_url"):
                    location = urlparse(source[field])
                    self.assertEqual(location.scheme, "https", field)
                    self.assertTrue(location.netloc, field)
                self.assertRegex(source["source_sha256"], r"^[0-9a-f]{64}$")
        for name, metadata in self.files.items():
            with self.subTest(file=name):
                self.assertTrue(metadata["source_ids"])
                self.assertTrue(set(metadata["source_ids"]).issubset(self.sources))
        for kart_id, profile in self.profiles.items():
            with self.subTest(kart=kart_id):
                self.assertTrue(profile["processing"])
                for layer in ("body", "load"):
                    self.assertTrue(profile["layers"][layer])
                    for source_layer in profile["layers"][layer]:
                        self.assertIn(source_layer["source_id"], self.sources)
                        self.assertGreaterEqual(source_layer["start_seconds"], 0)
                        self.assertGreater(source_layer["duration_seconds"], 0)
                        self.assertGreater(source_layer["playback_rate"], 0)
                        self.assertGreater(source_layer["gain"], 0)

    def test_manifest_matches_the_delivered_wav_bytes(self) -> None:
        self.assertEqual(self.manifest["format_version"], 1)
        self.assertEqual(self.manifest["channels"], 1)
        self.assertEqual(self.manifest["bit_depth"], 16)
        for name, metadata in self.files.items():
            with self.subTest(file=name):
                channels, width, rate, samples = self.decoded[name]
                self.assertEqual(channels, 1)
                self.assertEqual(width, 2)
                self.assertIn(rate, (24000, 32000))
                self.assertEqual(rate, self.manifest["sample_rate"])
                self.assertEqual(metadata["frames"], len(samples))
                self.assertAlmostEqual(
                    metadata["duration_seconds"], len(samples) / rate, places=5
                )
                self.assertEqual(
                    metadata["sha256"], hashlib.sha256((MOTORS / name).read_bytes()).hexdigest()
                )
                normalized = [value / 32768.0 for value in samples]
                measured_rms = rms(normalized)
                measured_peak = max(abs(value) for value in normalized)
                self.assertGreater(measured_rms, 0)
                self.assertAlmostEqual(
                    metadata["rms_dbfs"], 20 * math.log10(measured_rms), delta=0.02
                )
                self.assertAlmostEqual(
                    metadata["peak_dbfs"], 20 * math.log10(measured_peak), delta=0.02
                )
                self.assertAlmostEqual(
                    metadata["dc_offset"], sum(normalized) / len(normalized), delta=0.00005
                )

    def test_loop_quality_and_headroom(self) -> None:
        for name, metadata in self.files.items():
            with self.subTest(file=name):
                _, _, rate, integers = self.decoded[name]
                values = [value / 32768.0 for value in integers]
                duration = len(values) / rate
                peak = max(abs(value) for value in values)
                level = rms(values)
                self.assertLessEqual(peak, 0.90, "retain headroom before the game mix")
                self.assertLess(abs(sum(values) / len(values)), 0.005, "avoid DC offset")
                if not metadata["loop"]:
                    self.assertGreater(duration, 0.025)
                    self.assertLess(duration, 1.50, "a shift cue must not become a long loop")
                    self.assertGreater(level, 0.002)
                    continue
                self.assertGreaterEqual(duration, 1.20)
                self.assertLessEqual(duration, 6.0)
                self.assertGreaterEqual(level, 0.025, "no silent or near-empty engine bed")
                self.assertLessEqual(level, 0.30, "engine bed leaves mixing headroom")
                differences = [
                    values[index] - values[index - 1] for index in range(1, len(values))
                ]
                seam = abs(values[0] - values[-1])
                self.assertLessEqual(
                    seam,
                    max(0.02, 1.5 * rms(differences)),
                    "the wrap must not introduce an isolated click",
                )
                window = max(1, round(rate * 0.15))
                for start in range(0, len(values) - window + 1, window):
                    self.assertGreaterEqual(
                        rms(values[start : start + window]),
                        level * 0.15,
                        "a sustained motor loop must not contain repeated silence",
                    )

    def test_profiles_are_not_the_same_pcm_with_only_a_new_gain(self) -> None:
        hashes: dict[str, str] = {}
        normalized: dict[str, list[float]] = {}
        for kart_id in self.fleet_ids:
            body = self.decoded[f"{kart_id}_body.wav"][3]
            load = self.decoded[f"{kart_id}_load.wav"][3]
            body_bytes = body.tobytes()
            digest = hashlib.sha256(body_bytes).hexdigest()
            self.assertNotIn(digest, hashes, f"{kart_id} duplicates {hashes.get(digest)}")
            hashes[digest] = kart_id
            self.assertNotEqual(body_bytes, load.tobytes(), f"{kart_id} has identical layers")
            # Deterministic waveform comparison catches copying the same bed at
            # another amplitude. It intentionally makes no perceptual claim.
            stride = max(1, len(body) // 2048)
            points = [float(value) for value in body[::stride][:2048]]
            magnitude = rms(points)
            self.assertGreater(magnitude, 0)
            normalized[kart_id] = [value / magnitude for value in points]
        for index, first in enumerate(self.fleet_ids):
            for second in self.fleet_ids[index + 1 :]:
                first_points = normalized[first]
                second_points = normalized[second]
                if len(first_points) != len(second_points):
                    continue
                correlation = sum(
                    left * right for left, right in zip(first_points, second_points)
                ) / len(first_points)
                self.assertLess(
                    abs(correlation), 0.99999, f"{first}/{second}: gain-only PCM duplicate"
                )

    def test_sample_bank_has_a_bounded_mobile_footprint(self) -> None:
        size = sum((MOTORS / name).stat().st_size for name in self.files)
        self.assertLessEqual(size, 12 * 1024 * 1024)


if __name__ == "__main__":
    unittest.main(verbosity=2)
