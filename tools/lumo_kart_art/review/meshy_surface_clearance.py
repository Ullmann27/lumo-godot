"""Cut measured driver spaces from authored art surfaces without thickening them.

The outer paint stays on its exact source triangles, with interpolated source
UVs and normals. A small physical return is added only at a newly cut edge.
Historical open art boundaries are retained; this recipe does not claim that
an artist's thin surface is a closed solid. Its delivered face/edge provenance
is intended for independent source-area, convex-space and full-skin checks.

This module uses NumPy only, so a surface candidate never needs a Blender
import/export or a material-changing remesh.
"""

import numpy as np


SCHEMA = "meshy-source-surface-and-cut-rim-v1"
RIM_WIDTH_M = 0.004
RIM_CLIP_ROUNDING_M = 1e-7
FLOAT32_AREA_MIN = 1e-14
SUPPORTED_ATTRIBUTES = {"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "TEXCOORD_1"}


def transform_matrix(values):
    values = np.asarray(values, dtype=float)
    if values.shape == (4, 4):
        result = values.copy()
    elif values.shape == (12,):
        result = np.eye(4)
        result[:3, :3] = values[:9].reshape(3, 3).T
        result[:3, 3] = values[9:]
    else:
        raise ValueError("Expected a finite original-fit transform")
    if (not np.isfinite(result).all() or abs(np.linalg.det(result[:3, :3])) < 1e-12
            or np.max(np.abs(result[3] - [0, 0, 0, 1])) > 1e-12):
        raise ValueError("The original-fit transform is singular or not affine")
    return result


def split_polygon(polygon, normal, limit):
    """Split affine rows; columns after position retain their interpolation."""
    inside, outside = [], []
    for index, first in enumerate(polygon):
        second = polygon[(index + 1) % len(polygon)]
        a = float(first[:3] @ normal - limit)
        b = float(second[:3] @ normal - limit)
        if a <= 0.0:
            inside.append(first)
        if a >= 0.0:
            outside.append(first)
        if a < 0.0 < b or b < 0.0 < a:
            intersection = first + (second - first) * (a / (a - b))
            inside.append(intersection)
            outside.append(intersection)
    return inside, outside


def subtract_convex(polygon, planes):
    if len(polygon) < 3:
        return []
    positions = np.asarray(polygon)[:, :3]
    distances = positions @ planes[:, :3].T - planes[:, 3]
    if np.any(np.all(distances >= 0.0, axis=0)):
        return [polygon]
    if np.all(distances <= 0.0):
        return []
    result, remaining = [], polygon
    for plane in planes:
        remaining, outside = split_polygon(remaining, plane[:3], plane[3])
        if len(outside) >= 3:
            result.append(outside)
        if len(remaining) < 3:
            break
    return result


def subtract_volumes(polygon, volumes):
    remaining = [polygon]
    for planes in volumes:
        remaining = [part for candidate in remaining for part in subtract_convex(candidate, planes)]
        if not remaining:
            break
    return remaining


def segment_on_convex_boundary(first, second, planes, plane_index):
    """Return only the segment lying on a real bounded convex face.

    A clipping partition also extends past a cutter. Checking all its other
    halfspaces prevents those artificial partition edges becoming body trim.
    """
    plane = planes[plane_index]
    if max(abs(float(point[:3] @ plane[:3] - plane[3])) for point in (first, second)) > 2e-9:
        return None
    low, high = 0.0, 1.0
    direction = second[:3] - first[:3]
    for index, boundary in enumerate(planes):
        if index == plane_index:
            continue
        start = float(first[:3] @ boundary[:3] - boundary[3])
        slope = float(direction @ boundary[:3])
        if abs(slope) < 1e-14:
            if start > 2e-9:
                return None
            continue
        crossing = -start / slope
        if slope > 0:
            high = min(high, crossing)
        else:
            low = max(low, crossing)
        if high <= low:
            return None
    if high - low <= 1e-10:
        return None
    a = first + (second - first) * max(0.0, low)
    b = first + (second - first) * min(1.0, high)
    return None if np.linalg.norm(b[:3] - a[:3]) <= 1e-8 else (a, b)


def triangle_area(triangle):
    triangle = np.asarray(triangle, dtype=float)
    return float(np.linalg.norm(np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])) * 0.5)


def polygon_area(polygon):
    return sum(triangle_area([polygon[0][:3], polygon[index][:3], polygon[index + 1][:3]])
               for index in range(1, len(polygon) - 1))


def normalize(values, fallback):
    values = np.asarray(values, dtype=float)
    length = np.linalg.norm(values, axis=-1, keepdims=True)
    return np.where(length > 1e-12, values / np.maximum(length, 1e-12), fallback)


def render_tangents(positions, normals, uv, indices):
    faces = np.asarray(indices, dtype=int).reshape(-1, 3)
    points, coordinates = positions[faces], uv[faces]
    a, b = points[:, 1] - points[:, 0], points[:, 2] - points[:, 0]
    u, v = coordinates[:, 1] - coordinates[:, 0], coordinates[:, 2] - coordinates[:, 0]
    denominator = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    valid = np.abs(denominator) > 1e-12
    divisor = np.where(valid, denominator, 1.0)
    sdir = (a * v[:, 1, None] - b * u[:, 1, None]) / divisor[:, None]
    tdir = (b * u[:, 0, None] - a * v[:, 0, None]) / divisor[:, None]
    sdir[~valid], tdir[~valid] = 0.0, 0.0
    tangent, bitangent = np.zeros_like(positions), np.zeros_like(positions)
    for corner in range(3):
        np.add.at(tangent, faces[:, corner], sdir)
        np.add.at(bitangent, faces[:, corner], tdir)
    tangent -= normals * (tangent * normals).sum(axis=1)[:, None]
    missing = np.linalg.norm(tangent, axis=1) < 1e-10
    fallback = np.zeros_like(normals)
    fallback[np.arange(len(normals)), np.abs(normals).argmin(axis=1)] = 1.0
    tangent[missing] = np.cross(fallback[missing], normals[missing])
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1)[:, None], 1e-12)
    sign = np.where((np.cross(normals, tangent) * bitangent).sum(axis=1) < 0.0, -1.0, 1.0)
    return np.column_stack((tangent, sign)).astype("<f4")


class RenderGroup:
    def __init__(self, material, uv_count, metadata):
        self.material = material
        self.uv_count = uv_count
        self.metadata = metadata
        self.rows, self.indices, self.references = [], [], []
        self.unique = {}
        self.omitted_area = 0.0

    def add(self, positions, normals, uvs, reference):
        positions = np.asarray(positions, dtype="<f4")
        area = triangle_area(positions)
        if area <= FLOAT32_AREA_MIN:
            self.omitted_area += area
            return False
        for index in range(3):
            row = np.asarray([*positions[index], *normals[index],
                              *(value for channel in uvs for value in channel[index])], dtype="<f4")
            key = row.tobytes()
            if key not in self.unique:
                self.unique[key] = len(self.rows)
                self.rows.append(row)
            self.indices.append(self.unique[key])
        self.references.append(reference)
        return True

    def export(self, reference_name):
        rows = np.asarray(self.rows, dtype="<f4")
        attributes = {"POSITION": rows[:, :3], "NORMAL": rows[:, 3:6]}
        for channel in range(self.uv_count):
            attributes["TEXCOORD_%d" % channel] = rows[:, 6 + channel * 2:8 + channel * 2]
        attributes["TANGENT"] = render_tangents(attributes["POSITION"], attributes["NORMAL"],
                                              attributes["TEXCOORD_0"], self.indices)
        metadata = {**self.metadata, reference_name: self.references}
        return {"attributes": attributes, "indices": self.indices, "material": self.material,
                "extras": {"lumo_surface_clearance": metadata}}


def build_surface(asset, mesh_index, transform, spec, rim_width_m=RIM_WIDTH_M):
    """Return preserved exterior and cut-only physical rims in original units."""
    if not np.isfinite(rim_width_m) or not 0 < rim_width_m <= RIM_WIDTH_M:
        raise ValueError("The physical return must be positive and at most 4 mm")
    matrix = transform_matrix(transform)
    basis, offset = matrix[:3, :3], matrix[:3, 3]
    inverse = np.linalg.inv(basis)
    volumes = [np.asarray(volume["planes"], dtype=float) for volume in spec.get("volumes", [spec])]
    if not volumes or any(planes.ndim != 2 or planes.shape[1] != 4 or not np.isfinite(planes).all()
                          or np.any(np.abs(np.linalg.norm(planes[:, :3], axis=1) - 1) > 1e-7)
                          for planes in volumes):
        raise ValueError("Expected the measured unit-normal convex support planes")
    mesh = asset.document["meshes"][mesh_index]
    uv_count = 2 if any("TEXCOORD_1" in part["attributes"] for part in mesh["primitives"]) else 1
    inner_index = max(1, len(asset.document.get("materials", [])))
    rim = RenderGroup(inner_index, uv_count, {"schema": SCHEMA, "role": "cut_rim",
                      "maximum_width_m": rim_width_m,
                      "clipping_rounding_m": RIM_CLIP_ROUNDING_M, "edges": []})
    # A delivered paint endpoint can round a few nanometres inward. Removing
    # its entire coplanar return would manufacture a missing rim. Reserve only
    # this explicit float32 rounding tolerance when clipping the new return;
    # the outer painted surface is always cut against the exact input planes.
    rim_volumes = [planes.copy() for planes in volumes]
    for planes in rim_volumes:
        planes[:, 3] -= RIM_CLIP_ROUNDING_M
    output, cut_edges, seen_edges, observations = [], [], set(), []
    all_source_positions = []
    for primitive_index, primitive in enumerate(mesh["primitives"]):
        attrs = primitive["attributes"]
        if (primitive.get("mode", 4) != 4 or primitive.get("targets") or primitive.get("extensions")
                or set(attrs) - SUPPORTED_ATTRIBUTES or not {"POSITION", "NORMAL", "TEXCOORD_0"} <= set(attrs)):
            raise ValueError("Unexpected static art-surface attributes or primitive")
        positions = asset.array(attrs["POSITION"]).astype(float)
        normals = asset.array(attrs["NORMAL"], normalized=True).astype(float)
        if not np.isfinite(positions).all() or not np.isfinite(normals).all():
            raise ValueError("Non-finite original art geometry")
        world = positions @ basis.T + offset
        all_source_positions.extend(positions)
        uv = [asset.array(attrs["TEXCOORD_%d" % channel], normalized=True).astype(float)
              if "TEXCOORD_%d" % channel in attrs else np.zeros((len(positions), 2))
              for channel in range(uv_count)]
        faces = asset.array(primitive["indices"]).reshape(-1, 3).astype(int)
        exterior = RenderGroup(primitive.get("material", 0), uv_count,
            {"schema": SCHEMA, "role": "source_exterior", "source_primitive": primitive_index})
        source_area, remaining_area, changed_faces = 0.0, 0.0, 0
        for face_index, ids in enumerate(faces):
            source_local, source_world = positions[ids], world[ids]
            original_area = triangle_area(source_world)
            source_area += original_area
            polygon = [np.concatenate((point, weights)) for point, weights in zip(source_world, np.eye(3))]
            pieces = subtract_volumes(polygon, volumes)
            kept_area = sum(polygon_area(part) for part in pieces)
            remaining_area += kept_area
            changed = original_area - kept_area > max(1e-15, original_area * 1e-10)
            changed_faces += int(changed)
            geometric = np.cross(source_local[1] - source_local[0], source_local[2] - source_local[0])
            geometric = normalize(geometric, np.asarray([0.0, 1.0, 0.0]))
            for piece in pieces:
                for index in range(1, len(piece) - 1):
                    barycentric = np.asarray([piece[0][3:], piece[index][3:], piece[index + 1][3:]])
                    exterior.add(barycentric @ source_local, normalize(barycentric @ normals[ids], geometric),
                                 [barycentric @ channel[ids] for channel in uv], face_index)
                if not changed:
                    continue
                for index, first in enumerate(piece):
                    second = piece[(index + 1) % len(piece)]
                    for volume_index, planes in enumerate(volumes):
                        distances = np.abs(np.asarray([first[:3], second[:3]]) @ planes[:, :3].T - planes[:, 3])
                        for plane_index in np.nonzero(np.max(distances, axis=0) <= 2e-9)[0]:
                            segment = segment_on_convex_boundary(first, second, planes, plane_index)
                            if segment is None:
                                continue
                            a, b = segment
                            key = tuple(sorted(tuple(np.round(point[:3], 8)) for point in (a, b)))
                            if key in seen_edges:
                                continue
                            seen_edges.add(key)
                            cut_edges.append((primitive_index, face_index, source_local, normals[ids],
                                              a, b, volume_index, int(plane_index)))
        if exterior.indices:
            output.append(exterior.export("source_triangles"))
        observations.append({"source_primitive": primitive_index, "source_triangles": len(faces),
            "exterior_triangles": len(exterior.references), "cut_source_triangles": changed_faces,
            "source_area_m2": source_area, "remaining_original_area_m2": remaining_area,
            "omitted_float32_area_source_units2": exterior.omitted_area})
    for primitive_index, face_index, source_local, source_normals, a, b, volume_index, plane_index in cut_edges:
        plane_normal = volumes[volume_index][plane_index, :3]
        barycentric = np.asarray([a[3:], b[3:]])
        # Start the return at the delivered float32 paint edge, including its
        # exact original-space rounding; never create a separated floating lip.
        local_edge = np.asarray(barycentric @ source_local, dtype="<f4").astype(float)
        edge = local_edge @ basis.T + offset
        normal_local = barycentric @ source_normals
        fallback = normalize(np.cross(b[:3] - a[:3], plane_normal), np.asarray([0.0, 1.0, 0.0]))
        normal_world = normalize(normal_local @ inverse, fallback)
        displacement = -normal_world * rim_width_m
        # A bevel into reserved driver space would defeat the purpose of the
        # cut. Slide its return along/outward from the active support plane.
        displacement -= np.minimum(displacement @ plane_normal, 0)[:, None] * plane_normal
        length = float(np.linalg.norm(edge[1] - edge[0]))
        if np.max(np.linalg.norm(displacement, axis=1)) < 1e-9:
            continue
        rim_edge = {"source_primitive": primitive_index, "source_triangle": face_index,
                    "endpoint_barycentric": barycentric.tolist(),
                    "clearance_volume": volume_index, "clearance_plane": plane_index}
        reference = len(rim.metadata["edges"])
        rim.metadata["edges"].append(rim_edge)
        quad = [np.r_[edge[0], 0.0, 0.0], np.r_[edge[1], length, 0.0],
                np.r_[edge[1] + displacement[1], length, rim_width_m],
                np.r_[edge[0] + displacement[0], 0.0, rim_width_m]]
        for first_triangle in ([quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]):
            for polygon in subtract_volumes(first_triangle, rim_volumes):
                for index in range(1, len(polygon) - 1):
                    rows = np.asarray([polygon[0], polygon[index], polygon[index + 1]])
                    points = (rows[:, :3] - offset) @ inverse.T
                    world_normal = np.cross(rows[1, :3] - rows[0, :3], rows[2, :3] - rows[0, :3])
                    if world_normal @ plane_normal > 0:
                        points, rows = points[[0, 2, 1]], rows[[0, 2, 1]]
                    normal = normalize(np.cross(points[1] - points[0], points[2] - points[0]),
                                       np.asarray([0.0, 1.0, 0.0]))
                    rim.add(points, np.tile(normal, (3, 1)), [rows[:, 3:5] for _ in range(uv_count)], reference)
    if rim.indices:
        output.append(rim.export("triangle_edges"))
    if not output:
        raise ValueError("The measured cut removed the complete original art surface")
    original = np.asarray(all_source_positions)
    generated = np.concatenate([part["attributes"]["POSITION"] for part in output])
    changes = np.maximum(np.abs(original.min(axis=0) - generated.min(axis=0)),
                         np.abs(original.max(axis=0) - generated.max(axis=0)))
    return output, {"method": SCHEMA, "historical_surface_openness_preserved": True,
        "closed_solid_claimed": False, "maximum_cut_rim_width_m": rim_width_m,
        "source_triangles": sum(row["source_triangles"] for row in observations),
        "output_triangles": sum(len(part["indices"]) // 3 for part in output),
        "exterior": observations, "cut_edges": len(rim.metadata["edges"]),
        "cut_edges_with_physical_return": len(set(rim.references)),
        "rim_clipping_rounding_m": RIM_CLIP_ROUNDING_M,
        "cut_rim_triangles": len(rim.references),
        "omitted_rim_float32_area_source_units2": rim.omitted_area,
        "vehicle_bounds_axis_change_m": (np.abs(basis) @ changes).tolist(),
        "source_bounds_max_change": float(changes.max()),
        "runtime_accepted": False}
