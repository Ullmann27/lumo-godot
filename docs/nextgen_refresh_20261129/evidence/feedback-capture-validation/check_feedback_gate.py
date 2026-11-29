#!/usr/bin/env python3
"""Synthetic negative tests of the raster gate; these are not Godot captures."""
from pathlib import Path
import argparse
import copy
import hashlib
import importlib.util
import json
import os
from PIL import Image, ImageDraw

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--repo", type=Path, required=True)
parser.add_argument("--output-dir", type=Path, required=True)
args = parser.parse_args()
REPO = args.repo.resolve()
spec = importlib.util.spec_from_file_location("gate", REPO / "tools/art/verify_meshy_feedback_rasters.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
proof = args.output_dir.resolve()
capture = proof / "captures"
capture.mkdir(parents=True, exist_ok=True)
pin = "0" * 40
images = {}
for state, red in (("off", 40), ("on", 220)):
    frame = Image.new("RGB", (1280, 960), (15, 20, 25))
    ImageDraw.Draw(frame).rectangle((550, 500, 650, 520), fill=(red, 25, 20))
    path = proof / (state + "-synthetic.png")
    frame.save(path)
    images[state] = path
views = ("side", "rear_three_quarter")
report = {"schema_version": 3, "result": "PASS", "product_source_commit": pin,
          "renderer": "gl_compatibility", "display_server": "synthetic_gate_fixture",
          "viewport": [1280, 960], "designs": [], "feedback_captures": [],
          "feedback_capture_count": 168, "background_frames": [{"camera": {"view": view}} for view in views]}
for design in range(14):
    name = f"fixture_{design:02d}"
    sources = [f"synthetic_{name}_lod{level}" for level in range(3)]
    report["designs"].append({"design_id": name, "name": name, "meshy_source": sources[0],
                              "meshy_lod_sources": sources, "pose_sha256": "fixture-pose", "mechanics_sha256": "fixture-mechanics"})
    for level in range(3):
        for view in views:
            for state in ("off", "on"):
                filename = f"{name}_{level}_{view}_{state}.png"
                target = capture / filename
                if target.exists():
                    target.unlink()
                os.link(images[state], target)
                raw = target.read_bytes()
                mounts = [{"material": material, "vertex_count": 6, "skin_offset_m": 0.002}
                          for material in ("RearBrakeLens", "InsetCyanLens")]
                report["feedback_captures"].append({"design_id": name, "lod": level, "state": state,
                    "camera": {"view": view}, "file": filename, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest(),
                    "pose_sha256": "fixture-pose", "mechanics_sha256": "fixture-mechanics",
                    "lod_selection_distance_m": [0.0, 17.0, 37.0][level], "exterior": {"source": sources[level]},
                    "feedback": {"braking": float(state == "on"), "emission_enabled": True,
                                 "emission_energy": 2.6 if state == "on" else 0.35,
                                 "unmounted": [], "mounts": mounts, "brake_regions_px": [[550, 500, 650, 520]],
                                 "brake_triangles_px": [[550, 500, 570, 500, 550, 520], [570, 500, 570, 520, 550, 520],
                                                        [630, 500, 650, 500, 630, 520], [650, 500, 650, 520, 630, 520]]}})
manifest = capture / "fleet-capture.json"

def write(data):
    manifest.write_text(json.dumps(data))

write(report)
positive = gate.verify(proof, pin)
assert positive["rear_visibility_pairs"] == 42
print("SYNTHETIC POSITIVE: 42 rear pixel-response pairs accepted; not product evidence")
reference = next(entry for entry in report["feedback_captures"] if entry["state"] == "on" and entry["camera"]["view"] == "rear_three_quarter")
target = capture / reference["file"]
original = target.read_bytes()
for case in ("identical_pixels", "caption_only", "outside_brake_roi", "inside_box_between_lamps", "red_dimming_only", "wrong_hash", "geometry_changed", "missing_capture"):
    data = copy.deepcopy(report)
    entry = next(item for item in data["feedback_captures"] if item["file"] == reference["file"])
    target.unlink()
    target.write_bytes(original)
    if case in {"identical_pixels", "caption_only", "outside_brake_roi", "inside_box_between_lamps", "red_dimming_only"}:
        with Image.open(images["off"]) as source:
            frame = source.copy()
        draw = ImageDraw.Draw(frame)
        if case == "caption_only":
            draw.rectangle((0, 0, 1279, 109), fill=(255, 30, 20))
        elif case == "outside_brake_roi":
            draw.rectangle((100, 500, 200, 520), fill=(255, 30, 20))
        elif case == "inside_box_between_lamps":
            draw.rectangle((590, 500, 610, 520), fill=(255, 30, 20))
        elif case == "red_dimming_only":
            draw.rectangle((550, 500, 650, 520), fill=(0, 25, 20))
        frame.save(target)
        raw = target.read_bytes()
        entry.update(bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest())
    elif case == "wrong_hash":
        entry["sha256"] = "0" * 64
    elif case == "geometry_changed":
        entry["exterior"]["changed_transform"] = True
    else:
        data["feedback_captures"].remove(entry)
    write(data)
    try:
        gate.verify(proof, pin)
    except ValueError as error:
        print(f"SYNTHETIC NEGATIVE PASS: {case}: {error}")
    else:
        raise AssertionError("Gate falsely accepted " + case)
target.unlink()
target.write_bytes(original)
write(report)
print("SYNTHETIC GATE TEST PASS: one positive coverage fixture and eight distinct rejection cases")
