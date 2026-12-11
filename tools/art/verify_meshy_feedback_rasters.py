#!/usr/bin/env python3
"""Verify real rear brake visibility in source-bound, frozen Godot image pairs."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import struct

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


def authored_feedback_materials(source_root: Path, design: dict, source_files: dict,
                                level: int = 0) -> set[str]:
    """Read exact authored slots: LOD0 for prepared meshes, actual LOD otherwise."""
    require(type(level) is int and level in range(3), "Invalid authored source LOD")
    design_id = design["design_id"]
    require(isinstance(design_id, str) and re.fullmatch(r"[a-z0-9_]+", design_id) is not None,
            "Invalid source design ID")
    relative = f"assets/kart/production/fleet/{design_id}.glb"
    resource_path = "res://" + relative
    require(design["shell_source"] == resource_path, "Incorrect authored shell source")
    expected = source_files[resource_path]
    raw = (source_root / relative).read_bytes()
    require(len(raw) == expected["bytes"] and hashlib.sha256(raw).hexdigest() == expected["sha256"],
            f"Authored shell source changed: {design_id}")
    require(len(raw) >= 20, "Truncated authored GLB")
    magic, version, length, json_length, json_kind = struct.unpack_from("<5I", raw)
    require(magic == 0x46546C67 and version == 2 and length == len(raw)
            and json_kind == 0x4E4F534A and json_length % 4 == 0
            and 0 < json_length <= len(raw) - 20, "Invalid authored GLB header")
    gltf = json.loads(raw[20:20 + json_length])
    nodes = [node for node in gltf["nodes"] if node.get("name") == f"LOD{level}"]
    require(len(nodes) == 1, f"Missing or ambiguous authored LOD{level}: {design_id}")
    mesh_index = nodes[0].get("mesh")
    require(type(mesh_index) is int and 0 <= mesh_index < len(gltf["meshes"]),
            "Invalid authored source mesh")
    materials = gltf["materials"]
    used = set()
    for primitive in gltf["meshes"][mesh_index]["primitives"]:
        material_index = primitive.get("material")
        require(type(material_index) is int and 0 <= material_index < len(materials),
                "Invalid authored source material slot")
        used.add(materials[material_index]["name"])
    feedback = used & {"RearBrakeLens", "InsetCyanLens"}
    require("RearBrakeLens" in feedback, f"Original authored shell has no brake material: {design_id}")
    return feedback


def require_mounted_materials(mounts: list[dict], expected: set[str], design_id: str, level: int) -> None:
    materials = {mount["material"] for mount in mounts}
    require(materials == expected,
            f"Mounted materials differ from authored LOD0: {design_id} LOD{level}, "
            f"expected={sorted(expected)}, actual={sorted(materials)}")


def fleet_designs(report: dict) -> dict[str, dict]:
    entries = report["designs"]
    require(len(entries) == 24, "Expected all 24 production designs")
    designs = {entry["design_id"]: entry for entry in entries}
    require(len(designs) == 24, "Duplicate production design")
    require(sum(bool(entry["meshy_source"]) for entry in entries) == 14,
            "Expected 14 prepared Meshy and 10 authored families")
    return designs


def require_feedback_binding(feedback: dict, expected: set[str], design: dict, level: int) -> None:
    design_id = design["design_id"]
    prepared = bool(design["meshy_source"])
    require(feedback["binding_kind"] == ("prepared_meshy" if prepared else "authored_surface"),
            "Feedback carrier does not match the production family")
    require(type(feedback["source_lod"]) is int and feedback["source_lod"] == (0 if prepared else level),
            "Wrong authored feedback source LOD")
    require(feedback["materials"] == sorted(expected), "Actual feedback materials differ from authored source")
    require(feedback["unmounted"] == [], "Unmounted feedback surface")
    bindings = feedback["surface_bindings"]
    require(isinstance(bindings, list) and bindings
            and {item["material"] for item in bindings} == expected,
            "Missing or foreign visible material binding")
    owner = feedback["brake_material_owner_id"]
    # Godot 4 sets the reference bit (1 << 63) in every RefCounted ObjectID, so a
    # material instance id is a negative signed int64. Only zero means "no object".
    require(type(owner) is int and owner != 0, "Invalid brake material owner")
    slots = set()
    for binding in bindings:
        slot, material = binding["carrier_surface"], binding["active_material_id"]
        require(type(slot) is int and slot >= 0 and slot not in slots,
                "Invalid or duplicate visible surface")
        slots.add(slot)
        require(type(material) is int and material != 0, "Invalid active material")
        if binding["material"] == "RearBrakeLens":
            require(material == owner, "Visible brake material is disconnected from its owner")
    if prepared:
        require(len(feedback["mounts"]) > 0, "Missing prepared feedback mounts")
        require_mounted_materials(feedback["mounts"], expected, design_id, level)
        for mount in feedback["mounts"]:
            require(mount["vertex_count"] >= 3 and abs(mount["skin_offset_m"] - 0.002) < 0.000001,
                    "Missing mounted geometry or unexpected surface offset")
    else:
        require(feedback["mounts"] == [], "Authored source surfaces must not invent prepared mounts")


def measure_brake_response(before: Image.Image, after: Image.Image, regions: list,
                           triangles: list, design_id: str, level: int, view: str) -> dict:
    """Keep the existing pixel thresholds and exact projected-triangle mask."""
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
    return {"projected_regions_px": clipped, "projected_brake_triangles": len(triangles),
            "changed_pixels_in_brake_regions": changed, "brighter_red_pixels": brighter,
            "rear_visibility_gate": view == "rear_three_quarter"}


def verify(proof: Path, source_sha: str, source_root: Path | None = None) -> dict:
    directory = proof / "captures"
    report = json.loads((directory / "fleet-capture.json").read_text())
    require(report["schema_version"] == 4 and report["result"] == "PASS", "Incomplete renderer report")
    require(report["product_source_commit"] == source_sha, "Wrong product revision")
    require(report["renderer"] == "gl_compatibility" and report["display_server"] != "headless",
            "A real renderer is required")
    require(report["viewport"] == [1280, 960], "Unexpected viewport")
    designs = fleet_designs(report)
    if source_root is None:
        source_root = Path(__file__).resolve().parents[2]
    expected_materials = {
        design_id: [authored_feedback_materials(source_root, design, report["source_files"],
                                              0 if design["meshy_source"] else level)
                    for level in range(3)]
        for design_id, design in designs.items()
    }
    records = report["feedback_captures"]
    require(len(records) == report["feedback_capture_count"] == 288, "Incomplete feedback coverage")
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
        prepared = bool(design["meshy_source"])
        expected_source = design["meshy_lod_sources"][level] if prepared else design["shell_source"]
        require(entry["exterior"]["source"] == expected_source
                and entry["exterior"]["kind"] == ("original_meshy_family" if prepared else "authored_fleet_family"),
                "Wrong exterior family")
        feedback = entry["feedback"]
        amount = 1.0 if state == "on" else 0.0
        require(feedback["braking"] == amount and feedback["emission_enabled"], "Wrong production brake state")
        require(abs(feedback["emission_energy"] - (0.35 + amount * 2.25)) < 0.00001,
                "Production brake emission was not applied")
        require_feedback_binding(feedback, expected_materials[design_id][level], design, level)
        pair[state] = entry
    require(set(pairs) == expected and all(set(pair) == {"off", "on"} for pair in pairs.values()),
            "Missing rear/side brake pair")
    measured = []
    for (design_id, level, view), pair in sorted(pairs.items()):
        off, on = pair["off"], pair["on"]
        require(off["exterior"] == on["exterior"], "Brake state changed the vehicle geometry")
        require(off["feedback"]["mounts"] == on["feedback"]["mounts"], "Brake state moved the lights")
        require(off["feedback"]["surface_bindings"] == on["feedback"]["surface_bindings"]
                and off["feedback"]["brake_material_owner_id"] == on["feedback"]["brake_material_owner_id"],
                "Brake pair changed the active material owners")
        regions = off["feedback"]["brake_regions_px"]
        require(regions == on["feedback"]["brake_regions_px"] and len(regions) > 0,
                "Projected production brake regions changed")
        triangles = off["feedback"]["brake_triangles_px"]
        require(triangles == on["feedback"]["brake_triangles_px"] and len(triangles) > 0,
                "Projected production brake triangles changed")
        before, after = read_image(directory, off), read_image(directory, on)
        metrics = measure_brake_response(before, after, regions, triangles, design_id, level, view)
        measured.append({"design_id": design_id, "lod": level, "view": view,
                         "off_file": off["file"], "on_file": on["file"], **metrics})
    overview = proof / "overview"
    overview.mkdir(exist_ok=True)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    for level in range(3):
        for view in sorted(views):
            sheet = Image.new("RGB", (1920, math.ceil(len(designs) / 3) * 268), "#0c1d36")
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
            "designs": 24, "prepared_meshy_designs": 14, "authored_designs": 10,
            "feedback_rasters": 288, "pairs": 144, "rear_visibility_pairs": 72,
            "authored_feedback_materials_by_lod": {design_id: [sorted(names) for names in levels]
                                                  for design_id, levels in expected_materials.items()},
            "scope": "Actual rendered red response inside the union of projected rear brake triangles, including indexed surfaces; side pairs and attachment quality require image review. No hardware or FPS claim.",
            "measurements": measured}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--proof-dir", required=True, type=Path)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--source-root", type=Path,
                        help="Exact product sources; defaults to this script's repository root")
    args = parser.parse_args()
    output = args.proof_dir / "feedback-validation.json"
    try:
        result = verify(args.proof_dir, args.source_sha, args.source_root)
    except Exception as error:
        output.write_text(json.dumps({"result": "FAIL", "product_source_commit": args.source_sha,
                                      "error": str(error)}, indent=2) + "\n")
        raise
    output.write_text(json.dumps(result, indent=2) + "\n")
    print("[MeshyFeedbackRaster] PASS designs=24 images=288 pairs=144 rear_visible=72")


if __name__ == "__main__":
    main()
