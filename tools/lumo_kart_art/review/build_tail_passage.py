"""Author real, closed tail passages in the currently selected fleet GLBs.

blender -b -t 1 --python-exit-code 1 --python build_tail_passage.py -- \
  --source-root /path/to/unchanged/source --output-root /path/to/candidate --only comet

No character mesh, bone, material declaration or embedded image is substituted.
The clearance envelope is versioned beside the assets with its capture provenance.
"""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB

ROOT = Path(__file__).resolve().parents[3]
SPEC_PATH = Path("assets/kart/production/tail_passage/r01_clearance.json")
INNER_MATERIAL = {"name": "TailPassageInterior", "pbrMetallicRoughness": {
    "baseColorFactor": [0.028, 0.044, 0.060, 1.0], "metallicFactor": 0.08,
    "roughnessFactor": 0.68}, "doubleSided": False}
EPSILON = 1e-8
SUPPORTED_ATTRIBUTES = {"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "TEXCOORD_1"}


def captured_transform(values):
    result = Matrix((values[0:3], values[3:6], values[6:9])).transposed().to_4x4()
    result.translation = Vector(values[9:12])
    return result


def node_transforms(document):
    parents = {child: index for index, node in enumerate(document["nodes"])
               for child in node.get("children", [])}
    result = {}

    def resolve(index):
        if index in result:
            return result[index]
        node = document["nodes"][index]
        if "matrix" in node:
            values = node["matrix"]
            local = Matrix([values[i:i + 4] for i in range(0, 16, 4)]).transposed()
        else:
            q = node.get("rotation", [0, 0, 0, 1])
            local = Matrix.LocRotScale(Vector(node.get("translation", [0, 0, 0])),
                                       Quaternion((q[3], q[0], q[1], q[2])),
                                       Vector(node.get("scale", [1, 1, 1])))
        result[index] = (resolve(parents[index]) if index in parents else Matrix.Identity(4)) @ local
        return result[index]

    for index in range(len(document["nodes"])):
        resolve(index)
    return result


def split_polygon(polygon, normal, limit):
    """Split position/UV rows; retain original surface interpolation exactly."""
    inside, outside = [], []
    for index, a in enumerate(polygon):
        b = polygon[(index + 1) % len(polygon)]
        da, db = float(np.dot(normal, a[:3]) - limit), float(np.dot(normal, b[:3]) - limit)
        (inside if da <= 0.0 else outside).append(a)
        if (da < 0.0 < db) or (db < 0.0 < da):
            crossing = a + (b - a) * (da / (da - db))
            inside.append(crossing)
            outside.append(crossing)
    return inside, outside


def subtract_surface(triangle, planes):
    # Entirely outside one supporting halfspace means the triangle cannot touch
    # the convex passage. Keep it whole, including its authored UV seam.
    if any(all(np.dot(normal, p[:3]) - limit > EPSILON for p in triangle)
           for normal, limit in planes):
        return [triangle]
    remaining = triangle
    result = []
    for normal, limit in planes:
        remaining, outside = split_polygon(remaining, normal, limit)
        if len(outside) >= 3:
            result.append(outside)
        if len(remaining) < 3:
            break
    return result


def create_mesh(name, polygons, material_count, uv_count):
    vertices, faces, materials, uv_rows = [], [], [], []
    for polygon, material in polygons:
        for index in range(1, len(polygon) - 1):
            tri = [polygon[0], polygon[index], polygon[index + 1]]
            a, b, c = (Vector(row[:3]) for row in tri)
            if (b - a).cross(c - a).length_squared < 1e-18:
                continue
            start = len(vertices)
            vertices.extend(tuple(row[:3]) for row in tri)
            uv_rows.extend(row[3:] for row in tri)
            faces.append((start, start + 1, start + 2))
            materials.append(material)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for index in range(material_count):
        mesh.materials.append(bpy.data.materials.get("Material_%d" % index)
                              or bpy.data.materials.new("Material_%d" % index))
    for face, material in zip(mesh.polygons, materials):
        face.material_index = material
        face.use_smooth = True
    for channel in range(uv_count):
        layer = mesh.uv_layers.new(name="TEXCOORD_%d" % channel)
        for loop in mesh.loops:
            layer.data[loop.index].uv = uv_rows[loop.vertex_index][channel * 2:channel * 2 + 2]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-7)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-8, edges=list(bm.edges))
    # Resolve winding at original non-manifold Meshy joins before physical
    # thickness. The authored render normals are transferred from the source.
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    return obj


def mesh_topology(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    result = {"vertices": len(bm.verts), "faces": len(bm.faces),
              "boundary_edges": sum(edge.is_boundary for edge in bm.edges),
              "nonmanifold_edges": sum(not edge.is_manifold for edge in bm.edges)}
    result["irregular_edges"] = [
        {"points": [list(vertex.co) for vertex in edge.verts],
         "face_count": len(edge.link_faces),
         "face_areas": [face.calc_area() for face in edge.link_faces]}
        for edge in bm.edges if not edge.is_manifold][:12]
    bm.free()
    return result


def prepare_cutters(spec, material_count):
    result = []
    for index, volume in enumerate(spec.get("volumes", [spec])):
        # The measured operand is already indexed and closed. Expanding it to
        # separate render triangles and welding at sub-micrometre tolerance
        # can leave duplicate vertices at its elevated top plane.
        name = "DriverPassageOperand_%d" % index
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(volume["vertices"], [], volume["faces"])
        mesh.update()
        cutter = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(cutter)
        for material in range(material_count):
            mesh.materials.append(bpy.data.materials.get("Material_%d" % material)
                                  or bpy.data.materials.new("Material_%d" % material))
        for face in mesh.polygons:
            face.material_index = material_count - 1
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        topology = mesh_topology(cutter)
        if topology["boundary_edges"] or topology["nonmanifold_edges"]:
            raise ValueError("Invalid measured clearance operand: " + json.dumps(topology))
        cutter.hide_render = True
        result.append(cutter)
    return result


def separate_inner_wall_pinches(obj, liner_index, export_inverse=None):
    """Separate coincident inner-wall fans without moving the painted exterior.

    Blender's non-manifold Solidify can close a very sharp join with two
    indexed, manifold inner fans at the same coordinates. Float32 export then
    turns those into a geometric four-face edge. A 20-micrometre inward
    separation preserves the outer skin and the four-millimetre wall while
    giving each closed fan an unambiguous physical boundary.
    """
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    groups = {}
    for vertex in bm.verts:
        key = (np.asarray(tuple(export_inverse @ vertex.co), dtype="<f4").tobytes()
               if export_inverse is not None else tuple(round(float(value), 7) for value in vertex.co))
        groups.setdefault(key, []).append(vertex)
    moved = 0
    maximum = 0.0
    for group in groups.values():
        if len(group) < 2:
            continue
        directions = []
        for vertex in group:
            if any(face.material_index != liner_index for face in vertex.link_faces):
                continue
            direction = vertex.normal.copy()
            if direction.length_squared < 1e-12:
                face = max(vertex.link_faces, key=lambda face: face.calc_area(), default=None)
                if face is None:
                    raise ValueError("Isolated inner-wall vertex")
                direction = face.normal.copy()
            direction.normalize()
            # Equal directions would keep an accidental duplicate coincident.
            # Use the local fan's centre to distinguish that rare seam.
            if any(direction.dot(previous) > 0.999 for previous in directions):
                centre = sum((edge.other_vert(vertex).co for edge in vertex.link_edges), Vector()) / len(vertex.link_edges)
                alternate = centre - vertex.co
                alternate -= direction * alternate.dot(direction)
                if alternate.length_squared > 1e-12:
                    direction = (direction + alternate.normalized() * 0.25).normalized()
            directions.append(direction)
            displacement = direction * (0.00002 * (1 + len(directions) * 0.1))
            if displacement.length > 0.0001:
                raise ValueError("Inner-wall export separation exceeds 0.1 millimetres")
            vertex.co += displacement
            maximum = max(maximum, displacement.length)
            moved += 1
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return {"inner_pinch_vertices_separated": moved, "maximum_inner_separation_m": maximum}


def finish_passage(obj, cutters, liner_index, thin_panel):
    bpy.context.view_layer.objects.active = obj
    if thin_panel:
        # Clipping removes only source surface portions inside the passage.
        # A bounded inner skin closes both pre-existing open artistic panels
        # and the new rim without inferring an imaginary solid interior.
        modifier = obj.modifiers.new("Physical inner wall and closed passage rim", "SOLIDIFY")
        modifier.solidify_mode = "NON_MANIFOLD"
        modifier.nonmanifold_thickness_mode = "FIXED"
        modifier.nonmanifold_merge_threshold = 1e-7
        modifier.thickness = 0.004
        modifier.offset = -1.0
        modifier.thickness_clamp = 0.5
        modifier.use_thickness_angle_clamp = True
        modifier.use_rim = True
        modifier.material_offset = liner_index + 1
        modifier.material_offset_rim = liner_index + 1
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        inner_separation = separate_inner_wall_pinches(obj, liner_index)
    else:
        inner_separation = {"inner_pinch_vertices_separated": 0, "maximum_inner_separation_m": 0.0}
        for cutter in cutters:
            modifier = obj.modifiers.new("Physical driver passage", "BOOLEAN")
            modifier.operation = "DIFFERENCE"
            modifier.solver = "EXACT"
            modifier.use_self = True
            modifier.use_hole_tolerant = True
            modifier.object = cutter
            bpy.ops.object.modifier_apply(modifier=modifier.name)
            stage = mesh_topology(obj)
            print(json.dumps({"boolean_step": cutter.name, "boundary_edges": stage["boundary_edges"],
                              "nonmanifold_edges": stage["nonmanifold_edges"]}), flush=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[edge for edge in bm.edges if edge.is_wire], context="EDGES")
    if not thin_panel:
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-8)
        bmesh.ops.dissolve_degenerate(bm, dist=1e-8, edges=list(bm.edges))
    # Solidify creates independent closed panels at existing artistic joins.
    # Welding their shared corner afterward would create a four-face edge.
    bmesh.ops.delete(bm, geom=[edge for edge in bm.edges if edge.is_wire], context="EDGES")
    weights = bm.edges.layers.float.new("bevel_weight_edge")
    for edge in bm.edges:
        kinds = {face.material_index for face in edge.link_faces}
        edge[weights] = 1.0 if len(edge.link_faces) == 2 and liner_index in kinds and len(kinds) > 1 else 0.0
    bm.to_mesh(obj.data)
    bm.free()
    before_bevel = mesh_topology(obj)
    print(json.dumps({"before_lip_bevel": before_bevel["boundary_edges"],
                      "nonmanifold_edges": before_bevel["nonmanifold_edges"]}), flush=True)
    if not thin_panel:
        bevel = obj.modifiers.new("Rounded tail passage lip", "BEVEL")
        bevel.limit_method = "WEIGHT"
        bevel.width = 0.002
        bevel.segments = 2
        bevel.use_clamp_overlap = True
        bevel.material = liner_index
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    obj.data.update()
    status = mesh_topology(obj)
    if status["boundary_edges"] or status["nonmanifold_edges"]:
        raise ValueError("Passage has unclosed or non-manifold edges: " + json.dumps(status))
    status.update(inner_separation)
    return status


def barycentric(point, triangle):
    a, b, c = triangle
    v0, v1, v2 = b - a, c - a, point - a
    aa, ab, bb = v0.dot(v0), v0.dot(v1), v1.dot(v1)
    determinant = aa * bb - ab * ab
    if abs(determinant) < 1e-18:
        return (1.0, 0.0, 0.0)
    v = (bb * v2.dot(v0) - ab * v2.dot(v1)) / determinant
    w = (aa * v2.dot(v1) - ab * v2.dot(v0)) / determinant
    return (1.0 - v - w, v, w)


def tangents(positions, normals, uv, indices):
    faces = np.asarray(indices, dtype=int).reshape(-1, 3)
    points = positions[faces]
    coordinates = uv[faces]
    edge_a, edge_b = points[:, 1] - points[:, 0], points[:, 2] - points[:, 0]
    uv_a, uv_b = coordinates[:, 1] - coordinates[:, 0], coordinates[:, 2] - coordinates[:, 0]
    denominator = uv_a[:, 0] * uv_b[:, 1] - uv_a[:, 1] * uv_b[:, 0]
    valid = np.abs(denominator) > 1e-12
    divisor = np.where(valid, denominator, 1.0)
    sdir = (edge_a * uv_b[:, 1, None] - edge_b * uv_a[:, 1, None]) / divisor[:, None]
    tdir = (edge_b * uv_a[:, 0, None] - edge_a * uv_b[:, 0, None]) / divisor[:, None]
    sdir[~valid], tdir[~valid] = 0.0, 0.0
    tangent, bitangent = np.zeros_like(positions), np.zeros_like(positions)
    for corner in range(3):
        np.add.at(tangent, faces[:, corner], sdir)
        np.add.at(bitangent, faces[:, corner], tdir)
    tangent -= normals * (tangent * normals).sum(axis=1)[:, None]
    lengths = np.linalg.norm(tangent, axis=1)
    missing = lengths < 1e-10
    fallback = np.zeros_like(normals)
    fallback[np.arange(len(normals)), np.abs(normals).argmin(axis=1)] = 1.0
    tangent[missing] = np.cross(fallback[missing], normals[missing])
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1)[:, None], 1e-12)
    sign = np.where((np.cross(normals, tangent) * bitangent).sum(axis=1) < 0.0, -1.0, 1.0)
    return np.column_stack((tangent, sign)).astype("<f4")


def export_mesh(obj, original_triangles, original_normals, transform, uv_count, liner_index):
    quantized_separation = separate_inner_wall_pinches(obj, liner_index, transform.inverted())
    mesh = obj.data
    mesh.calc_loop_triangles()
    source_points = [point for triangle in original_triangles for point in triangle]
    source_tree = BVHTree.FromPolygons(source_points,
        [(i, i + 1, i + 2) for i in range(0, len(source_points), 3)], all_triangles=True)
    inverse = transform.inverted()
    normal_to_source = transform.to_3x3().transposed()
    groups = defaultdict(lambda: {"rows": [], "indices": [], "unique": {}})
    repaired_normals = 0
    for face in mesh.loop_triangles:
        material = face.material_index
        points = [mesh.vertices[index].co for index in face.vertices]
        normal_face = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
        nearest = source_tree.find_nearest(sum(points, Vector()) / 3.0) if material != liner_index else (None, None, None, None)
        source_face = nearest[2] if nearest[0] is not None and nearest[3] < 0.00002 else None
        group = groups[material]
        for point, loop_index in zip(points, face.loops):
            if source_face is not None:
                weights = barycentric(point, original_triangles[source_face])
                normal = sum((n * weight for n, weight in zip(original_normals[source_face], weights)), Vector()).normalized()
            else:
                normal = mesh.corner_normals[loop_index].vector.normalized()
            # Some original Meshy corners have zero normals. A source lookup
            # must not bypass the same finite geometric fallback as a new rim.
            # Positions, UVs and original material/image declarations stay exact.
            if not np.isfinite(tuple(normal)).all() or normal.length_squared < 0.5:
                normal = mesh.corner_normals[loop_index].vector.normalized()
                repaired_normals += 1
            if not np.isfinite(tuple(normal)).all() or normal.length_squared < 0.5:
                normal = normal_face
            position = inverse @ point
            normal = (normal_to_source @ normal).normalized()
            if not np.isfinite(tuple(normal)).all() or normal.length_squared < 0.5:
                raise ValueError("A delivered surface corner has no valid geometric normal")
            row = tuple(position) + tuple(normal)
            for channel in range(uv_count):
                row += tuple(mesh.uv_layers[channel].data[loop_index].uv)
            # Float32 bytes are the delivered GPU precision, and preserve hard
            # normals and UV seams while merging only identical render vertices.
            key = np.asarray(row, dtype="<f4").tobytes()
            if key not in group["unique"]:
                group["unique"][key] = len(group["rows"])
                group["rows"].append(row)
            group["indices"].append(group["unique"][key])
    output = []
    for material, group in sorted(groups.items()):
        rows = np.asarray(group["rows"], dtype="<f4")
        attributes = {"POSITION": rows[:, :3], "NORMAL": rows[:, 3:6]}
        for channel in range(uv_count):
            attributes["TEXCOORD_%d" % channel] = rows[:, 6 + channel * 2:8 + channel * 2]
        attributes["TANGENT"] = tangents(attributes["POSITION"], attributes["NORMAL"],
                                          attributes["TEXCOORD_0"], group["indices"])
        for attribute, values in attributes.items():
            if not np.isfinite(values).all():
                raise ValueError("Non-finite delivered mesh attribute: " + attribute)
        normal_lengths = np.linalg.norm(attributes["NORMAL"], axis=1)
        tangent_lengths = np.linalg.norm(attributes["TANGENT"][:, :3], axis=1)
        orthogonality = np.abs((attributes["NORMAL"] * attributes["TANGENT"][:, :3]).sum(axis=1))
        if np.any(np.abs(normal_lengths - 1.0) > 0.0001):
            raise ValueError("Delivered normals are not unit length")
        if np.any(np.abs(tangent_lengths - 1.0) > 0.0001) or np.any(orthogonality > 0.0001):
            raise ValueError("Delivered tangents do not form a valid surface frame")
        output.append({"attributes": attributes, "indices": group["indices"], "material": material})
    return output, {"quantized_inner_wall_separation": quantized_separation,
                    "repaired_source_or_generated_corner_normals": repaired_normals,
                    "finite_attributes": True, "unit_normals": True,
                    "unit_orthogonal_tangents": True}


def build_mesh(asset, mesh_index, transform, spec, thin_panel):
    mesh = asset.document["meshes"][mesh_index]
    liner_index = len(asset.document.get("materials", []))
    plane_sets = [[(np.asarray(row[:3]), row[3]) for row in volume["planes"]]
                  for volume in spec.get("volumes", [spec])]
    uv_count = 2 if any("TEXCOORD_1" in p["attributes"] for p in mesh["primitives"]) else 1
    polygons, triangles, normals = [], [], []
    normal_transform = transform.to_3x3().inverted().transposed()
    source_positions = []
    for primitive in mesh["primitives"]:
        if primitive.get("mode", 4) != 4 or primitive.get("targets") or primitive.get("extensions"):
            raise ValueError("Unexpected production mesh primitive")
        attributes = primitive["attributes"]
        if set(attributes) - SUPPORTED_ATTRIBUTES:
            raise ValueError("Unsupported production geometry attributes: " + str(set(attributes) - SUPPORTED_ATTRIBUTES))
        positions = asset.array(attributes["POSITION"])
        source_positions.extend(positions)
        transformed = [transform @ Vector(point) for point in positions]
        original_normal = asset.array(attributes["NORMAL"], normalized=True)
        transformed_normals = [(normal_transform @ Vector(normal)).normalized() for normal in original_normal]
        uv = [asset.array(attributes["TEXCOORD_%d" % channel], normalized=True)
              if "TEXCOORD_%d" % channel in attributes else np.zeros((len(positions), 2))
              for channel in range(uv_count)]
        indices = asset.array(primitive["indices"]).reshape(-1, 3).astype(int)
        for face in indices:
            points = [transformed[index] for index in face]
            triangles.append(points)
            normals.append([transformed_normals[index] for index in face])
            rows = [np.asarray(tuple(transformed[index]) + tuple(value for channel in uv for value in channel[index]))
                    for index in face]
            selected = [rows]
            if thin_panel:
                for planes in plane_sets:
                    selected = [part for polygon in selected for part in subtract_surface(polygon, planes)]
            polygons.extend((polygon, primitive["material"]) for polygon in selected)
    obj = create_mesh("TailPassage_" + str(mesh_index), polygons, liner_index + 1, uv_count)
    before = mesh_topology(obj)
    cutters = prepare_cutters(spec, liner_index + 1)
    after = finish_passage(obj, cutters, liner_index, thin_panel)
    result, attribute_report = export_mesh(obj, triangles, normals, transform, uv_count, liner_index)
    original = np.asarray(source_positions)
    generated = np.concatenate([part["attributes"]["POSITION"] for part in result])
    bound_difference = float(max(np.max(np.abs(original.min(axis=0) - generated.min(axis=0))),
                                 np.max(np.abs(original.max(axis=0) - generated.max(axis=0)))))
    # Full shell extrema determine the existing runtime fit. A material change
    # or accidentally deleted body must never be accepted as a successful hole.
    if thin_panel and bound_difference > 0.001 and not spec.get("freeze_original_fit", False):
        raise ValueError("Meshy fit bounds changed by %.6f source units" % bound_difference)
    report = {"mesh": mesh_index, "source_triangles": len(triangles),
              "output_triangles": sum(len(part["indices"]) // 3 for part in result),
              "before": before, "after": after, "source_bounds_max_change": bound_difference,
              "surface_attributes": attribute_report,
              "method": "clipped surface with bounded closed inner panel" if thin_panel else "closed solid difference"}
    bpy.data.objects.remove(obj, do_unlink=True)
    for cutter in cutters:
        bpy.data.objects.remove(cutter, do_unlink=True)
    return result, report


def original_fit_boxes(asset, source_root, design, spec):
    mesh_node = next(index for index, node in enumerate(asset.document["nodes"]) if "mesh" in node)
    mesh_index = asset.document["nodes"][mesh_node]["mesh"]
    source_points = np.concatenate([asset.array(p["attributes"]["POSITION"])
                                   for p in asset.document["meshes"][mesh_index]["primitives"]])
    low, high = source_points.min(axis=0), source_points.max(axis=0)
    source_transform = node_transforms(asset.document)[mesh_node]
    corners = np.asarray([tuple(source_transform @ Vector((x, y, z)))
                          for x in (low[0], high[0]) for y in (low[1], high[1]) for z in (low[2], high[2])])
    fleet_path = Path("assets/kart/production/fleet") / (design + ".glb")
    fleet = StaticGLB(source_root / fleet_path)
    if fleet.sha256 != spec["asset_sha256"]["res://" + fleet_path.as_posix()]:
        raise ValueError("Original fleet fit source differs from measured provenance")
    target_index = next(node["mesh"] for node in fleet.document["nodes"] if node.get("name") == "LOD0")
    target = np.concatenate([fleet.array(p["attributes"]["POSITION"])
                             for p in fleet.document["meshes"][target_index]["primitives"]])
    return {"target_min": target.min(axis=0).tolist(), "target_size": np.ptp(target, axis=0).tolist(),
            "source_min": corners.min(axis=0).tolist(), "source_size": np.ptp(corners, axis=0).tolist(),
            "original_fleet_sha256": fleet.sha256, "original_meshy_sha256": asset.sha256}


def write_runtime_fit(output_root, spec, spec_sha, results):
    path = output_root / "assets/kart/production/tail_passage/runtime_fit.json"
    registry = {"revision": spec["revision"], "spec_sha256": spec_sha, "fits": {}}
    if path.exists():
        previous = json.loads(path.read_text())
        if previous.get("spec_sha256") == spec_sha:
            registry = previous
    for row in results:
        if row.get("runtime_fit"):
            registry["fits"][Path(row["path"]).stem] = {**row["runtime_fit"], "authored_meshy_sha256": row["sha256"]}
    if not registry["fits"]:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(registry, indent=2) + "\n")
    # A preloaded GDScript data resource is exported by Godot automatically.
    # The fit owner remains kart_production_vehicle; this only provides the
    # original measured boxes so a real opening cannot resize the entire car.
    text = ('extends RefCounted\n## Generated original fit boxes for authored driver openings.\n'
            + 'const REVISION: String = ' + json.dumps(registry["revision"]) + '\n'
            + 'const ENTRIES: Dictionary = ' + json.dumps(registry["fits"], indent="\t") + '\n\n'
            + 'static func for_design(design: String) -> Dictionary:\n'
            + '\tvar entry: Dictionary = ENTRIES.get(design, {})\n'
            + '\tif entry.is_empty():\n\t\treturn {}\n'
            + '\treturn {"target_box": AABB(_vector(entry.target_min), _vector(entry.target_size)),\n'
            + '\t\t"source_box": AABB(_vector(entry.source_min), _vector(entry.source_size)), "revision": REVISION}\n\n'
            + 'static func _vector(values: Array) -> Vector3:\n'
            + '\treturn Vector3(float(values[0]), float(values[1]), float(values[2]))\n')
    script = output_root / "scripts/games/kart_driver_fit_bounds.gd"
    script.parent.mkdir(parents=True, exist_ok=True)
    script.write_text(text)


def build_asset(source_root, output_root, design, category, spec, spec_sha):
    if "platform_volumes" in spec:
        platform = spec["platform_of"][design]
        tail = {key: spec[key] for key in ("vertices", "faces", "planes")}
        spec = {**spec, "volumes": [tail] + spec["platform_volumes"][platform],
                "freeze_original_fit": category == "meshy"}
    relative = Path("assets/kart/production") / category / (design + ".glb")
    source = source_root / relative
    expected = spec["asset_sha256"].get("res://" + relative.as_posix())
    if expected is None:
        if category == "meshy" and not source.exists():
            return None
        raise ValueError("No actual capture provenance for " + relative.as_posix())
    asset = StaticGLB(source)
    existing = asset.document.get("asset", {}).get("extras", {}).get("lumo_tail_passage", {})
    generator_sha = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    writer_sha = hashlib.sha256(Path(__file__).with_name("gltf_mesh_geometry.py").read_bytes()).hexdigest()
    if (existing.get("spec_sha256") == spec_sha
            and existing.get("source_sha256") == expected
            and existing.get("generator_sha256") == generator_sha
            and existing.get("geometry_writer_sha256") == writer_sha):
        return {"path": relative.as_posix(), "status": "already_authored", "sha256": asset.sha256}
    if asset.sha256 != expected:
        raise ValueError("Original asset hash mismatch: " + str(relative))
    runtime_fit = original_fit_boxes(asset, source_root, design, spec) if spec.get("freeze_original_fit", False) else None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    transforms = node_transforms(asset.document)
    selected = {}
    for index, node in enumerate(asset.document["nodes"]):
        if "mesh" not in node:
            continue
        if category == "fleet" and node.get("name") not in ("LOD0", "LOD1", "LOD2", "ShowroomDetail"):
            continue
        selected[node["mesh"]] = transforms[index]
    if category == "meshy":
        if len(selected) != 1:
            raise ValueError("The runtime Meshy adapter requires one source shell")
        selected = {next(iter(selected)): captured_transform(spec["meshy_transforms"][design])}
    if not selected:
        raise ValueError("No production hull meshes selected")
    replacements, meshes = {}, []
    for index, transform in selected.items():
        replacements[index], report = build_mesh(asset, index, transform, spec, category == "meshy")
        meshes.append(report)
    revision = {"revision": spec["revision"], "source_sha256": asset.sha256,
                "spec_sha256": spec_sha, "panel_thickness_m": 0.004,
                "solid_rim_bevel_m": 0.002 if category == "fleet" else 0.0,
                "clearance_volumes": [volume.get("id", "tail_passage") for volume in spec.get("volumes", [spec])],
                "generator_sha256": generator_sha, "geometry_writer_sha256": writer_sha,
                "authoring_engine": "Blender " + bpy.app.version_string}
    if runtime_fit is not None:
        revision["runtime_fit"] = runtime_fit
    output = output_root / relative
    # Author to a sibling staging file. An interrupted or rejected export never
    # replaces a usable source asset.
    temporary = output.with_suffix(".tail-stage.glb")
    result = asset.write(temporary, replacements, INNER_MATERIAL, revision)
    temporary.replace(output)
    row = {"path": relative.as_posix(), "status": "authored", "source_sha256": asset.sha256,
           "sha256": result.sha256, "images_preserved_exactly": True, "materials_preserved_exactly": True,
           "meshes": meshes}
    if runtime_fit is not None:
        row["runtime_fit"] = runtime_fit
    print(json.dumps(row), flush=True)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--output-root", type=Path, default=ROOT)
    parser.add_argument("--only", action="append")
    parser.add_argument("--category", action="append", choices=("fleet", "meshy"))
    parser.add_argument("--spec", type=Path, default=ROOT / SPEC_PATH)
    parser.add_argument("--report", type=Path, default=ROOT / "evidence/quality_refresh/tail_passage_build.json")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raw = args.spec.read_bytes()
    spec = json.loads(raw)
    spec_sha = hashlib.sha256(raw).hexdigest()
    designs = args.only or spec["designs"]
    if any(design not in spec["designs"] for design in designs):
        raise ValueError("Unknown design requested")
    results, failures = [], []
    for design in designs:
        for category in args.category or ("fleet", "meshy"):
            try:
                row = build_asset(args.source_root, args.output_root, design, category, spec, spec_sha)
                if row is not None:
                    results.append(row)
            except Exception as error:
                failure = {"design": design, "category": category, "error": str(error)}
                failures.append(failure)
                print(json.dumps({"failure": failure}), flush=True)
    report = {"status": "FAIL" if failures else "ASSETS_AUTHORED_NOT_RUNTIME_ACCEPTED", "revision": spec["revision"],
              "spec_sha256": spec_sha, "blender": bpy.app.version_string, "results": results, "failures": failures,
              "remaining": "Re-import and capture the exported GLBs with the actual production adapter; check all tail poses, surfaces, contained volume and race-camera images."}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    write_runtime_fit(args.output_root, spec, spec_sha, results)
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
