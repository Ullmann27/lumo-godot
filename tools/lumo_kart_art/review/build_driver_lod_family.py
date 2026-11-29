"""Derive coherent closed LODs from the opened, material-preserved near hull.

Run with pinned Blender 4.3.2 after build_tail_passage.py. This never replaces
source assets or claims runtime acceptance. Coarse meshes share the near hull's
actual material instances in Godot, so embedded textures are not duplicated.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB
from build_tail_passage import (
    captured_transform, create_mesh, export_mesh, finish_passage, mesh_topology, node_transforms,
)

RELATIVE = Path("assets/kart/production/tail_passage")
PREFERRED_TRIANGLES = {1: 10000, 2: 5000}
BUDGETS = {1: 10000, 2: 6000}
MAX_DEVIATION = {1: 0.018, 2: 0.038}


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def outer_mesh(asset, transform):
    mesh_nodes = [index for index, node in enumerate(asset.document["nodes"]) if "mesh" in node]
    if len(mesh_nodes) != 1:
        raise ValueError("Expected the one measured Meshy near-hull mesh")
    index = asset.document["nodes"][mesh_nodes[0]]["mesh"]
    liner = len(asset.document["materials"]) - 1
    if asset.document["materials"][liner].get("name") != "TailPassageInterior":
        raise ValueError("Near hull has no actual authored inner wall")
    primitives = asset.document["meshes"][index]["primitives"]
    uv_count = 2 if any("TEXCOORD_1" in p["attributes"] for p in primitives) else 1
    normal_matrix = transform.to_3x3().inverted().transposed()
    polygons, triangles, normals = [], [], []
    for primitive in primitives:
        if primitive["material"] == liner:
            continue
        attributes = primitive["attributes"]
        points = [transform @ Vector(p) for p in asset.array(attributes["POSITION"])]
        vertex_normals = [(normal_matrix @ Vector(n)).normalized()
                          for n in asset.array(attributes["NORMAL"])]
        uv = [asset.array(attributes["TEXCOORD_%d" % channel])
              if "TEXCOORD_%d" % channel in attributes else np.zeros((len(points), 2))
              for channel in range(uv_count)]
        for indices in asset.array(primitive["indices"]).reshape(-1, 3):
            row = [np.asarray(tuple(points[i]) + tuple(value for values in uv for value in values[i]))
                   for i in indices]
            polygons.append((row, primitive["material"]))
            triangles.append([points[i] for i in indices])
            normals.append([vertex_normals[i] for i in indices])
    if not polygons:
        raise ValueError("The opened near hull has no retained outer surfaces")
    obj = create_mesh("CoherentNearOuter", polygons, liner + 1, uv_count)
    return obj, triangles, normals, uv_count, liner, mesh_nodes[0]


def protected_vertices(obj, volumes):
    """Keep real opening/material boundaries and the human-clearance band fixed.

    UVs remain per-corner loop attributes through Blender's collapse operation.
    Pinning every UV seam and every sharp triangle made almost eighty percent
    of this authored surface immovable and defeated the actual LOD budget.
    Shape preservation is instead measured bidirectionally after simplification;
    the source materials/images and actual engine views remain separate gates.
    """
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    protected = set()
    boundaries = set()
    for edge in bm.edges:
        protect = len(edge.link_faces) != 2
        if edge.is_boundary:
            boundaries.update(tuple(round(v, 7) for v in vertex.co) for vertex in edge.verts)
        if len(edge.link_faces) == 2:
            a, b = edge.link_faces
            protect |= a.material_index != b.material_index
        if protect:
            protected.update(vertex.index for vertex in edge.verts)
    for vertex in bm.verts:
        p = np.asarray(vertex.co)
        if any(max(np.dot(plane[:3], p) - plane[3] for plane in volume["planes"]) <= 0.025
               for volume in volumes):
            protected.add(vertex.index)
    coordinates = {tuple(round(v, 7) for v in bm.verts[index].co) for index in protected}
    bm.free()
    return protected, coordinates, boundaries

def triangle_tree(obj):
    obj.data.calc_loop_triangles()
    points = [vertex.co.copy() for vertex in obj.data.vertices]
    faces = [tuple(face.vertices) for face in obj.data.loop_triangles]
    return points, faces, BVHTree.FromPolygons(points, faces, all_triangles=True)


def sampled_deviation(original, simplified):
    """Bidirectional vertices + face-centres; reported as sampled, not Hausdorff."""
    a_points, a_faces, a_tree = original
    b_points, b_faces, b_tree = simplified
    def one_way(points, faces, target):
        maximum = 0.0
        for point in points:
            found = target.find_nearest(point)
            if found[0] is None:
                raise ValueError("LOD nearest-surface query has no geometry")
            maximum = max(maximum, float(found[3]))
        for face in faces:
            point = sum((points[i] for i in face), Vector()) / 3.0
            maximum = max(maximum, float(target.find_nearest(point)[3]))
        return maximum
    return max(one_way(a_points, a_faces, b_tree), one_way(b_points, b_faces, a_tree))


def decimate_outer(template, protected, protected_coordinates, boundary_coordinates, ratio):
    obj = template.copy()
    obj.data = template.data.copy()
    obj.name = "CoherentLODOuter"
    bpy.context.collection.objects.link(obj)
    group = obj.vertex_groups.new(name="SimplifiableOuterSurface")
    free = [v.index for v in obj.data.vertices if v.index not in protected]
    if free:
        group.add(free, 1.0, "REPLACE")
    if protected:
        group.add(sorted(protected), 0.0, "REPLACE")
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("Boundary-preserving LOD", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = ratio
    modifier.vertex_group = group.name
    modifier.vertex_group_factor = 1.0
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    coordinates = {tuple(round(v, 7) for v in vertex.co) for vertex in obj.data.vertices}
    if not protected_coordinates.issubset(coordinates):
        raise ValueError("A protected human-clearance or material-boundary vertex moved")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    resulting_boundary = {tuple(round(v, 7) for v in vertex.co)
                          for edge in bm.edges if edge.is_boundary for vertex in edge.verts}
    bm.free()
    if resulting_boundary != boundary_coordinates:
        raise ValueError("Simplification changed the actual opening boundary")
    return obj


def write_shared_material_glb(path, primitives, source_transform, near, revision):
    """Geometry only; real material slots are copied from the near mesh at runtime."""
    binary = bytearray()
    views, accessors = [], []
    def accessor(values, kind):
        values = np.asarray(values, dtype="<u4" if kind == "SCALAR" else "<f4")
        if not np.isfinite(values).all():
            raise ValueError("A derived LOD has non-finite GPU data")
        binary.extend(b"\0" * (-len(binary) % 4))
        offset = len(binary)
        raw = values.tobytes()
        binary.extend(raw)
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw),
                      "target": 34963 if kind == "SCALAR" else 34962})
        row = {"bufferView": len(views) - 1, "componentType": 5125 if kind == "SCALAR" else 5126,
               "count": len(values), "type": kind}
        if kind == "VEC3":
            row["min"], row["max"] = values.min(axis=0).tolist(), values.max(axis=0).tolist()
        accessors.append(row)
        return len(accessors) - 1
    parts = []
    for primitive in primitives:
        attributes = {name: accessor(values, "VEC%d" % np.asarray(values).shape[1])
                      for name, values in primitive["attributes"].items()}
        parts.append({"attributes": attributes, "indices": accessor(primitive["indices"], "SCALAR"),
                      "material": int(primitive["material"]), "mode": 4})
    materials = [{"name": material.get("name", "Material_%d" % i),
                  "pbrMetallicRoughness": {"baseColorFactor": [0.18, 0.24, 0.31, 1.0],
                                           "metallicFactor": 0.0, "roughnessFactor": 0.8}}
                 for i, material in enumerate(near.document["materials"])]
    document = {"asset": {"version": "2.0", "generator": "LUMO coherent opened-hull LOD authoring",
                           "extras": {"lumo_lod_family": revision}},
                "scene": 0, "scenes": [{"nodes": [0]}],
                "nodes": [{"name": "OpenedHullLOD", "mesh": 0,
                           "matrix": [float(v) for row in source_transform.transposed() for v in row]}],
                "meshes": [{"name": "OpenedHullLOD", "primitives": parts}], "materials": materials,
                "buffers": [{"byteLength": len(binary)}], "bufferViews": views, "accessors": accessors}
    encoded = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode()
    encoded += b" " * (-len(encoded) % 4)
    binary.extend(b"\0" * (-len(binary) % 4))
    output = (struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(binary))
              + struct.pack("<II", len(encoded), 0x4E4F534A) + encoded
              + struct.pack("<II", len(binary), 0x004E4942) + binary)
    path.parent.mkdir(parents=True, exist_ok=True)
    stage = path.with_suffix(".stage.glb")
    stage.write_bytes(output)
    check = StaticGLB(stage)
    if check.image_hashes() or check.document["materials"] != materials:
        raise ValueError("The derived LOD must use the near-hull material contract")
    # Inspect delivered Float32 edge coordinates, including UV/material seams.
    edges = Counter()
    for primitive in check.document["meshes"][0]["primitives"]:
        points = check.array(primitive["attributes"]["POSITION"])
        for face in check.array(primitive["indices"]).reshape(-1, 3):
            keys = [tuple(float(v) for v in points[i]) for i in face]
            if len(set(keys)) != 3:
                continue
            for a, b in zip(keys, keys[1:] + keys[:1]):
                edges[tuple(sorted((a, b)))] += 1
    open_edges = sum(count == 1 for count in edges.values())
    if open_edges:
        raise ValueError("The delivered Float32 LOD has open boundary edges: %d" % open_edges)
    stage.replace(path)
    return {"sha256": sha256(path), "bytes": path.stat().st_size, "embedded_image_sha256": [],
            "float32_open_boundary_edges": open_edges}


def build_family(root, spec, design):
    near_path = Path("assets/kart/production/meshy") / (design + ".glb")
    near = StaticGLB(root / near_path)
    authored = near.document.get("asset", {}).get("extras", {}).get("lumo_tail_passage")
    if not authored or not authored["revision"].startswith("driver_passage_"):
        raise ValueError("Coherent LODs require the actually opened near hull")
    platform = spec["platform_of"][design]
    volumes = [spec] + spec["platform_volumes"][platform]
    transform = captured_transform(spec["meshy_transforms"][design])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    template, triangles, normals, uv_count, liner, node = outer_mesh(near, transform)
    protected, protected_coordinates, boundaries = protected_vertices(template, volumes)
    original = triangle_tree(template)
    source_transform = node_transforms(near.document)[node]
    levels = []
    for level in (1, 2):
        # Account for the delivered inner skin and every rim edge, not just
        # the visible outside. Preferred counts remain visible in the report;
        # a small, explicit far-LOD allowance preserves the existing 38 mm
        # measured shape limit without moving the actual cockpit/tail opening.
        boundary_edges = mesh_topology(template)["boundary_edges"]
        outer_target = max(64, (PREFERRED_TRIANGLES[level] - 2 * boundary_edges) // 2 - 16)
        outer_ceiling = max(64, (BUDGETS[level] - 2 * boundary_edges) // 2 - 16)
        maximum_ratio = min(0.98, outer_ceiling / max(len(original[1]), 1))
        ratio = min(maximum_ratio, outer_target / max(len(original[1]), 1))
        attempts = []
        accepted = None
        for attempt in range(8):
            obj = decimate_outer(template, protected, protected_coordinates, boundaries, ratio)
            simplified = triangle_tree(obj)
            deviation = sampled_deviation(original, simplified)
            predicted_triangles = 2 * len(simplified[1]) + 2 * boundary_edges
            attempts.append({"ratio": ratio, "outer_triangles": len(simplified[1]),
                             "predicted_closed_triangles": predicted_triangles,
                             "sampled_surface_deviation_m": deviation})
            if deviation <= MAX_DEVIATION[level] and predicted_triangles <= BUDGETS[level]:
                accepted = obj
                break
            bpy.data.objects.remove(obj, do_unlink=True)
            if ratio >= maximum_ratio:
                break
            ratio = min(maximum_ratio, ratio * 1.10)
        if accepted is None:
            raise ValueError("LOD%d cannot meet both the fixed shape limit and its explicit closed-mesh budget" % level)
        before = mesh_topology(accepted)
        topology = finish_passage(accepted, [], liner, True)
        primitives, attributes = export_mesh(accepted, triangles, normals, transform, uv_count, liner)
        slots = [p["material"] for p in primitives]
        near_slots = [p["material"] for p in near.document["meshes"][near.document["nodes"][node]["mesh"]]["primitives"]]
        if slots != near_slots:
            raise ValueError("A coarse LOD lost or reordered a near material surface")
        relative = RELATIVE / "lods" / ("%s_lod%d.glb" % (design, level))
        revision = {"design": design, "level": level, "source_near_path": near_path.as_posix(),
                    "source_near_sha256": near.sha256, "source_image_sha256": near.image_hashes(),
                    "source_materials_sha256": hashlib.sha256(json.dumps(
                        near.document["materials"], sort_keys=True, separators=(",", ":")).encode()).hexdigest(),
                    "source_revision": authored["revision"], "blender": bpy.app.version_string,
                    "generator_sha256": sha256(__file__), "geometry_writer_sha256": sha256(
                        Path(__file__).with_name("build_tail_passage.py")),
                    "material_slots": slots, "shared_near_materials_required": True,
                    "sampled_surface_deviation_m": attempts[-1]["sampled_surface_deviation_m"],
                    "maximum_sampled_deviation_m": MAX_DEVIATION[level],
                    "protected_vertices": len(protected), "boundary_vertices": len(boundaries)}
        actual_triangles = sum(len(p["indices"]) // 3 for p in primitives)
        if actual_triangles > BUDGETS[level]:
            raise ValueError("The actual exported closed LOD exceeds its explicit triangle ceiling")
        revision["triangle_budget"] = BUDGETS[level]
        revision["preferred_triangle_target"] = PREFERRED_TRIANGLES[level]
        revision["boundary_edges_retained"] = boundary_edges
        output = write_shared_material_glb(root / relative, primitives, source_transform, near, revision)
        row = {**output, "path": relative.as_posix(), "level": level,
               "triangles": actual_triangles,
               "triangle_target": PREFERRED_TRIANGLES[level], "triangle_budget": BUDGETS[level],
               "preferred_triangle_target_met": actual_triangles <= PREFERRED_TRIANGLES[level], "source_outer_triangles": len(original[1]),
               "before_close": before, "closed_topology": topology, "surface_attributes": attributes,
               "attempts": attempts, "provenance": revision}
        levels.append(row)
        print(json.dumps({"design": design, "level": level, "path": str(relative),
                          "triangles": row["triangles"], "sha256": row["sha256"],
                          "deviation_m": revision["sampled_surface_deviation_m"]}), flush=True)
        bpy.data.objects.remove(accepted, do_unlink=True)
    bpy.data.objects.remove(template, do_unlink=True)
    return {"design": design, "platform": platform, "near_path": near_path.as_posix(), "near_sha256": near.sha256,
            "near_bytes": len(near.raw), "near_image_sha256": near.image_hashes(),
            "material_slots": levels[0]["provenance"]["material_slots"],
            "levels": levels, "source_revision": authored["revision"]}


def write_registry(root, families):
    path = root / RELATIVE / "lod_families.json"
    data = {"schema_version": 1, "revision": "opened_hull_coherent_lods_r02", "families": {}}
    if path.exists():
        previous = json.loads(path.read_text())
        if previous.get("revision") == data["revision"]:
            data = previous
    data["schema_version"] = 1
    for family in families:
        data["families"][family["design"]] = family
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n")
    entries = {}
    for design, family in data["families"].items():
        entries[design] = {"near_path": "res://" + family["near_path"],
            "near_sha256": family["near_sha256"], "material_slots": family["material_slots"],
            "paths": ["res://" + row["path"] for row in family["levels"]],
            "sha256": [row["sha256"] for row in family["levels"]],
            "triangles": [row["triangles"] for row in family["levels"]]}
    script = ('extends RefCounted\n## Generated coherent derivatives of the same opened near hull.\n'
              + 'const REVISION: String = ' + json.dumps(data["revision"]) + '\n'
              + 'const ENTRIES: Dictionary = ' + json.dumps(entries, indent="\t") + '\n\n'
              + 'static func for_design(design: String) -> Dictionary:\n'
              + '\treturn ENTRIES.get(design, {}).duplicate(true)\n')
    target = root / "scripts/games/kart_driver_lod_family.gd"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(script)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidate-root", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--designs", required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if bpy.app.version_string != "4.3.2":
        raise ValueError("This measured authoring path requires Blender 4.3.2")
    spec = json.loads(args.spec.read_text())
    families, failures = [], []
    for design in args.designs.split(","):
        if design not in spec["designs"]:
            raise ValueError("Unknown requested design")
        if design not in spec["meshy_transforms"]:
            continue
        try:
            families.append(build_family(args.candidate_root, spec, design))
        except Exception as error:
            failures.append({"design": design, "error": str(error)})
            print(json.dumps(failures[-1]), flush=True)
    write_registry(args.candidate_root, families)
    report = {"status": "LOD_CANDIDATES_AUTHORED_NOT_ACCEPTED" if not failures else "FAIL",
              "families": families, "failures": failures,
              "method": "Fixed opening/material boundaries and human-clearance band; measured outer-surface simplification with per-corner UV data, then a closed four-millimetre inner wall. Actual delivered triangle ceilings are 10000/6000; preferred targets remain 10000/5000. All LODs retain one common measured fit and use near-hull material instances.",
              "limits": "Surface deviation is sampled at vertices and face centres, not a conservative Hausdorff bound. Runtime body/tail/support clearance, actual material/silhouette views and device performance remain required."}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    print("[DriverLODFamily]", report["status"], len(families), flush=True)
    raise SystemExit(1 if failures else 0)


if __name__ == "__main__":
    main()
