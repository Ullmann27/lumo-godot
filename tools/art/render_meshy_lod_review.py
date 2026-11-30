#!/usr/bin/env python3
"""Render source, rejected LOD2 and repaired LOD1/2 with identical material and framing.

This CPU-only Blender comparison is a geometric preflight. It does not replace
the actual Godot fleet renderer, Android tests or a device performance check.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def point_at(obj, target: Vector) -> None:
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (target - obj.location).to_track_quat("-Z", "Y")


def import_hull(path: Path, shading: str = "NORMALS"):
    existing = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=False, import_shading=shading)
    added = [obj for obj in bpy.context.scene.objects if obj not in existing]
    meshes = [obj for obj in added if obj.type == "MESH"]
    if len(meshes) != 1 or len(added) != 1:
        raise ValueError(f"Expected one isolated hull: {path}")
    return meshes[0]


def unlit_material(source):
    """Keep the actual base-color graph while excluding normals and lighting."""
    material = source.copy()
    material.use_nodes = True
    nodes = material.node_tree.nodes
    principled = [node for node in nodes if node.type == "BSDF_PRINCIPLED"]
    outputs = [node for node in nodes if node.type == "OUTPUT_MATERIAL" and node.is_active_output]
    if len(principled) != 1 or len(outputs) != 1:
        raise ValueError("Unlit inspection requires one actual Principled base-color graph")
    color = principled[0].inputs["Base Color"]
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.0
    if color.is_linked:
        material.node_tree.links.new(color.links[0].from_socket, emission.inputs["Color"])
    else:
        emission.inputs["Color"].default_value = color.default_value
    material.node_tree.links.new(emission.outputs["Emission"], outputs[0].inputs["Surface"])
    return material


def setup_studio() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    scene.world = bpy.data.worlds.new("LumoReviewWorld")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (0.20, 0.26, 0.38, 1.0)
    background.inputs["Strength"].default_value = 0.5
    bpy.ops.mesh.primitive_plane_add(size=200)
    plane = bpy.context.object
    plane.name = "InspectionGround"
    floor = bpy.data.materials.new("InspectionGroundMaterial")
    floor.use_nodes = True
    shader = floor.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (0.12, 0.18, 0.27, 1.0)
    shader.inputs["Roughness"].default_value = 0.8
    plane.data.materials.append(floor)
    for name, location, energy, size in (
        ("Key", (-4.5, -4.0, 6.0), 850.0, 4.0),
        ("Fill", (1.5, -2.0, 3.5), 260.0, 5.0),
        ("Rim", (4.0, 3.0, 5.0), 950.0, 3.0),
    ):
        data = bpy.data.lights.new(name, type="AREA")
        data.energy = energy
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = location
        point_at(obj, Vector((0.0, 0.0, 0.6)))
    data = bpy.data.cameras.new("InspectionCamera")
    camera = bpy.data.objects.new("InspectionCamera", data)
    scene.collection.objects.link(camera)
    data.type = "ORTHO"
    data.ortho_scale = 4.5
    data.clip_start = 0.01
    data.clip_end = 250.0
    camera.location = (-4.5, -3.8, 2.8)
    point_at(camera, Vector((0.0, 0.0, 0.6)))
    scene.camera = camera


def main() -> None:
    argsv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--legacy-dir", required=True, type=Path)
    parser.add_argument("--candidate-dir", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--design", action="append", required=True)
    parser.add_argument("--level", action="append", choices=("original", "rejected_lod2", "candidate_lod1", "candidate_lod2"))
    material_options = parser.add_mutually_exclusive_group()
    material_options.add_argument("--clay", action="store_true", help="Use a constant material to isolate geometry and normal errors")
    material_options.add_argument("--use-asset-material", action="store_true",
                                  help="Inspect each GLB's actual embedded material, including explicit bake prototypes")
    parser.add_argument("--shading", choices=("NORMALS", "FLAT", "SMOOTH"), default="NORMALS",
                        help="Preserve exported normals by default; alternate modes isolate shading defects")
    parser.add_argument("--unlit", action="store_true", help="Inspect only actual base colors, excluding lighting and normal response")
    args = parser.parse_args(argsv)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    setup_studio()
    report = {
        "scope": "CPU Blender geometry preflight; actual Godot fleet and Android acceptance required",
        "script_sha256": digest(Path(__file__).resolve()),
        "arguments": argsv,
        "blender": bpy.app.version_string,
        "renderer": "CYCLES CPU, 24 samples",
        "material_mode": "constant_clay" if args.clay else (
            "actual_asset_material" if args.use_asset_material else "identical_original_material"),
        "import_shading": args.shading,
        "lighting_mode": "base_color_only" if args.unlit else "original_pbr_studio",
        "frames": [],
    }
    for design in args.design:
        original = args.source_root / "assets/kart/production/meshy" / (design + ".glb")
        original_hull = import_hull(original, args.shading)
        if len(original_hull.data.materials) != 1:
            raise ValueError(f"Expected one original material: {original}")
        material = original_hull.data.materials[0]
        if args.clay:
            material = bpy.data.materials.new("DiagnosticClay_" + design)
            material.use_nodes = True
            shader = material.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value = (0.5, 0.5, 0.5, 1.0)
            shader.inputs["Roughness"].default_value = 0.6
        points = [original_hull.matrix_world @ Vector(p) for p in original_hull.bound_box]
        low = Vector(tuple(min(p[axis] for p in points) for axis in range(3)))
        high = Vector(tuple(max(p[axis] for p in points) for axis in range(3)))
        scale = 3.0 / max(high - low)
        offset = Vector((-(low.x + high.x) * 0.5, -(low.y + high.y) * 0.5, -low.z)) * scale
        bpy.data.objects.remove(original_hull, do_unlink=True)
        for level, source in (
            ("original", original),
            ("rejected_lod2", args.legacy_dir / (design + "_lod2.glb")),
            ("candidate_lod1", args.candidate_dir / (design + "_lod1.glb")),
            ("candidate_lod2", args.candidate_dir / (design + "_lod2.glb")),
        ):
            if args.level and level not in args.level:
                continue
            hull = import_hull(source, args.shading)
            if args.use_asset_material:
                if len(hull.data.materials) != 1 or hull.data.materials[0] is None:
                    raise ValueError(f"Expected one actual embedded material: {source}")
            else:
                hull.data.materials.clear()
                hull.data.materials.append(material)
            if args.unlit:
                hull.data.materials[0] = unlit_material(hull.data.materials[0])
            hull.scale = (scale, scale, scale)
            hull.location = offset
            filename = design + "_" + level + ".png"
            output = args.output_dir / filename
            bpy.context.scene.render.filepath = str(output)
            bpy.ops.render.render(write_still=True)
            if not output.is_file() or output.stat().st_size == 0:
                raise RuntimeError(f"Missing actual render: {output}")
            report["frames"].append({
                "design": design,
                "level": level,
                "source": str(source),
                "source_sha256": digest(source),
                "material_source": None if args.clay else str(source if args.use_asset_material else original),
                "material_source_sha256": None if args.clay else digest(source if args.use_asset_material else original),
                "file": filename,
                "png_sha256": digest(output),
                "common_scale": scale,
                "common_offset": list(offset),
            })
            (args.output_dir / "review-source.json").write_text(
                json.dumps(report, indent=2) + "\n", encoding="utf-8"
            )
            bpy.data.objects.remove(hull, do_unlink=True)
            print(f"[MeshyCPUReview] rendered {filename}", flush=True)
    print(f"[MeshyCPUReview] PASS frames={len(report['frames'])}", flush=True)


if __name__ == "__main__":
    main()
