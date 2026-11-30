#!/usr/bin/env python3
"""Verify real rear brake visibility in source-bound, frozen Godot image pairs."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def read_image(directory: Path, entry: dict) -> Image.Image:
    name = entry["file"]
    require(isinstance(name, str) and Path(name).name == name, "Unsafe image filename")
    path = directory / name
    require(path.stat().st_size == entry["bytes"], f"Image size changed: {name}")
    require(hashlib.sha256(path.read_bytes()).hexdigest() == entry["sha256"],
            f"Image hash changed: {name}")
    with Image.open(path) as source:
        require(source.format == "PNG" and source.size == (1280, 960), f"Invalid raster: {name}")
        return source.convert("RGB")


def verify(proof: Path, source_sha: str) -> dict:
    directory = proof / "captures"
    report = json.loads((directory / "fleet-capture.json").read_text())
    require(report["schema_version"] == 3 and report["result"] == "PASS", "Incomplete renderer report")
    require(report["product_source_commit"] == source_sha, "Wrong product revision")
    require(report["renderer"] == "gl_compatibility" and report["display_server"] != "headless",
            "A real renderer is required")
    require(report["viewport"] == [1280, 960], "Unexpected viewport")
    designs = {entry["design_id"]: entry for entry in report["designs"] if entry["meshy_source"]}
    require(len(designs) == 14, "Expected the 14 original Meshy families")
    records = report["feedback_captures"]
    require(len(records) == report["feedback_capture_count"] == 168, "Incomplete feedback coverage")
    views = {"side", "rear_three_quarter"}
    expected = {(design, level, view) for design in designs for level in range(3) for view in views}
    pairs: dict[tuple, dict] = {}
    names: set[str] = set()
    cameras = {entry["camera"]["view"]: entry["camera"] for entry in report["background_frames"]}
    for entry in records:
        design_id, level = entry["design_id"], entry["lod"]
        view, state = entry["camera"]["view"], entry["state"]
        key = (design_id, level, view)
        require(key in expected and state in {"off", "on"}, "Unexpected feedback combination")
        pair = pairs.setdefault(key, {})
        require(state not in pair, f"Duplicate feedback state: {key} {state}")
        require(entry["file"] not in names, "Duplicate feedback filename")
        names.add(entry["file"])
        require(entry["camera"] == cameras[view], "Feedback camera differs from empty-stage reference")
        design = designs[design_id]
        require(entry["pose_sha256"] == design["pose_sha256"], "Feedback changed the driver pose")
        require(entry["mechanics_sha256"] == design["mechanics_sha256"], "Feedback moved mechanical anchors")
        require(entry["lod_selection_distance_m"] == [0.0, 17.0, 37.0][level], "Incorrect LOD selection")
        require(entry["exterior"]["source"] == design["meshy_lod_sources"][level], "Wrong exterior family")
        feedback = entry["feedback"]
        amount = 1.0 if state == "on" else 0.0
        require(feedback["braking"] == amount and feedback["emission_enabled"], "Wrong production brake state")
        require(abs(feedback["emission_energy"] - (0.35 + amount * 2.25)) < 0.00001,
                "Production brake emission was not applied")
        require(feedback["unmounted"] == [] and len(feedback["mounts"]) > 0, "Unmounted feedback surface")
        materials = {mount["material"] for mount in feedback["mounts"]}
        require({"RearBrakeLens", "InsetCyanLens"}.issubset(materials), "Missing brake or neon mount")
        for mount in feedback["mounts"]:
            require(mount["vertex_count"] >= 3 and abs(mount["skin_offset_m"] - 0.002) < 0.000001,
                    "Missing mounted geometry or unexpected surface offset")
        pair[state] = entry
    require(set(pairs) == expected and all(set(pair) == {"off", "on"} for pair in pairs.values()),
            "Missing rear/side brake pair")
    measured = []
    for (design_id, level, view), pair in sorted(pairs.items()):
        off, on = pair["off"], pair["on"]
        require(off["exterior"] == on["exterior"], "Brake state changed the vehicle geometry")
        require(off["feedback"]["mounts"] == on["feedback"]["mounts"], "Brake state moved the lights")
        regions = off["feedback"]["brake_regions_px"]
        require(regions == on["feedback"]["brake_regions_px"] and len(regions) > 0,
                "Projected production brake regions changed")
        triangles = off["feedback"]["brake_triangles_px"]
        require(triangles == on["feedback"]["brake_triangles_px"] and len(triangles) > 0,
                "Projected production brake triangles changed")
        before, after = read_image(directory, off), read_image(directory, on)
        mask = Image.new("L", before.size, 0)
        draw = ImageDraw.Draw(mask)
        clipped = []
        for region in regions:
            require(len(region) == 4 and all(math.isfinite(value) for value in region), "Invalid projected region")
            x0, y0, x1, y1 = region
            require(x0 <= x1 and y0 <= y1, "Inverted projected region")
            bounds = (max(0, math.floor(x0) - 2), max(110, math.floor(y0) - 2),
                      min(1279, math.ceil(x1) + 2), min(959, math.ceil(y1) + 2))
            if bounds[0] <= bounds[2] and bounds[1] <= bounds[3]:
                clipped.append(list(bounds))
        for triangle in triangles:
            require(len(triangle) == 6 and all(math.isfinite(value) for value in triangle),
                    "Invalid projected brake triangle")
            points = [(triangle[offset], triangle[offset + 1]) for offset in (0, 2, 4)]
            draw.polygon(points, fill=255)
        # A union of real surface triangles keeps gaps between separate lamps excluded.
        draw.rectangle((0, 0, 1279, 109), fill=0)
        require(mask.getbbox() is not None, "Production brake surfaces project outside the image")
        bands = ImageChops.difference(after, before).split()
        difference = ImageChops.lighter(ImageChops.lighter(bands[0], bands[1]), bands[2])
        changed_mask = ImageChops.multiply(difference.point(lambda value: 255 if value >= 8 else 0), mask)
        red_increase = ImageChops.subtract(after.getchannel("R"), before.getchannel("R"))
        red_mask = ImageChops.multiply(red_increase.point(lambda value: 255 if value >= 8 else 0), mask)
        changed, brighter = changed_mask.histogram()[255], red_mask.histogram()[255]
        if view == "rear_three_quarter":
            require(changed >= 16 and brighter >= 8,
                    f"No visible rear brake response: {design_id} LOD{level}, changed={changed}, brighter_red={brighter}")
        measured.append({"design_id": design_id, "lod": level, "view": view,
                         "off_file": off["file"], "on_file": on["file"], "projected_regions_px": clipped,
                         "projected_brake_triangles": len(triangles),
                         "changed_pixels_in_brake_regions": changed, "brighter_red_pixels": brighter,
                         "rear_visibility_gate": view == "rear_three_quarter"})
    overview = proof / "overview"
    overview.mkdir(exist_ok=True)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    for level in range(3):
        for view in sorted(views):
            sheet = Image.new("RGB", (1920, 1340), "#0c1d36")
            draw = ImageDraw.Draw(sheet)
            for index, design_id in enumerate(designs):
                x, y = (index % 3) * 640, (index // 3) * 268
                for state, shift in (("off", 0), ("on", 320)):
                    entry = pairs[(design_id, level, view)][state]
                    with Image.open(directory / entry["file"]) as source:
                        tile = source.convert("RGB").resize((320, 240), Image.Resampling.LANCZOS)
                    sheet.paste(tile, (x + shift, y))
                    draw.text((x + shift + 8, y + 241), designs[design_id]["name"] + " | " + state,
                              font=font, fill="white")
            sheet.save(overview / f"feedback_lod{level}_{view}_pairs.jpg", quality=92)
    return {"result": "PASS", "product_source_commit": source_sha,
            "feedback_rasters": 168, "pairs": 84, "rear_visibility_pairs": 42,
            "scope": "Actual rendered red response inside the union of projected rear brake triangles, including indexed surfaces; side pairs and attachment quality require image review. No hardware or FPS claim.",
            "measurements": measured}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--proof-dir", required=True, type=Path)
    parser.add_argument("--source-sha", required=True)
    args = parser.parse_args()
    output = args.proof_dir / "feedback-validation.json"
    try:
        result = verify(args.proof_dir, args.source_sha)
    except Exception as error:
        output.write_text(json.dumps({"result": "FAIL", "product_source_commit": args.source_sha,
                                      "error": str(error)}, indent=2) + "\n")
        raise
    output.write_text(json.dumps(result, indent=2) + "\n")
    print("[MeshyFeedbackRaster] PASS images=168 pairs=84 rear_visible=42")


if __name__ == "__main__":
    main()
