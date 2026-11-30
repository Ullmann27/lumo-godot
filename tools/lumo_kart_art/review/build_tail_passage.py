"""Author real, closed tail passages in the currently selected fleet GLBs.

blender -b -t 1 --python-exit-code 1 --python build_tail_passage.py -- \
  --source-root /path/to/unchanged/source --output-root /path/to/candidate --only comet

No character mesh, bone, material declaration or embedded image is substituted.
The clearance envelope is versioned beside the assets with its capture provenance.
"""

import argparse
from collections import Counter, defaultdict
import hashlib
import json
import math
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
    # Preserve exact position connectivity before passing it to Blender. At
    # coordinates above 2 m, a 1e-7 remove_doubles search can fail to merge
    # even exactly coincident float32 positions. UVs remain per loop, so a
    # shared position never welds the separately authored UV seam.
    position_indices = {}
    for polygon, material in polygons:
        for index in range(1, len(polygon) - 1):
            tri = [polygon[0], polygon[index], polygon[index + 1]]
            a, b, c = (Vector(row[:3]) for row in tri)
            if (b - a).cross(c - a).length_squared < 1e-18:
                continue
            face = []
            for row in tri:
                position = tuple(float(value) for value in np.asarray(row[:3], dtype='<f4'))
                if position not in position_indices:
                    position_indices[position] = len(vertices)
                    vertices.append(position)
                face.append(position_indices[position])
            uv_rows.extend(row[3:] for row in tri)
            faces.append(tuple(face))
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
            layer.data[loop.index].uv = uv_rows[loop.index][channel * 2:channel * 2 + 2]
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
    """Build the measured convex solids with their proven shared indices."""
    result = []
    for index, volume in enumerate(spec.get("volumes", [spec])):
        vertices = np.asarray(volume["vertices"], dtype=float)
        faces = volume["faces"]
        if (vertices.ndim != 2 or vertices.shape[1] != 3
                or not np.isfinite(vertices).all() or len(vertices) < 4):
            raise ValueError("Invalid measured clearance vertices")
        if not faces or any(len(face) != 3 or len(set(face)) != 3
                            or any(not isinstance(i, int) or i < 0 or i >= len(vertices) for i in face)
                            for face in faces):
            raise ValueError("Invalid measured clearance face indices")
        mesh = bpy.data.meshes.new("DriverPassageOperand_%d" % index)
        mesh.from_pydata(vertices.tolist(), [], faces)
        mesh.update()
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if (any(not edge.is_manifold for edge in bm.edges)
                or any(face.calc_area() <= 1e-12 for face in bm.faces)
                or bm.calc_volume(signed=True) <= 1e-9):
            bm.free()
            bpy.data.meshes.remove(mesh)
            raise ValueError("Measured clearance operand is not a closed positive-volume solid")
        planes = np.asarray(volume["planes"], dtype=float)
        if (planes.ndim != 2 or planes.shape[1] != 4 or not np.isfinite(planes).all()
                or np.any(vertices @ planes[:, :3].T - planes[:, 3] > 2e-6)):
            bm.free()
            bpy.data.meshes.remove(mesh)
            raise ValueError("Measured clearance vertices leave their supporting planes")
        # Use the measured double-precision supporting normals for the convex
        # boundary check. A normal recalculated from a thin float32 triangle
        # amplifies sub-micrometre rounding at its distant opposite vertex.
        if any(not any(np.max(np.abs(vertices[list(face)] @ plane[:3] - plane[3])) <= 2e-6
                       for plane in planes) for face in faces):
            bm.free()
            bpy.data.meshes.remove(mesh)
            raise ValueError("Measured clearance face is not on its convex boundary")
        bm.to_mesh(mesh)
        bm.free()
        for material in range(material_count):
            mesh.materials.append(bpy.data.materials.get("Material_%d" % material)
                                  or bpy.data.materials.new("Material_%d" % material))
        for face in mesh.polygons:
            face.material_index = material_count - 1
        cutter = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(cutter)
        cutter.hide_render = True
        result.append(cutter)
    return result


def finish_passage(obj, cutters, liner_index, thin_panel, solid_rim_bevel_m=0.002):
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
    else:
        for cutter in cutters:
            modifier = obj.modifiers.new("Physical driver passage", "BOOLEAN")
            modifier.operation = "DIFFERENCE"
            modifier.solver = "EXACT"
            modifier.use_self = True
            modifier.use_hole_tolerant = True
            modifier.object = cutter
            bpy.ops.object.modifier_apply(modifier=modifier.name)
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
    if not thin_panel and solid_rim_bevel_m > 0.0:
        bevel = obj.modifiers.new("Rounded tail passage lip", "BEVEL")
        bevel.limit_method = "WEIGHT"
        bevel.width = solid_rim_bevel_m
        bevel.segments = 2
        bevel.use_clamp_overlap = True
        bevel.material = liner_index
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    obj.data.update()
    status = mesh_topology(obj)
    if status["boundary_edges"] or status["nonmanifold_edges"]:
        raise ValueError("Passage has unclosed or non-manifold edges: " + json.dumps(status))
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


def orient_surface_from_source(obj, original_triangles, original_normals, require_source_surface):
    """Orient a thin exterior towards its authored render-normal field.

    The original Meshy surface is double-sided and contains open panel joins.
    Generic face-normal propagation can turn a patch inward; solidifying that
    patch would put the dark inner wall in front of the unchanged paint.
    Source normals determine the exterior side before any thickness is added.
    """
    points = [point for triangle in original_triangles for point in triangle]
    reference = BVHTree.FromPolygons(points,
        [(i, i + 1, i + 2) for i in range(0, len(points), 3)], all_triangles=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    flipped, normal_fallbacks, maximum_distance, maximum_vertex_distance = 0, 0, 0.0, 0.0
    if require_source_surface:
        for vertex in bm.verts:
            location, _, _, distance = reference.find_nearest(vertex.co)
            if location is None or distance > 0.00002:
                bm.free()
                raise ValueError("The close exterior vertex moved off its original surface")
            maximum_vertex_distance = max(maximum_vertex_distance, float(distance))
    for face in bm.faces:
        location, _, source_face, distance = reference.find_nearest(face.calc_center_median())
        if location is None:
            bm.free()
            raise ValueError("A thin panel has no original exterior reference")
        maximum_distance = max(maximum_distance, float(distance))
        weights = barycentric(location, original_triangles[source_face])
        normal = sum((value * weight for value, weight in
                      zip(original_normals[source_face], weights)), Vector()).normalized()
        if normal.length_squared < 0.5:
            a, b, c = original_triangles[source_face]
            normal = (b - a).cross(c - a).normalized()
            normal_fallbacks += 1
            if normal.length_squared < 0.5:
                bm.free()
                raise ValueError("The original exterior has neither a normal nor a geometric orientation")
        if face.normal.dot(normal) < -1e-6:
            face.normal_flip()
            flipped += 1
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return {"reference": "unchanged original render normals", "faces_reoriented": flipped,
            "original_geometric_normal_fallbacks": normal_fallbacks,
            "maximum_reference_distance_m": maximum_distance,
            "maximum_original_vertex_distance_m": maximum_vertex_distance,
            "close_source_surface_required": require_source_surface}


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


def repair_collinear_export_faces(bm):
    """Retriangulate a zero-area lip without moving or deleting its corners.

    A Boolean can leave a redundant corner on an existing triangle edge.
    Blender's constrained triangulation then emits a collinear triangle beside
    that edge. Rotating its longest shared diagonal splits the neighbouring
    real triangle at the redundant corner. The covered surface is identical;
    the neighbour supplies its original affine UV field to both new triangles.
    Material boundaries and genuinely non-collinear slivers remain errors.
    """
    uv_layers = list(bm.loops.layers.uv.values())

    def delivered_area(face):
        if len(face.verts) != 3:
            raise ValueError("Export repair requires triangulated faces")
        points = np.asarray([tuple(vertex.co) for vertex in face.verts], dtype="<f4")
        return float(np.linalg.norm(np.cross(points[1] - points[0], points[2] - points[0])) * 0.5)

    repaired = 0
    while True:
        face = next((item for item in bm.faces if delivered_area(item) <= 1e-14), None)
        if face is None:
            return repaired
        choice = None
        for edge in sorted(face.edges, key=lambda item: item.calc_length(), reverse=True):
            if len(edge.link_faces) != 2:
                continue
            neighbour = next(item for item in edge.link_faces if item != face)
            if neighbour.material_index != face.material_index or delivered_area(neighbour) <= 1e-14:
                continue
            a, c = edge.verts
            b = next(vertex for vertex in face.verts if vertex not in edge.verts)
            pa, pb, pc = (np.asarray(tuple(vertex.co), dtype=float) for vertex in (a, b, c))
            direction = pc - pa
            length_squared = float(direction @ direction)
            if length_squared <= 1e-20:
                continue
            fraction = float((pb - pa) @ direction / length_squared)
            if not 0.0 < fraction < 1.0 or np.linalg.norm(pb - (pa + fraction * direction)) > 1e-9:
                continue
            d = next(vertex for vertex in neighbour.verts if vertex not in edge.verts)
            if any(item.other_vert(b) == d for item in b.link_edges):
                continue
            fields = {loop.vert: [loop[layer].uv.copy() for layer in uv_layers]
                      for loop in neighbour.loops}
            fields[b] = [first.lerp(last, fraction) for first, last in zip(fields[a], fields[c])]
            choice = edge, neighbour.material_index, fields
            break
        if choice is None:
            raise ValueError("A degenerate export triangle has no source-preserving collinear edge repair")
        edge, material, fields = choice
        rotated = bmesh.ops.rotate_edges(bm, edges=[edge], use_ccw=False)["edges"]
        if len(rotated) != 1 or len(rotated[0].link_faces) != 2:
            raise ValueError("Collinear export repair did not retain its two-face diagonal")
        for triangle in rotated[0].link_faces:
            if len(triangle.verts) != 3 or delivered_area(triangle) <= 1e-14:
                raise ValueError("Collinear export repair failed to produce two positive-area triangles")
            triangle.material_index = material
            for loop in triangle.loops:
                for layer, value in zip(uv_layers, fields[loop.vert]):
                    loop[layer].uv = value
        repaired += 1
        if repaired > len(bm.faces):
            raise ValueError("Collinear export repair did not converge")


def export_mesh(obj, original_triangles, original_normals, transform, uv_count, liner_index):
    mesh = obj.data
    # Boolean geometry is evaluated in common vehicle coordinates. Returning
    # it to the original GLB's float32 coordinates can collapse a sub-ULP lip
    # triangle. Clean and triangulate in the delivered coordinate system,
    # before computing render vertices; never silently emit a zero-area face.
    mesh.transform(transform.inverted())
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-8, edges=list(bm.edges))
    bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method="BEAUTY", ngon_method="BEAUTY")
    obj["export_collinear_edge_rotations"] = repair_collinear_export_faces(bm)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    status = mesh_topology(obj)
    if status["boundary_edges"] or status["nonmanifold_edges"]:
        raise ValueError("Export-coordinate cleanup opened a physical panel: " + json.dumps(status))
    mesh.calc_loop_triangles()
    source_points = [point for triangle in original_triangles for point in triangle]
    source_tree = BVHTree.FromPolygons(source_points,
        [(i, i + 1, i + 2) for i in range(0, len(source_points), 3)], all_triangles=True)
    normal_to_source = transform.to_3x3().transposed()
    normal_to_vehicle = transform.to_3x3().inverted().transposed()
    groups = defaultdict(lambda: {"rows": [], "indices": [], "unique": {}})
    for face in mesh.loop_triangles:
        material = face.material_index
        local_points = [mesh.vertices[index].co for index in face.vertices]
        points = [transform @ point for point in local_points]
        normal_face = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
        nearest = source_tree.find_nearest(sum(points, Vector()) / 3.0) if material != liner_index else (None, None, None, None)
        source_face = nearest[2] if nearest[0] is not None and nearest[3] < 0.00002 else None
        group = groups[material]
        for position, point, loop_index in zip(local_points, points, face.loops):
            if source_face is not None:
                weights = barycentric(point, original_triangles[source_face])
                normal = sum((n * weight for n, weight in zip(original_normals[source_face], weights)), Vector()).normalized()
                if normal.length_squared < 0.5:
                    normal = (normal_to_vehicle @ mesh.corner_normals[loop_index].vector).normalized()
            else:
                normal = (normal_to_vehicle @ mesh.corner_normals[loop_index].vector).normalized()
            if normal.length_squared < 0.5:
                normal = normal_face
            normal = (normal_to_source @ normal).normalized()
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
        output.append({"attributes": attributes, "indices": group["indices"], "material": material})
    return output


def build_mesh(asset, mesh_index, transform, spec, thin_panel,
               precollapse_ratio=1.0, bounds_tolerance=0.001, solid_rim_bevel_m=0.002,
               bounds_tolerance_m=None):
    if not math.isfinite(precollapse_ratio) or not 0.0 < precollapse_ratio <= 1.0:
        raise ValueError("Surface precollapse ratio must be finite and in (0, 1]")
    mesh = asset.document["meshes"][mesh_index]
    liner_index = max(1, len(asset.document.get("materials", [])))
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
            if thin_panel and precollapse_ratio >= 1.0:
                for planes in plane_sets:
                    selected = [part for polygon in selected for part in subtract_surface(polygon, planes)]
            polygons.extend((polygon, primitive.get("material", 0)) for polygon in selected)
    protected_reduction = None
    if precollapse_ratio < 1.0:
        if not thin_panel or not 0.0 < precollapse_ratio < 1.0:
            raise ValueError("Surface precollapse requires a bounded thin-panel ratio")
        reduced = create_mesh("UnchangedSourceReduction", polygons, liner_index + 1, uv_count)
        bpy.context.view_layer.objects.active = reduced
        source_vertices = np.asarray([tuple(vertex.co) for vertex in reduced.data.vertices])
        directions = np.asarray([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1)
                                 for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)], dtype=float)
        directions /= np.linalg.norm(directions, axis=1)[:, None]
        support = source_vertices @ directions.T
        protected = sorted(set(int(index) for index in support.argmax(axis=0)))
        group = reduced.vertex_groups.new(name="RetainedHullSilhouette")
        group.add(list(range(len(source_vertices))), 1.0, "REPLACE")
        group.add(protected, 0.0, "REPLACE")
        decimate = reduced.modifiers.new("Bounded exterior distance reduction", "DECIMATE")
        decimate.decimate_type = "COLLAPSE"
        decimate.ratio = precollapse_ratio
        decimate.use_collapse_triangulate = True
        decimate.vertex_group = group.name
        decimate.vertex_group_factor = 1.0
        bpy.ops.object.modifier_apply(modifier=decimate.name)
        reduced_vertices = np.asarray([tuple(vertex.co) for vertex in reduced.data.vertices])
        support_change = float(np.max(np.abs(support.max(axis=0)
                                            - (reduced_vertices @ directions.T).max(axis=0))))
        if support_change > 2e-6:
            raise ValueError("Distance reduction moved a protected silhouette support by %.9f m" % support_change)
        protected_reduction = {"directions": len(directions), "protected_source_vertices": len(protected),
                               "maximum_support_change_m": support_change, "maximum_allowed_m": 2e-6}
        reduced.vertex_groups.remove(group)
        reduced.data.calc_loop_triangles()
        polygons = []
        for triangle in reduced.data.loop_triangles:
            rows = []
            for vertex, loop in zip(triangle.vertices, triangle.loops):
                row = tuple(reduced.data.vertices[vertex].co)
                for channel in range(uv_count):
                    row += tuple(reduced.data.uv_layers[channel].data[loop].uv)
                rows.append(np.asarray(row))
            selected = [rows]
            for planes in plane_sets:
                selected = [part for polygon in selected for part in subtract_surface(polygon, planes)]
            polygons.extend((polygon, triangle.material_index) for polygon in selected)
        bpy.data.objects.remove(reduced, do_unlink=True)
    obj = create_mesh("TailPassage_" + str(mesh_index), polygons, liner_index + 1, uv_count)
    orientation = (orient_surface_from_source(obj, triangles, normals, precollapse_ratio >= 1.0)
                   if thin_panel else None)
    before = mesh_topology(obj)
    cutters = prepare_cutters(spec, liner_index + 1)
    after = finish_passage(obj, cutters, liner_index, thin_panel, solid_rim_bevel_m)
    result = export_mesh(obj, triangles, normals, transform, uv_count, liner_index)
    original = np.asarray(source_positions)
    generated = np.concatenate([part["attributes"]["POSITION"] for part in result])
    bound_changes = np.maximum(np.abs(original.min(axis=0) - generated.min(axis=0)),
                               np.abs(original.max(axis=0) - generated.max(axis=0)))
    bound_difference = float(bound_changes.max())
    vehicle_bound_changes = np.abs(np.asarray(transform.to_3x3())) @ bound_changes
    # Full shell extrema determine the existing runtime fit. A material change
    # or accidentally deleted body must never be accepted as a successful hole.
    if thin_panel:
        if bounds_tolerance_m is None and bound_difference > bounds_tolerance:
            raise ValueError("Meshy fit bounds changed by %.6f source units; vehicle axes m=%s" %
                             (bound_difference, vehicle_bound_changes.tolist()))
        if bounds_tolerance_m is not None and vehicle_bound_changes.max() > bounds_tolerance_m:
            raise ValueError("Meshy outer envelope changed beyond %.6f m: %s" %
                             (bounds_tolerance_m, vehicle_bound_changes.tolist()))
    report = {"mesh": mesh_index, "source_triangles": len(triangles),
              "output_triangles": sum(len(part["indices"]) // 3 for part in result),
              "before": before, "after": after, "source_bounds_max_change": bound_difference,
              "export_topology": mesh_topology(obj),
              "export_collinear_edge_rotations": int(obj.get("export_collinear_edge_rotations", 0)),
              "protected_reduction": protected_reduction,
              "surface_orientation": orientation,
              "vehicle_bounds_axis_change_m": vehicle_bound_changes.tolist(),
              "original_source_min": original.min(axis=0).tolist(),
              "original_source_max": original.max(axis=0).tolist(),
              "generated_source_min": generated.min(axis=0).tolist(),
              "generated_source_max": generated.max(axis=0).tolist(),
              "surface_precollapse_ratio": precollapse_ratio,
              "solid_rim_bevel_m": solid_rim_bevel_m if not thin_panel else 0.0,
              "method": "clipped surface with bounded closed inner panel" if thin_panel else "closed solid difference"}
    bpy.data.objects.remove(obj, do_unlink=True)
    for cutter in cutters:
        bpy.data.objects.remove(cutter, do_unlink=True)
    return result, report


def authored_components(asset, mesh_index):
    """Separate authored solids from open panels without joining touching shells.

    A far LOD can contain genuine, single-sided grille panels alongside closed
    body parts. Feeding that mixture to a solid Boolean with self-intersection
    handling corrupts otherwise valid shells. UV/render seams are welded only
    for this topology classification; delivered attributes stay independent.
    """
    primitives = asset.document["meshes"][mesh_index]["primitives"]
    positions, faces, references, unique = [], [], [], {}
    for primitive_index, primitive in enumerate(primitives):
        if primitive.get("mode", 4) != 4:
            raise ValueError("Authored component is not a triangle primitive")
        points = asset.array(primitive["attributes"]["POSITION"])
        if not np.isfinite(points).all():
            raise ValueError("Non-finite authored component position")
        welded = []
        for point in points:
            key = tuple(float(value) for value in np.asarray(point, dtype="<f4"))
            if key not in unique:
                unique[key] = len(positions)
                positions.append(key)
            welded.append(unique[key])
        indices = asset.array(primitive["indices"]).reshape(-1, 3).astype(int)
        for face_index, face in enumerate(indices):
            if np.any(face < 0) or np.any(face >= len(points)):
                raise ValueError("Out-of-range authored component index")
            ids = tuple(welded[index] for index in face)
            triangle = np.asarray([positions[index] for index in ids])
            area = np.linalg.norm(np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])) * 0.5
            if len(set(ids)) != 3 or area <= 1e-14:
                raise ValueError("Degenerate authored component triangle")
            faces.append(ids)
            references.append((primitive_index, face_index))
    parent = list(range(len(faces)))

    def root(index):
        while parent[index] != index:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    edges = defaultdict(list)
    for index, face in enumerate(faces):
        for a, b in zip(face, face[1:] + face[:1]):
            edges[tuple(sorted((a, b)))].append(index)
    for linked in edges.values():
        if len(linked) == 2:
            parent[root(linked[1])] = root(linked[0])
    groups = defaultdict(list)
    for index in range(len(faces)):
        groups[root(index)].append(index)
    boundaries = defaultdict(list)
    for edge, linked in edges.items():
        counts = Counter(root(index) for index in linked)
        for group, count in counts.items():
            if count == 2:
                continue
            if count != 1 or len(linked) != 1:
                raise ValueError("Authored source has a non-manifold component junction")
            boundaries[group].append(edge)
    result = []
    for group, indices in sorted(groups.items(), key=lambda item: min(item[1])):
        boundary = boundaries[group]
        if boundary:
            degrees = Counter(vertex for edge in boundary for vertex in edge)
            if any(count != 2 for count in degrees.values()):
                raise ValueError("Authored open panel has a branched boundary")
        result.append({"references": [references[index] for index in indices],
                       "source_triangles": len(indices), "closed": not boundary,
                       "boundary_edges": len(boundary)})
    if not result:
        raise ValueError("Authored source has no nondegenerate components")
    return result


class _AuthoredMeshSubset:
    """An immutable accessor view over selected original component triangles."""

    def __init__(self, source, mesh_index, references):
        self.document = {"materials": source.document.get("materials", []),
                         "meshes": [{"primitives": []}]}
        self.arrays = []
        selected = defaultdict(list)
        for primitive, face in references:
            selected[primitive].append(face)
        for primitive_index, face_indices in sorted(selected.items()):
            original = source.document["meshes"][mesh_index]["primitives"][primitive_index]
            indices = source.array(original["indices"]).reshape(-1, 3).astype(int)[face_indices]
            used, inverse = np.unique(indices.reshape(-1), return_inverse=True)
            attributes = {}
            for name, accessor in original["attributes"].items():
                attributes[name] = len(self.arrays)
                self.arrays.append(source.array(accessor, normalized=name != "POSITION")[used])
            index_accessor = len(self.arrays)
            self.arrays.append(inverse.astype("<u4"))
            self.document["meshes"][0]["primitives"].append(
                {**original, "attributes": attributes, "indices": index_accessor})

    def array(self, accessor, normalized=False):
        return self.arrays[accessor]


def separated_from_clearance(points, spec):
    """Prove a source component is outside every measured convex operand.

    One supporting plane separating all component vertices also separates
    their convex hull, including every triangle and any enclosed solid.
    Absence of this sufficient witness never means that a part is unaffected.
    """
    witnesses = []
    for volume_index, volume in enumerate(spec.get("volumes", [spec])):
        planes = np.asarray(volume["planes"], dtype=float)
        distances = points @ planes[:, :3].T - planes[:, 3]
        minimum = distances.min(axis=0)
        plane_index = int(np.argmax(minimum))
        if minimum[plane_index] <= EPSILON:
            return None
        witnesses.append({"volume": volume_index, "plane": plane_index,
                          "minimum_signed_distance_m": float(minimum[plane_index])})
    return witnesses


def unchanged_component_parts(subset):
    """Retain all supplied render values and triangles of an untouched part.

    Generate a tangent only when the original has none, matching the derived
    primitives' rendering layout without reorienting or rebuilding the source.
    """
    parts = []
    for primitive in subset.document["meshes"][0]["primitives"]:
        if primitive.get("mode", 4) != 4 or primitive.get("targets") or primitive.get("extensions"):
            raise ValueError("Unexpected untouched production mesh primitive")
        attributes = primitive["attributes"]
        if set(attributes) - SUPPORTED_ATTRIBUTES:
            raise ValueError("Unsupported untouched production geometry attributes")
        values = {name: subset.array(accessor).copy() for name, accessor in attributes.items()}
        indices = subset.array(primitive["indices"]).reshape(-1).copy()
        if "TANGENT" not in values:
            values["TANGENT"] = tangents(values["POSITION"], values["NORMAL"],
                                          values["TEXCOORD_0"], indices)
        parts.append({"material": primitive.get("material", 0),
                      "attributes": values, "indices": indices})
    return parts


def strict_export_components(parts):
    """Apply the unmodified runtime verifier to delivered float32 triangles."""
    from verify_tail_fleet import components as verified_components

    points, faces = [], []
    for part in parts:
        offset = len(points)
        points.extend(Vector(point) for point in np.asarray(part["attributes"]["POSITION"], dtype="<f4"))
        faces.extend(tuple(int(index) + offset for index in face)
                     for face in np.asarray(part["indices"]).reshape(-1, 3))
    result = verified_components(points, faces)
    opened = [row for row in result if not row["closed"]]
    if not result or opened:
        raise ValueError("Delivered authored geometry fails the unchanged component verifier: "
                         + json.dumps({"components": len(result), "open_components": len(opened),
                                       "open_triangle_counts": [len(row["faces"]) for row in opened]}))
    return {"components": len(result), "open_components": 0,
            "verifier_sha256": hashlib.sha256(Path(__file__).with_name("verify_tail_fleet.py").read_bytes()).hexdigest()}


def build_authored_components(asset, mesh_index, transform, spec, solid_rim_bevel_m=0.002):
    """Jointly cut affected solids; preserve separated parts and close panels.

    This is candidate authoring, not production registration. The unchanged
    source, the 4-mm bounded inner-panel recipe and every component's strict
    closure checks are recorded. An open input never enters a solid Boolean.
    Overlapping solids must share one difference operation, otherwise their
    identical new cap faces create non-manifold exported component junctions.
    """
    components = authored_components(asset, mesh_index)
    groups, reports = {}, []
    original_positions, affected, separated, panels = [], [], [], []
    for component_index, component in enumerate(components):
        subset = _AuthoredMeshSubset(asset, mesh_index, component["references"])
        component_positions = []
        for primitive in subset.document["meshes"][0]["primitives"]:
            component_positions.extend(subset.array(primitive["attributes"]["POSITION"]))
        original_positions.extend(component_positions)
        points = np.asarray([tuple(transform @ Vector(point)) for point in component_positions])
        containing_volume = None
        for volume_index, volume in enumerate(spec.get("volumes", [spec])):
            planes = np.asarray(volume["planes"])
            if np.all(points @ planes[:, :3].T - planes[:, 3] <= 0.0):
                containing_volume = volume_index
                break
        if containing_volume is not None:
            # A convex cutter containing every original vertex contains every
            # triangle and the whole solid. Its empty difference is expected,
            # and this proof prevents unexplained deletion of a source part.
            reports.append({"component": component_index, "source_closed": component["closed"],
                            "source_boundary_edges": component["boundary_edges"],
                            "source_triangles": component["source_triangles"], "output_triangles": 0,
                            "fully_containing_clearance_volume": containing_volume,
                            "method": "complete source component inside one convex clearance volume"})
            continue
        witness = separated_from_clearance(points, spec) if component["closed"] else None
        selected = {"index": component_index, "source": component, "subset": subset}
        if witness is not None:
            selected["separation_witnesses"] = witness
            separated.append(selected)
        elif component["closed"]:
            affected.append(selected)
        else:
            panels.append(selected)

    batches = []
    if affected:
        subset = _AuthoredMeshSubset(asset, mesh_index,
            [reference for item in affected for reference in item["source"]["references"]])
        parts, report = build_mesh(subset, 0, transform, spec, False,
                                   solid_rim_bevel_m=solid_rim_bevel_m)
        report.update({"source_components": [item["index"] for item in affected],
                       "source_closed": True, "source_boundary_edges": 0,
                       "bounded_inner_panel_thickness_m": 0.0,
                       "method": "joint difference of affected original closed solids"})
        reports.append(report)
        batches.append(parts)
    for item in separated:
        component = item["source"]
        parts = unchanged_component_parts(item["subset"])
        reports.append({"component": item["index"], "source_closed": True,
                        "source_boundary_edges": 0,
                        "source_triangles": component["source_triangles"],
                        "output_triangles": sum(len(part["indices"]) // 3 for part in parts),
                        "separation_witnesses": item["separation_witnesses"],
                        "supplied_render_attributes_preserved": True,
                        "method": "unchanged original component with convex separation proof"})
        batches.append(parts)
    for item in panels:
        component, component_index = item["source"], item["index"]
        try:
            parts, report = build_mesh(item["subset"], 0, transform, spec, True,
                                       solid_rim_bevel_m=0.0, bounds_tolerance_m=0.0041)
        except ValueError as error:
            raise ValueError("Authored component %d (open panel): %s" % (component_index, error)) from error
        report.update({"component": component_index, "source_closed": False,
                       "source_boundary_edges": component["boundary_edges"],
                       "bounded_inner_panel_thickness_m": 0.004})
        reports.append(report)
        batches.append(parts)
    for parts in batches:
        for part in parts:
            key = (part["material"], tuple(sorted(part["attributes"])))
            if key not in groups:
                groups[key] = {"material": part["material"],
                               "attributes": {name: [] for name in part["attributes"]},
                               "indices": [], "vertices": 0}
            group = groups[key]
            group["indices"].extend(int(index) + group["vertices"] for index in part["indices"])
            for name, values in part["attributes"].items():
                group["attributes"][name].append(values)
            group["vertices"] += len(part["attributes"]["POSITION"])
    if not groups:
        raise ValueError("Clearance would remove the complete authored hull")
    output = [{"material": group["material"], "indices": group["indices"],
               "attributes": {name: np.concatenate(values) for name, values in group["attributes"].items()}}
              for _, group in sorted(groups.items())]
    original = np.asarray(original_positions)
    generated = np.concatenate([part["attributes"]["POSITION"] for part in output])
    bound_changes = np.maximum(np.abs(original.min(axis=0) - generated.min(axis=0)),
                               np.abs(original.max(axis=0) - generated.max(axis=0)))
    vehicle_changes = np.abs(np.asarray(transform.to_3x3())) @ bound_changes
    original_vehicle = np.asarray([tuple(transform @ Vector(point)) for point in original])
    generated_vehicle = np.asarray([tuple(transform @ Vector(point)) for point in generated])
    original_low, original_high = original_vehicle.min(axis=0), original_vehicle.max(axis=0)
    generated_low, generated_high = generated_vehicle.min(axis=0), generated_vehicle.max(axis=0)
    expansion = np.maximum(original_low - generated_low, generated_high - original_high)
    if expansion.max() > 2e-6:
        raise ValueError("Component authoring expanded the original outer fit bounds: %s" % expansion.tolist())
    # Removing a seat top actually intersecting the measured driver can shrink
    # that axis. Do not substitute a looser centimetre tolerance: prove every
    # removed extent came from the measured clearance, and protect all other
    # original vertices. The runtime retains the original authored transform.
    inside_clearance = np.zeros(len(original_vehicle), dtype=bool)
    for volume in spec.get("volumes", [spec]):
        planes = np.asarray(volume["planes"])
        inside_clearance |= np.all(original_vehicle @ planes[:, :3].T - planes[:, 3] <= EPSILON, axis=1)
    outside_generated_bounds = np.any((original_vehicle < generated_low - 2e-6)
                                      | (original_vehicle > generated_high + 2e-6), axis=1)
    if np.any(outside_generated_bounds & ~inside_clearance):
        raise ValueError("Component authoring removed original bounds outside the measured clearance")
    strict_topology = strict_export_components(output)
    return output, {"mesh": mesh_index, "source_triangles": sum(row["source_triangles"] for row in components),
                    "output_triangles": sum(len(part["indices"]) // 3 for part in output),
                    "source_closed_components": sum(row["closed"] for row in components),
                    "source_open_panels": sum(not row["closed"] for row in components),
                    "jointly_cut_original_closed_components": len(affected),
                    "unchanged_separated_components": len(separated),
                    "strict_export_topology": strict_topology,
                    "vehicle_bounds_axis_change_m": vehicle_changes.tolist(),
                    "maximum_unaffected_outer_fit_change_m": 2e-6,
                    "removed_extent_vertices_inside_measured_clearance": int(outside_generated_bounds.sum()),
                    "original_vehicle_bounds": [original_low.tolist(), original_high.tolist()],
                    "generated_vehicle_bounds": [generated_low.tolist(), generated_high.tolist()],
                    "components": reports,
                    "method": "joint affected solids; proven unchanged separated parts; bounded original open-panel inner wall"}


def build_asset(source_root, output_root, design, category, spec, spec_sha):
    if "platform_volumes" in spec:
        tail = {key: spec[key] for key in ("vertices", "faces", "planes")}
        spec = {**spec, "volumes": [tail] + spec["platform_volumes"][spec["platform_of"][design]]}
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
    output = output_root / relative
    # Author to a sibling staging file. An interrupted or rejected export never
    # replaces a usable source asset.
    temporary = output.with_suffix(".tail-stage.glb")
    result = asset.write(temporary, replacements, INNER_MATERIAL, revision)
    temporary.replace(output)
    row = {"path": relative.as_posix(), "status": "authored", "source_sha256": asset.sha256,
           "sha256": result.sha256, "images_preserved_exactly": True, "materials_preserved_exactly": True,
           "meshes": meshes}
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
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
