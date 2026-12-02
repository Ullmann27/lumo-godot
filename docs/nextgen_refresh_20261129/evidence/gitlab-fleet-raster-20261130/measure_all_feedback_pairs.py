#!/usr/bin/env python3
"""Diagnose every unchanged Medium raster pair; this never reports product QA PASS."""
import hashlib
import importlib.util
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageStat


def main() -> None:
    base = Path(__file__).resolve().parents[1]
    script = base / "tools/art/verify_meshy_feedback_rasters.py"
    spec = importlib.util.spec_from_file_location("raster_contract", script)
    verifier = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(verifier)
    directory = base / "actual-proof/captures"
    capture_path = directory / "fleet-capture.json"
    raw = capture_path.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == "1d5e019b9438949955aecca97a715fed5517bef381b1f00b660132da38913789"
    capture = json.loads(raw)
    designs = {entry["design_id"]: entry for entry in capture["designs"] if entry["meshy_source"]}
    expected = {name: verifier.authored_feedback_materials(base / "source", design, capture["source_files"])
                for name, design in designs.items()}
    pairs = {}
    for entry in capture["feedback_captures"]:
        key = (entry["design_id"], entry["lod"], entry["camera"]["view"])
        verifier.require_mounted_materials(entry["feedback"]["mounts"], expected[key[0]], key[0], key[1])
        assert entry["state"] not in pairs.setdefault(key, {})
        pairs[key][entry["state"]] = entry
    assert len(pairs) == 84
    measurements = []
    for (design, level, view), pair in sorted(pairs.items()):
        before_entry, after_entry = pair["off"], pair["on"]
        assert before_entry["feedback"]["mounts"] == after_entry["feedback"]["mounts"]
        triangles = before_entry["feedback"]["brake_triangles_px"]
        assert triangles == after_entry["feedback"]["brake_triangles_px"]
        before = verifier.read_image(directory, before_entry)
        after = verifier.read_image(directory, after_entry)
        mask = Image.new("L", before.size, 0)
        draw = ImageDraw.Draw(mask)
        for triangle in triangles:
            draw.polygon([(triangle[index], triangle[index + 1]) for index in (0, 2, 4)], fill=255)
        draw.rectangle((0, 0, 1279, 109), fill=0)
        assert mask.getbbox() is not None
        bands = ImageChops.difference(after, before).split()
        difference = ImageChops.lighter(ImageChops.lighter(bands[0], bands[1]), bands[2])
        changed_mask = ImageChops.multiply(difference.point(lambda value: 255 if value >= 8 else 0), mask)
        red_increase = ImageChops.subtract(after.getchannel("R"), before.getchannel("R"))
        red_mask = ImageChops.multiply(red_increase.point(lambda value: 255 if value >= 8 else 0), mask)
        changed = changed_mask.histogram()[255]
        brighter = red_mask.histogram()[255]
        absolute_channels = [ImageChops.multiply(channel.point(lambda value: 255 if value >= 8 else 0), mask).histogram()[255]
                             for channel in bands]
        saturated_before = ImageChops.multiply(before.getchannel("R").point(lambda value: 255 if value >= 248 else 0), mask).histogram()[255]
        saturated_after = ImageChops.multiply(after.getchannel("R").point(lambda value: 255 if value >= 248 else 0), mask).histogram()[255]
        measurements.append({"design_id": design, "lod": level, "view": view,
                             "off_file": before_entry["file"], "on_file": after_entry["file"],
                             "off_sha256": before_entry["sha256"], "on_sha256": after_entry["sha256"],
                             "changed_pixels": changed, "brighter_red_pixels": brighter,
                             "absolute_changed_rgb_pixels": absolute_channels,
                             "mask_pixels": mask.histogram()[255], "mask_bbox": mask.getbbox(),
                             "before_red_at_least_248": saturated_before, "after_red_at_least_248": saturated_after,
                             "before_rgb_mean": ImageStat.Stat(before, mask).mean,
                             "after_rgb_mean": ImageStat.Stat(after, mask).mean,
                             "rear_gate_applies": view == "rear_three_quarter",
                             "unchanged_rear_gate_met": changed >= 16 and brighter >= 8 if view == "rear_three_quarter" else None})
    failures = [item for item in measurements if item["rear_gate_applies"] and not item["unchanged_rear_gate_met"]]
    result = {"scope": "Diagnostic measurements of all original paired rasters using the unchanged threshold and projected-triangle mask; never a product QA pass",
              "product_source_commit": capture["product_source_commit"],
              "capture_report_sha256": hashlib.sha256(raw).hexdigest(),
              "validator_sha256": hashlib.sha256(script.read_bytes()).hexdigest(),
              "input_image_hashes_verified": 168, "pairs": len(measurements), "rear_pairs": 42,
              "rear_gate_failures": len(failures), "failures": failures, "measurements": measurements}
    output = base / "evidence/all-feedback-pair-measurements.json"
    output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"rear_gate_failures": len(failures), "failures": failures}, indent=2))


if __name__ == "__main__":
    main()
