#!/usr/bin/env python3
"""Render exact original/candidate body shells for an engineering model review."""
import argparse
import hashlib
import json
import sys
from pathlib import Path
import bpy
from mathutils import Vector

VIEWS = {
    "front_three_quarter": ((3.1, 2.25, -3.7), (0, .54, 0), 48),
    "rear_three_quarter": ((-3.2, 2.0, 3.9), (0, .54, 0), 48),
    "seat_controls": ((1.8, 2.6, -1.1), (0, .82, -.06), 58),
    "side_profile": ((4.7, 1.15, 0), (0, .54, 0), 55),
}
def godot_to_blender(p):
    return Vector((p[0], -p[2], p[1]))
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def light(name, position, energy, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.shape, data.size = energy, "DISK", size
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (-obj.location).to_track_quat("-Z", "Y").to_euler()
def prepare(source):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    names = {o.name for o in meshes}
    if not {"LOD0", "LOD1", "LOD2", "ShowroomDetail"} <= names:
        raise RuntimeError("Missing original named LOD/showroom meshes: " + str(names))
    for obj in meshes:
        obj.hide_render = obj.name in {"LOD1", "LOD2"}
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.render.resolution_x, scene.render.resolution_y = 640, 480
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("ModelReviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (.16, .18, .22, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = .55
    scene.world = world
    light("ReviewKey", (3.5, -4, 5.5), 650, 4)
    light("ReviewFill", (-3, -1, 3.5), 450, 4)
    light("ReviewRim", (0, 4, 4), 700, 3)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.05))
    ground = bpy.context.object
    ground.name = "ReviewGround"
    material = bpy.data.materials.new("ReviewGroundGrey")
    material.diffuse_color = (.12, .14, .17, 1)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (.12, .14, .17, 1)
    bsdf.inputs["Roughness"].default_value = .8
    ground.data.materials.append(material)
    camera_data = bpy.data.cameras.new("ReviewCamera")
    camera_data.sensor_width, camera_data.sensor_height = 36, 24
    camera = bpy.data.objects.new("ReviewCamera", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    return scene, camera, sorted(names)
def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--original", required=True, type=Path)
    parser.add_argument("--candidate", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.output.mkdir(parents=True, exist_ok=False)
    proof = {"schema": "game.body-model-comparison/v1",
             "engine": bpy.app.version_string, "renderer": "Cycles CPU",
             "scope": "Body-shell engineering review with original GLB materials; LOD0 plus showroom detail, no driver or mechanical platform.",
             "godot_render_acceptance": False, "full_acceptance": False,
             "source_script_sha256": sha(Path(__file__)), "renders": []}
    for label, source in (("original", args.original), ("candidate", args.candidate)):
        scene, camera, mesh_names = prepare(source)
        for view, (position, target, lens) in VIEWS.items():
            camera.location = godot_to_blender(position)
            camera.rotation_euler = (godot_to_blender(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.lens = lens
            output = args.output / (label + "_" + view + ".png")
            scene.render.filepath = str(output)
            bpy.ops.render.render(write_still=True)
            proof["renders"].append({"variant": label, "source_path": str(source), "source_sha256": sha(source),
                                     "mesh_names": mesh_names, "view": view, "camera_godot_m": position,
                                     "target_godot_m": target, "lens_mm": lens, "samples": 16,
                                     "resolution": [640, 480], "path": output.name,
                                     "bytes": output.stat().st_size, "sha256": sha(output)})
            (args.output / "model-review.json").write_text(json.dumps(proof, indent=2) + "\n")
    print("MODEL_REVIEW_RENDERED", len(proof["renders"]))
if __name__ == "__main__":
    main()
