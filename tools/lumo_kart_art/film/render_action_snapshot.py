#!/usr/bin/env python3
"""One actual scene sample, Cycles CPU. No native raster or full-film acceptance."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import resource
import sys
import time
import bpy
sys.path.insert(0, str(Path(__file__).resolve().parent))
from blender_material_transfer import apply_transfers
from snapshot_contract import validate_supervised_snapshot

def sha256(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--snapshot", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--width", type=int, default=1280)
    p.add_argument("--samples", type=int, default=24)
    p.add_argument("--threads", type=int, default=4)
    p.add_argument("--denoise", choices=("on", "off"), default="on",
                   help="Keep normal denoising on; explicitly disable only for a documented raw CPU probe")
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
    started = time.monotonic()
    if bpy.app.version[:3] != (4, 3, 2):
        raise RuntimeError("Reviewed authoring toolchain requires Blender4.3.2")
    if a.width not in (640, 960, 1280) or not 8 <= a.samples <= 96 or not 1 <= a.threads <= 8:
        raise ValueError("Explicit bounded image and CPU budget required")
    source = a.snapshot.resolve(strict=True)
    output = a.output.absolute()
    if output.exists() or output.is_symlink() or any(p.is_symlink() for p in output.parents):
        raise ValueError("Fresh output under real directories required")
    execution, receipt, glb = validate_supervised_snapshot(source)
    receipt_path = source / "scene/snapshot.json"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(glb), merge_vertices=False)
    scene = bpy.context.scene
    cameras = [o for o in scene.objects if o.type == "CAMERA"]
    if len(cameras) != 1:
        raise ValueError("Exactly one source camera required")
    scene.camera = cameras[0]
    material_transfers = apply_transfers(bpy, receipt, scene.camera, a.width * 9 // 16)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = a.samples
    scene.cycles.use_denoising = a.denoise == "on"
    scene.cycles.max_bounces = 5
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.render.threads_mode = "FIXED"
    scene.render.threads = a.threads
    scene.render.resolution_x = a.width
    scene.render.resolution_y = a.width * 9 // 16
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    sky = receipt.get("sky_color")
    if not isinstance(sky, list) or len(sky) != 3:
        raise ValueError("Original sky color required")
    environment = bpy.data.worlds.new("OriginalTrackSky_CPUTranslation")
    environment.use_nodes = True
    background = environment.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (*sky, 1.0)
    background.inputs["Strength"].default_value = 0.55
    scene.world = environment
    output.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(output)
    bpy.ops.render.render(write_still=True)
    result = {
        "schema": "lumo.kart-cpu-render-sample/v1",
        "source_commit_argument": receipt["source_commit_argument"],
        "execution_receipt_sha256": sha256(source / "execution.json"),
        "capture_log_sha256": sha256(source / "capture.log"),
        "capture_status": execution["status"],
        "snapshot_sha256": sha256(receipt_path), "scene_sha256": sha256(glb),
        "renderer_script_sha256": sha256(Path(__file__)),
        "renderer": bpy.app.version_string, "device": "CPU",
        "width": scene.render.resolution_x, "height": scene.render.resolution_y,
        "samples": a.samples, "threads": a.threads,
        "denoising_requested": a.denoise,
        "denoising_enabled": bool(scene.cycles.use_denoising),
        "mesh_objects": sum(o.type == "MESH" for o in scene.objects),
        "materials": len(bpy.data.materials),
        "shader_transfers": material_transfers,
        "material_transfer_script_sha256": sha256(Path(__file__).with_name("blender_material_transfer.py")),
        "text_transfers": receipt.get("text_transfers", []),
        "elapsed_seconds": time.monotonic() - started,
        "peak_rss_kib": resource.getrusage(resource.RUSAGE_SELF).ru_maxrss,
        "image": output.name, "image_sha256": sha256(output),
        "native_raster_equivalent": False, "full_movie_accepted": False,
        "visual_review": "not_supplied",
        "nonmesh_visual_nodes_not_transferred": receipt["nonmesh_visual_nodes_not_transferred"],
    }
    with output.with_suffix(".json").open("x") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")
    print("[KartActionCPU] SAMPLE " + json.dumps(result, sort_keys=True))

if __name__ == "__main__":
    main()
