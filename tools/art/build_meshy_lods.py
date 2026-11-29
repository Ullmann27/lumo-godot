#!/usr/bin/env python3
"""Build material-free LOD1/2 from the fourteen unchanged, pinned Meshy hulls.

Run with the installed Blender 4.3.2, for example:
  blender --background --factory-startup --threads 1 --python \
    tools/art/build_meshy_lods.py -- --source-root /path/to/source-checkout \
    --output-dir /path/to/staging/meshy_lods

The original manifest and source hashes are required. There is no network access,
source rewrite, UV unwrap, material generation or production-loader modification.
Each level is derived independently from its original hull. A source-unit
bounding-box check supplements, but does not replace, a real renderer comparison.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix
import numpy as np


SOURCE_REVISION = "a67345d72a5c055d56fa4447c964a02deddc564e"
SOURCE_MANIFEST = "assets/kart/production/meshy/manifest.json"
SOURCE_MANIFEST_SHA256 = "763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31"
OUTPUT_DIRECTORY = "assets/kart/production/meshy_lods"
BLENDER_VERSION = (4, 3, 2)
LOD_BUDGETS = {1: 8000, 2: 3000}
NORMAL_TOLERANCE = 0.001
BBOX_MAX_FRACTION = 0.02
BBOX_TARGET_FRACTION = 0.005
UV_EXTRAPOLATION_LIMIT_TEXELS = 0.25
DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


class GlbGeometry:
    """Independently decode the exported GLB; do not trust Blender counters."""

    def __init__(self, path: Path):
        self.path = path
        self.raw = path.read_bytes()
        require(len(self.raw) >= 20, f"Truncated GLB: {path}")
        magic, version, length = struct.unpack_from("<4sII", self.raw)
        require(magic == b"glTF" and version == 2 and length == len(self.raw),
                f"Wrong GLB header/length: {path}")
        self.document = None
        self.binary = None
        offset = 12
        while offset < length:
            require(offset + 8 <= length, "Truncated GLB chunk header")
            size, kind = struct.unpack_from("<II", self.raw, offset)
            offset += 8
            require(size % 4 == 0 and offset + size <= length, "Invalid GLB chunk bounds")
            chunk = self.raw[offset:offset + size]
            if kind == 0x4E4F534A:
                require(self.document is None and offset == 20, "Invalid JSON chunk order")
                self.document = json.loads(chunk.rstrip(b" \0"))
            elif kind == 0x004E4942:
                require(self.binary is None, "Duplicate binary chunk")
                self.binary = chunk
            else:
                raise ValueError("Unexpected GLB chunk")
            offset += size
        require(offset == length and self.document is not None and self.binary is not None,
                "Incomplete GLB")
        doc = self.document
        require(doc.get("asset", {}).get("version") == "2.0", "Expected glTF 2.0")
        require(len(doc.get("buffers", [])) == 1 and "uri" not in doc["buffers"][0],
                "Only one embedded buffer is supported")
        byte_length = doc["buffers"][0]["byteLength"]
        require(byte_length <= len(self.binary) <= byte_length + 3, "Invalid buffer padding")
        require(not doc.get("extensionsRequired"), "Unexpected required extension")
        require(len(doc.get("meshes", [])) == 1, "One mesh resource is required")
        require(len(doc["meshes"][0].get("primitives", [])) == 1,
                "One source-compatible surface is required")
        require(len(doc.get("nodes", [])) == 1 and doc["nodes"][0].get("mesh") == 0,
                "Exactly one mesh node is required")
        require(len(doc.get("scenes", [])) == 1 and doc["scenes"][0].get("nodes") == [0],
                "Exactly one root scene node is required")
        node = doc["nodes"][0]
        identity = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
        require(np.allclose(node.get("matrix", identity), identity, atol=1e-7, rtol=0),
                "Node matrix changes source coordinates")
        for key, default in (("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]),
                             ("scale", [1, 1, 1])):
            require(np.allclose(node.get(key, default), default, atol=1e-7, rtol=0),
                    f"Node {key} changes source coordinates")
        self.primitive = doc["meshes"][0]["primitives"][0]
        require(self.primitive.get("mode", 4) == 4, "Expected indexed triangles")
        require(not self.primitive.get("extensions") and not self.primitive.get("targets"),
                "Unexpected primitive extension or morph target")
        attributes = self.primitive.get("attributes", {})
        require(set(attributes) == {"POSITION", "NORMAL", "TEXCOORD_0"},
                "Expected POSITION/NORMAL/UV0 only")
        self.positions = self.array(attributes["POSITION"], "VEC3", (5126,)).astype(float)
        self.normals = self.array(attributes["NORMAL"], "VEC3", (5126,)).astype(float)
        self.uvs = self.array(attributes["TEXCOORD_0"], "VEC2", (5126,)).astype(float)
        require(len(self.positions) == len(self.normals) == len(self.uvs) and len(self.positions) > 0,
                "Attribute cardinality mismatch")
        self.indices = self.array(self.primitive["indices"], "SCALAR", (5121, 5123, 5125)).reshape(-1)
        require(len(self.indices) > 0 and len(self.indices) % 3 == 0, "Invalid triangle cardinality")
        require(int(self.indices.min()) >= 0 and int(self.indices.max()) < len(self.positions),
                "Index outside vertex buffer")
        self.used_vertices = np.unique(self.indices)
        self.bounds_min = self.positions.min(axis=0)
        self.bounds_max = self.positions.max(axis=0)
        self.max_extent = float(np.max(self.bounds_max - self.bounds_min))
        self.normal_lengths = np.linalg.norm(self.normals, axis=1)

    def array(self, index: int, expected_type: str, expected_components: tuple) -> np.ndarray:
        access = self.document["accessors"][index]
        require("sparse" not in access and not access.get("normalized", False),
                "Sparse/normalized accessors need explicit separate handling")
        require(access["type"] == expected_type and access["componentType"] in expected_components,
                "Unexpected accessor component layout")
        view = self.document["bufferViews"][access["bufferView"]]
        require(view.get("buffer", 0) == 0, "Unexpected buffer reference")
        dtype = np.dtype(DTYPES[access["componentType"]])
        width = WIDTHS[expected_type]
        count = access["count"]
        start = view.get("byteOffset", 0) + access.get("byteOffset", 0)
        stride = view.get("byteStride", width * dtype.itemsize)
        require(stride >= width * dtype.itemsize, "Invalid byte stride")
        end = start + max(0, count - 1) * stride + (width * dtype.itemsize if count else 0)
        require(end <= view.get("byteOffset", 0) + view["byteLength"] and end <= len(self.binary),
                "Accessor exceeds binary buffer")
        values = np.ndarray((count, width), dtype=dtype, buffer=self.binary,
                            offset=start, strides=(stride, dtype.itemsize))
        require(bool(np.isfinite(values).all()), "Nonfinite attribute or index data")
        return values

    def facts(self, area_epsilon: float) -> dict:
        faces = self.positions[self.indices.reshape((-1, 3))]
        areas = np.linalg.norm(np.cross(faces[:, 1] - faces[:, 0],
                                       faces[:, 2] - faces[:, 0]), axis=1) / 2
        referenced_normals = self.normal_lengths[self.used_vertices]
        zero = int(np.count_nonzero(referenced_normals <= 1e-12))
        nonunit = int(np.count_nonzero(np.abs(referenced_normals - 1) > NORMAL_TOLERANCE))
        return {
            "sha256": sha256(self.raw), "bytes": len(self.raw),
            "gltf_asset": self.document.get("asset", {}),
            "triangles": len(self.indices) // 3, "vertices": len(self.positions),
            "mesh_count": 1, "primitive_count": 1, "node_count": 1,
            "node_transform_identity": True,
            "bbox_min": self.bounds_min.tolist(), "bbox_max": self.bounds_max.tolist(),
            "bbox_size": (self.bounds_max - self.bounds_min).tolist(),
            "uv0_present": True, "uv0_min": self.uvs.min(axis=0).tolist(),
            "uv0_max": self.uvs.max(axis=0).tolist(), "attributes_finite": True,
            "normal_length_min": float(referenced_normals.min()),
            "normal_length_max": float(referenced_normals.max()),
            "referenced_zero_normal_vertices": zero,
            "referenced_nonunit_normal_vertices": nonunit, "normals_valid": nonunit == 0,
            "normal_tolerance": NORMAL_TOLERANCE,
            "degenerate_triangles": int(np.count_nonzero(areas <= area_epsilon)),
            "degenerate_area_epsilon": area_epsilon,
            "minimum_triangle_area": float(areas.min()),
            "unreferenced_vertices": len(self.positions) - len(self.used_vertices),
            "material_count": len(self.document.get("materials", [])),
            "texture_count": len(self.document.get("textures", [])),
            "image_count": len(self.document.get("images", [])),
        }


def clear_scene() -> None:
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for bank in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for block in list(bank):
            if block.users == 0:
                bank.remove(block)


def activate(obj) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.hide_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def clean_derived_mesh(obj, area_epsilon: float) -> dict:
    """Repair derived geometry only; do not weld UV seams or unwrap the mesh."""
    activate(obj)
    mesh = obj.data
    before_vertices, before_faces = len(mesh.vertices), len(mesh.polygons)
    custom_normals = mesh.has_custom_normals
    if custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    zero_faces = [face for face in bm.faces if face.calc_area() <= area_epsilon]
    degenerate_count = len(zero_faces)
    if zero_faces:
        bmesh.ops.delete(bm, geom=zero_faces, context="FACES_ONLY")
    isolated = [vertex for vertex in bm.verts if not vertex.link_faces]
    isolated_count = len(isolated)
    if isolated:
        bmesh.ops.delete(bm, geom=isolated, context="VERTS")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    # A pathological averaged normal must not reach the export. Keep this local:
    # only affected faces become flat, and the count is exposed in the manifest.
    bad_loops = {index for index, normal in enumerate(mesh.corner_normals)
                 if normal.vector.length <= 1e-12 or not math.isfinite(normal.vector.length)}
    flat_faces = 0
    if bad_loops:
        for face in mesh.polygons:
            if face.use_smooth and any(loop in bad_loops for loop in face.loop_indices):
                face.use_smooth = False
                flat_faces += 1
        mesh.update()
    require(len(mesh.uv_layers) == 1, "Original single UV layer was lost or duplicated")
    mesh.calc_loop_triangles()
    return {
        "vertices_before": before_vertices, "vertices_after": len(mesh.vertices),
        "faces_before": before_faces, "faces_after": len(mesh.polygons),
        "triangles_after": len(mesh.loop_triangles),
        "degenerate_faces_removed": degenerate_count,
        "isolated_vertices_removed": isolated_count,
        "source_custom_normals_cleared_in_derivative": bool(custom_normals),
        "flat_faces_for_invalid_corner_normals": flat_faces,
        "normal_policy": "Recalculate derived normals from retained geometry; originals are untouched",
        "uv_policy": "Preserve imported loop UVs; no unwrap, seam welding or new texture",
    }


def export_glb(obj, destination: Path) -> None:
    activate(obj)
    obj.data.materials.clear()
    bpy.ops.export_scene.gltf(
        filepath=str(destination), export_format="GLB", use_selection=True,
        export_materials="NONE", export_texcoords=True, export_normals=True,
        export_tangents=False, export_animations=False, export_skins=False,
        export_morph=False, export_cameras=False, export_lights=False,
        export_extras=False, export_attributes=False, export_yup=True,
        export_apply=True, export_unused_images=False, export_unused_textures=False,
        export_draco_mesh_compression_enable=False, export_use_gltfpack=False,
        export_vertex_color="NONE", export_all_vertex_colors=False,
        export_active_vertex_color_when_no_material=False,
    )


def limit_subpixel_uv_extrapolation(obj, original, source: GlbGeometry) -> dict:
    """Bound only subpixel collapse extrapolation; large UV changes still fail."""
    images = source.document.get("images", [])
    require(len(images) == 1 and "bufferView" in images[0], "Expected the pinned embedded source image")
    view = source.document["bufferViews"][images[0]["bufferView"]]
    start = view.get("byteOffset", 0)
    data = source.binary[start:start + view["byteLength"]]
    require(data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR", "Expected the verified source PNG")
    dimensions = np.array(struct.unpack_from(">II", data, 16), dtype=float)
    require(bool(np.all(dimensions > 0)), "Invalid source image dimensions")
    reference = np.array([tuple(item.uv) for item in original.data.uv_layers.active.data], dtype=float)
    layer = obj.data.uv_layers.active
    coordinates = np.array([tuple(item.uv) for item in layer.data], dtype=float)
    low, high = reference.min(axis=0), reference.max(axis=0)
    bounded = np.clip(coordinates, low, high)
    delta = np.abs(bounded - coordinates)
    maximum_texels = float(np.max(delta * dimensions))
    require(maximum_texels <= UV_EXTRAPOLATION_LIMIT_TEXELS,
            f"Collapse UV extrapolation exceeds subpixel limit: {maximum_texels:.6f} texels")
    changed = np.flatnonzero(np.any(delta > 0, axis=1))
    for index in changed:
        layer.data[int(index)].uv = bounded[index]
    obj.data.update()
    return {"changed_corners": int(len(changed)),
            "maximum_component_delta": float(delta.max()),
            "maximum_source_texel_delta": maximum_texels,
            "maximum_allowed_texel_delta": UV_EXTRAPOLATION_LIMIT_TEXELS,
            "source_image_dimensions": dimensions.astype(int).tolist(),
            "policy": "Bound only newly extrapolated UVs to original loop-UV envelope; preserve every coordinate already inside it"}


def validate_output(path: Path, source: GlbGeometry, budget: int, area_epsilon: float) -> dict:
    exported = GlbGeometry(path)
    facts = exported.facts(area_epsilon)
    require(facts["triangles"] <= min(budget, len(source.indices) // 3),
            f"Triangle budget exceeded: {path.name}")
    require(facts["triangles"] > 0 and facts["normals_valid"],
            f"Invalid derived normal data: {path.name}")
    require(facts["degenerate_triangles"] == 0 and facts["unreferenced_vertices"] == 0,
            f"Degenerate or isolated export geometry: {path.name}")
    require(facts["material_count"] == facts["texture_count"] == facts["image_count"] == 0
            and "material" not in exported.primitive,
            f"Material/image duplication is forbidden: {path.name}")
    require(not exported.document.get("animations") and not exported.document.get("skins"),
            "Derived hull must not introduce a driver or animation")
    require(not exported.document.get("extensionsUsed"), "Unexpected export extension")
    uv_min, uv_max = source.uvs.min(axis=0), source.uvs.max(axis=0)
    require(bool(np.all(exported.uvs >= uv_min - 1e-5)
                 and np.all(exported.uvs <= uv_max + 1e-5)), "Derived UVs leave source UV range")
    delta = float(max(np.max(np.abs(exported.bounds_min - source.bounds_min)),
                      np.max(np.abs(exported.bounds_max - source.bounds_max))))
    fraction = delta / source.max_extent
    require(fraction <= BBOX_MAX_FRACTION,
            f"Source bounding-box identity exceeded ({fraction:.3%}): {path.name}")
    facts.update({"bbox_max_absolute_delta": delta,
                  "bbox_delta_over_source_max_extent": fraction,
                  "bbox_within_2_percent": True,
                  "bbox_within_0_5_percent_target": fraction <= BBOX_TARGET_FRACTION,
                  "uv_range_within_source": True,
                  "geometry_validation": "passed",
                  "visual_acceptance": "pending_actual_godot_comparison"})
    return facts


def build_vehicle(entry: dict, source_root: Path, output_dir: Path) -> dict:
    source_path = source_root / entry["path"]
    source = GlbGeometry(source_path)
    require(len(source.raw) == entry["bytes"] and sha256(source.raw) == entry["sha256"],
            f"Original manifest mismatch: {entry['id']}")
    require(source.max_extent > 0, "Invalid source bounding box")
    area_epsilon = max(1e-18, source.max_extent ** 2 * 1e-12)
    source_facts = source.facts(area_epsilon)
    source_facts["path"] = entry["path"]
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(source_path), merge_vertices=False,
                              import_shading="NORMALS")
    mesh_objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    require(len(mesh_objects) == 1 and len(bpy.context.scene.objects) == 1,
            "Original import is not a single isolated hull")
    original = mesh_objects[0]
    require(all(abs(original.matrix_world[row][column] - Matrix.Identity(4)[row][column]) < 1e-7
                for row in range(4) for column in range(4)), "Unexpected imported source transform")
    original.name = "SourceReference"
    original.hide_set(True)
    original.hide_render = True
    lods = []
    for level, maximum in LOD_BUDGETS.items():
        ratio = min(1.0, maximum / source_facts["triangles"])
        for attempt in range(1, 4):
            data = original.data.copy()
            data.name = f"{entry['id']}_lod{level}"
            obj = bpy.data.objects.new("geometry_0", data)
            bpy.context.collection.objects.link(obj)
            before = clean_derived_mesh(obj, area_epsilon)
            cleaned_triangles = before["triangles_after"]
            require(cleaned_triangles > 0, "Cleanup removed all hull geometry")
            if attempt == 1:
                ratio = min(1.0, maximum / cleaned_triangles)
            modifier = obj.modifiers.new("DeterministicCollapse", "DECIMATE")
            modifier.decimate_type = "COLLAPSE"
            modifier.ratio = ratio
            modifier.use_collapse_triangulate = True
            modifier.use_symmetry = False
            bpy.ops.object.modifier_apply(modifier=modifier.name)
            after = clean_derived_mesh(obj, area_epsilon)
            actual_triangles = after["triangles_after"]
            if actual_triangles > maximum:
                bpy.data.objects.remove(obj, do_unlink=True)
                if data.users == 0:
                    bpy.data.meshes.remove(data)
                ratio *= (maximum - 1) / actual_triangles
                continue
            destination = output_dir / f"{entry['id']}_lod{level}.glb"
            uv_guard = limit_subpixel_uv_extrapolation(obj, original, source)
            export_glb(obj, destination)
            facts = validate_output(destination, source, maximum, area_epsilon)
            facts.update({"level": level,
                          "path": f"{OUTPUT_DIRECTORY}/{destination.name}",
                          "triangle_budget_proposal": maximum,
                          "decimate_ratio": ratio, "decimate_attempts": attempt,
                          "cleanup_before_decimate": before,
                          "cleanup_after_decimate": after,
                          "subpixel_uv_boundary_guard": uv_guard})
            lods.append(facts)
            bpy.data.objects.remove(obj, do_unlink=True)
            if data.users == 0:
                bpy.data.meshes.remove(data)
            print(f"[MeshyLOD] PASS {entry['id']} LOD{level}: {facts['triangles']} triangles, "
                  f"{facts['bytes']} bytes, bbox delta {facts['bbox_delta_over_source_max_extent']:.3%}",
                  flush=True)
            break
        else:
            raise ValueError(f"Cannot satisfy triangle budget: {entry['id']} LOD{level}")
    require(lods[1]["triangles"] <= lods[0]["triangles"] <= source_facts["triangles"],
            "LOD triangle counts must not grow")
    require(sha256(source_path.read_bytes()) == entry["sha256"], "Original source changed")
    clear_scene()
    return {"id": entry["id"], "source": source_facts, "lods": lods,
            "original_source_unchanged": True,
            "status": "geometry_validated_renderer_comparison_pending"}


def main() -> None:
    require(bpy.app.version == BLENDER_VERSION, "This production recipe requires Blender 4.3.2")
    require("--threads" in sys.argv and sys.argv[sys.argv.index("--threads") + 1] == "1",
            "Use --threads 1 for the recorded deterministic build contract")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--design", action="append", help="Optional manifest design filter for an isolated probe")
    parser.add_argument("--determinism-design", default="comet")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    source_root = args.source_root.resolve()
    output_dir = args.output_dir.resolve()
    require(output_dir != source_root / Path(SOURCE_MANIFEST).parent,
            "Output must not be the original source directory")
    output_dir.mkdir(parents=True, exist_ok=True)
    require(not any(output_dir.iterdir()), "Output directory must be empty")
    manifest_raw = (source_root / SOURCE_MANIFEST).read_bytes()
    require(sha256(manifest_raw) == SOURCE_MANIFEST_SHA256, "Wrong pinned source manifest")
    source_manifest = json.loads(manifest_raw)
    entries = source_manifest["vehicles"]
    require(len(entries) == 14 and len({entry["id"] for entry in entries}) == 14,
            "Expected exactly the fourteen pinned source hulls")
    if args.design:
        requested = set(args.design)
        require(requested <= {entry["id"] for entry in entries}, "Unknown design filter")
        entries = [entry for entry in entries if entry["id"] in requested]
    script_path = Path(__file__).resolve()
    manifest = {
        "schema_version": 1, "source_revision": SOURCE_REVISION,
        "source_manifest": {"path": SOURCE_MANIFEST, "sha256": SOURCE_MANIFEST_SHA256,
                            "bytes": len(manifest_raw)},
        "generator": {"script_path": "tools/art/build_meshy_lods.py",
                      "script_sha256": sha256(script_path.read_bytes()),
                      "blender_version": bpy.app.version_string,
                      "blender_build_hash": bpy.app.build_hash.decode(),
                      "thread_count_requested": 1,
                      "algorithm": "Independent original -> cleanup -> Blender collapse decimate -> cleanup -> material-free GLB",
                      "draco_or_gltfpack_compression": False,
                      "optional_exporter_notice": "This installed Blender reports its absent optional Draco library; compression is disabled and every output is independently checked for absent compression extensions."},
        "contract": {"single_surface": True, "node_transform_identity": True,
                     "coordinates": "Original GLB scene coordinates; no recentering or scaling per LOD",
                     "materials": "No material/image/texture export; runtime shares original Surface0 material within each vehicle",
                     "uv0": "Original loop UV layer carried through collapse; no unwrap",
                     "uv_boundary_guard_maximum_texels": UV_EXTRAPOLATION_LIMIT_TEXELS,
                     "normals": "Recomputed only in derivatives and checked after binary export",
                     "lod_triangle_budget_proposals": LOD_BUDGETS,
                     "bbox_max_fraction_of_source_max_extent": BBOX_MAX_FRACTION,
                     "bbox_target_fraction_of_source_max_extent": BBOX_TARGET_FRACTION,
                     "family_policy": "Runtime accepts the complete source+LOD1+LOD2 family atomically or preserves the existing authored fallback"},
        "status": "building", "vehicles": [],
        "limitations": ["Binary geometry validation is not a visual silhouette/texture-seam acceptance.",
                        "No Android/FPS or renderer approval is implied.",
                        "The original fourteen GLBs, including their documented source-normal defects, remain unchanged.",
                        "Bounding-box agreement alone cannot prove local silhouette preservation."],
    }
    for entry in entries:
        manifest["vehicles"].append(build_vehicle(entry, source_root, output_dir))
        (output_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    if args.determinism_design in {entry["id"] for entry in entries}:
        verification_dir = output_dir / "determinism_check"
        verification_dir.mkdir()
        entry = next(entry for entry in entries if entry["id"] == args.determinism_design)
        repeated = build_vehicle(entry, source_root, verification_dir)
        original = next(item for item in manifest["vehicles"] if item["id"] == entry["id"])
        require([item["sha256"] for item in repeated["lods"]]
                == [item["sha256"] for item in original["lods"]],
                "Repeated build was not byte-identical")
        manifest["determinism_check"] = {"design_id": entry["id"], "levels": [1, 2],
                                          "byte_identical": True,
                                          "scope": "Repeated independent import/build/export in this exact Blender runtime"}
    else:
        manifest["determinism_check"] = {"performed": False, "reason": "Selected probe excludes determinism design"}
    files = [lod for vehicle in manifest["vehicles"] for lod in vehicle["lods"]]
    manifest["summary"] = {"vehicles": len(entries), "generated_glbs": len(files),
                           "generated_bytes": sum(item["bytes"] for item in files),
                           "triangles_lod1": sum(v["lods"][0]["triangles"] for v in manifest["vehicles"]),
                           "triangles_lod2": sum(v["lods"][1]["triangles"] for v in manifest["vehicles"]),
                           "all_exported_normals_valid": all(item["normals_valid"] for item in files),
                           "source_referenced_zero_normals_unchanged": sum(v["source"]["referenced_zero_normal_vertices"] for v in manifest["vehicles"]),
                           "bbox_target_met_count": sum(item["bbox_within_0_5_percent_target"] for item in files),
                           "bbox_required_limit_met_count": len(files)}
    manifest["status"] = "geometry_validated_renderer_comparison_pending"
    (output_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
    print("[MeshyLOD] COMPLETE " + json.dumps(manifest["summary"]), flush=True)


if __name__ == "__main__":
    main()
