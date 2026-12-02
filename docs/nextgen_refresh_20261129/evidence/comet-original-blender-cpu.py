"""Render an unchanged source shell for art inspection, not Godot acceptance.

Run Blender with this script and --asset /absolute/comet.glb and --output
/absolute/review.png following Blender's -- argument separator.
"""

import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def parse_arguments():
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args(arguments)


def make_floor_material():
    material = bpy.data.materials.new("Review_floor")
    material.diffuse_color = (0.08, 0.12, 0.18, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = 0.75
    return material


def add_area(name, center, extent, offset, power, size):
    light = bpy.data.lights.new(name, "AREA")
    instance = bpy.data.objects.new(name, light)
    bpy.context.scene.collection.objects.link(instance)
    instance.location = center + Vector(offset) * extent
    instance.rotation_euler = (center - instance.location).to_track_quat("-Z", "Y").to_euler()
    light.energy = power * extent * extent
    light.shape = "DISK"
    light.size = size * extent


def main():
    arguments = parse_arguments()
    if not arguments.asset.is_file():
        raise FileNotFoundError(arguments.asset)
    arguments.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(arguments.asset.resolve()))
    meshes = [item for item in bpy.context.scene.objects if item.type == "MESH"]
    if len(meshes) != 1:
        raise ValueError("The inspected source contract requires exactly one shell mesh.")
    mesh = meshes[0]
    points = [mesh.matrix_world @ Vector(corner) for corner in mesh.bound_box]
    lower = Vector([min(point[index] for point in points) for index in range(3)])
    upper = Vector([max(point[index] for point in points) for index in range(3)])
    center = (lower + upper) / 2
    extent = max(upper - lower)
    bpy.ops.mesh.primitive_plane_add(
        size=extent * 8, location=(center.x, center.y, lower.z - 0.01)
    )
    bpy.context.object.data.materials.append(make_floor_material())
    add_area("Key", center, extent, (-1.5, -1.8, 2.4), 300, 2)
    add_area("Fill", center, extent, (1.7, 0.8, 1.4), 140, 2)

    camera = bpy.data.cameras.new("Review_camera")
    instance = bpy.data.objects.new("Review_camera", camera)
    bpy.context.scene.collection.objects.link(instance)
    instance.location = center + Vector((-1.3, -1.4, 0.85)) * extent
    instance.rotation_euler = (center - instance.location).to_track_quat("-Z", "Y").to_euler()
    camera.type = "ORTHO"
    camera.ortho_scale = extent * 1.45

    scene = bpy.context.scene
    scene.camera = instance
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 750
    scene.render.resolution_percentage = 100
    scene.world.color = (0.1, 0.1, 0.1)
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(arguments.output.resolve())
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
