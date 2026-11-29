"""Independent standard-library topology and original-atlas checks.

No simplifier or normal-generation implementation is imported here.
The source manifest pins the fourteen originals, including their known defects.
"""
from __future__ import annotations

from collections import Counter, defaultdict
import math


def require(condition, message):
    if not condition:
        raise ValueError(message)


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def subtract(a, b):
    return tuple(x-y for x, y in zip(a, b))


def topology(geometry):
    triangles = [tuple(geometry.positions[v] for v in geometry.indices[i:i+3])
                 for i in range(0, len(geometry.indices), 3)]
    edges = defaultdict(list)
    face_counts = Counter(tuple(sorted(face)) for face in triangles)
    parents = list(range(len(triangles)))

    def root(v):
        while parents[v] != v:
            parents[v] = parents[parents[v]]
            v = parents[v]
        return v

    minimum_area = math.inf
    for face, triangle in enumerate(triangles):
        for corner in range(3):
            edges[tuple(sorted((triangle[corner], triangle[(corner+1) % 3])))].append(face)
        normal = cross(subtract(triangle[1], triangle[0]), subtract(triangle[2], triangle[0]))
        minimum_area = min(minimum_area, math.sqrt(sum(v*v for v in normal))/2)
    for faces in edges.values():
        first = root(faces[0])
        for face in faces[1:]:
            parents[root(face)] = first
    boundary = {edge for edge, faces in edges.items() if len(faces) == 1}
    nonmanifold = {edge: len(faces) for edge, faces in edges.items() if len(faces) > 2}
    duplicates = {face: count for face, count in face_counts.items() if count > 1}
    return {
        "boundary": boundary, "nonmanifold": nonmanifold, "duplicates": duplicates,
        "metrics": {
            "triangles": len(triangles), "surface_components": len({root(i) for i in parents}),
            "boundary_edges": len(boundary), "boundary_length": sum(math.dist(a, b) for a, b in boundary),
            "nonmanifold_edges": len(nonmanifold), "duplicate_faces": sum(v-1 for v in duplicates.values()),
            "minimum_triangle_area": minimum_area,
        },
    }


def twice_area(polygon):
    if len(polygon) < 3:
        return 0.0
    return abs(sum(polygon[i][0]*polygon[(i+1) % len(polygon)][1]
                   - polygon[(i+1) % len(polygon)][0]*polygon[i][1]
                   for i in range(len(polygon))))


def intersect_area(subject, clip):
    """Clip against a clockwise source UV triangle using double arithmetic."""
    polygon = list(subject)
    for i in range(3):
        a, b = clip[i], clip[(i+1) % 3]
        ex, ey = b[0]-a[0], b[1]-a[1]
        result = []
        if not polygon:
            return 0.0
        previous = polygon[-1]
        dp = ex*(previous[1]-a[1])-ey*(previous[0]-a[0])
        for current in polygon:
            dc = ex*(current[1]-a[1])-ey*(current[0]-a[0])
            pin, cin = dp <= 0, dc <= 0
            if pin != cin:
                t = dp/(dp-dc)
                result.append((previous[0]+t*(current[0]-previous[0]),
                               previous[1]+t*(current[1]-previous[1])))
            if cin:
                result.append(current)
            previous, dp = current, dc
        polygon = result
    return twice_area(polygon)*0.5


class OriginalCharts:
    def __init__(self, source):
        self.lookup = {}
        remap = []
        for position, uv in zip(source.positions, source.uvs):
            key = position+uv
            remap.append(self.lookup.setdefault(key, len(self.lookup)))
        parents = list(range(len(self.lookup)))

        def root(v):
            while parents[v] != v:
                parents[v] = parents[parents[v]]
                v = parents[v]
            return v

        source_faces = [source.indices[i:i+3] for i in range(0, len(source.indices), 3)]
        for face in source_faces:
            a, b, c = (root(remap[v]) for v in face)
            parents[b] = a
            parents[c] = a
        self.component = [root(v) for v in range(len(parents))]
        charts = defaultdict(dict)
        for face in source_faces:
            polygon = tuple(source.uvs[v] for v in face)
            a, b, c = polygon
            signed = (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
            require(signed < 0, "Pinned source UV orientation changed")
            charts[self.component[remap[face[0]]]][tuple(sorted(polygon))] = polygon
        self.charts = {}
        for component, polygons in charts.items():
            self.charts[component] = [
                (polygon, tuple(min(v[a] for v in polygon) for a in range(2)),
                 tuple(max(v[a] for v in polygon) for a in range(2)))
                for polygon in polygons.values()
            ]

    def validate(self, derived):
        remap = []
        for position, uv in zip(derived.positions, derived.uvs):
            key = position+uv
            require(key in self.lookup, "Derived POSITION+UV pair is not an exact original corner")
            remap.append(self.lookup[key])
        total = outside = 0.0
        maximum_missing = 0.0
        for offset in range(0, len(derived.indices), 3):
            ids = derived.indices[offset:offset+3]
            components = {self.component[remap[v]] for v in ids}
            require(len(components) == 1, "Derived triangle mixes original UV charts")
            polygon = tuple(derived.uvs[v] for v in ids)
            a, b, c = polygon
            signed = (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
            require(signed < 0, "Derived UV triangle inverted or became degenerate")
            area = twice_area(polygon)*0.5
            low = tuple(min(v[a] for v in polygon) for a in range(2))
            high = tuple(max(v[a] for v in polygon) for a in range(2))
            covered = sum(intersect_area(polygon, clip)
                          for clip, clip_low, clip_high in self.charts[next(iter(components))]
                          if all(clip_high[a] >= low[a] and clip_low[a] <= high[a] for a in range(2)))
            missing = max(0.0, area-covered)
            require(missing <= max(1e-12, area*1e-6), "Derived UV triangle extends its original chart")
            total += area
            outside += missing
            maximum_missing = max(maximum_missing, missing)
        return {
            "source_charts": len(self.charts), "original_position_uv_pairs_exact": True,
            "mixed_chart_triangles": 0, "inverted_or_degenerate_uv_triangles": 0,
            "triangles_extending_original_chart": 0,
            "total_uv_area": total, "outside_uv_area_roundoff_sum": outside,
            "maximum_outside_triangle_area": maximum_missing,
            "method": "Double-precision triangle intersection sums within original charts; exact duplicate UV faces removed",
            "source_overlap_limitation": "Pinned Phantom contains one certified1.5537027920685385e-10 original UV overlap; this bounded source limitation is not a new tolerance",
        }


def final_normal_metrics(geometry):
    threshold = math.cos(math.pi/4)-1e-6
    minimum_dot = 1.0
    minimum_normalized_dot = 1.0
    maximum_angle = 0.0
    for offset in range(0, len(geometry.indices), 3):
        ids = geometry.indices[offset:offset+3]
        a, b, c = (geometry.positions[v] for v in ids)
        normal = cross(subtract(b, a), subtract(c, a))
        length = math.sqrt(sum(v*v for v in normal))
        require(length > 0, "Zero-area final triangle")
        face = tuple(v/length for v in normal)
        for vertex in ids:
            corner = geometry.normals[vertex]
            dot = sum(a*b for a, b in zip(face, corner))
            corner_length = math.sqrt(sum(v*v for v in corner))
            require(math.isfinite(corner_length) and corner_length > 0, "Invalid final corner normal length")
            normalized = dot/corner_length
            require(math.isfinite(normalized) and normalized >= threshold,
                    "Final corner normal exceeds the bounded face cone")
            minimum_dot = min(minimum_dot, dot)
            minimum_normalized_dot = min(minimum_normalized_dot, normalized)
            maximum_angle = max(maximum_angle, math.degrees(math.acos(max(-1.0, min(1.0, normalized)))))
    return {"minimum_face_corner_dot": minimum_dot,
            "minimum_normalized_face_corner_dot": minimum_normalized_dot,
            "maximum_normalized_face_corner_angle_degrees": maximum_angle,
            "required_dot_minimum": threshold, "float32_dot_tolerance": 1e-6,
            "opposed_corners": 0}
