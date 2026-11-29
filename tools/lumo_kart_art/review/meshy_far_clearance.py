"""Reduce only far exterior surfaces with an explicit UV-domain error bound.

Every retained vertex is an existing float32 exterior endpoint. Open boundaries,
UV/normal seams, measured cut neighbourhoods and original support extrema remain
fixed. A legal interior edge collapse must preserve topology, UV orientation and
the full convex clearance of every new triangle.

For each changed triangle the UV domain is intersected with all original
triangles in the same connected chart. Position and normal fields are affine on
each intersection. Their maximum vector difference is therefore attained at an
intersection corner; this bounds every point, not just sampled centroids.
The complete UV domain must remain covered exactly once. These diagnostic
limits do not replace independent full-skin or actual distance-render review.
"""

from collections import defaultdict, deque
import copy
import heapq
import math

import numpy as np

from meshy_surface_clearance import render_tangents, transform_matrix

SCHEMA = "meshy-far-endpoint-collapse-uv-domain-v1"
BUDGETS = {1: 8000, 2: 3000}
MAX_DEVIATION_M = {1: 0.008, 2: 0.018}
MAX_NORMAL_ANGLE_DEG = 12.0
CUT_GUARD_M = 0.020
AREA_EPS = 1e-15
DOMAIN_RELATIVE_EPS = 2e-8


def cross2(a, b):
    return float(a[0] * b[1] - a[1] * b[0])


def signed_area(triangle):
    return cross2(triangle[1] - triangle[0], triangle[2] - triangle[0]) * 0.5


def polygon_area(polygon):
    if len(polygon) < 3:
        return 0.0
    return abs(sum(cross2(polygon[i] - polygon[0], polygon[i + 1] - polygon[0])
                   for i in range(1, len(polygon) - 1))) * 0.5


def split2(polygon, first, second, sign):
    """Return halfplanes without inventing a positive-area epsilon strip."""
    inside, outside = [], []
    edge = second - first
    for index, point in enumerate(polygon):
        following = polygon[(index + 1) % len(polygon)]
        a = sign * cross2(edge, point - first)
        b = sign * cross2(edge, following - first)
        if a >= 0:
            inside.append(point)
        if a <= 0:
            outside.append(point)
        if a < 0 < b or b < 0 < a:
            crossing = point + (following - point) * (a / (a - b))
            inside.append(crossing)
            outside.append(crossing)
    return inside, outside


def intersect2(polygon, triangle):
    sign = 1.0 if signed_area(triangle) > 0 else -1.0
    result = list(polygon)
    for index in range(3):
        if len(result) < 3:
            return []
        result, _ = split2(result, triangle[index], triangle[(index + 1) % 3], sign)
    return result


def subtract2(polygon, triangle):
    sign = 1.0 if signed_area(triangle) > 0 else -1.0
    remaining, result = list(polygon), []
    for index in range(3):
        if len(remaining) < 3:
            break
        remaining, outside = split2(remaining, triangle[index], triangle[(index + 1) % 3], sign)
        if polygon_area(outside) > AREA_EPS:
            result.append(outside)
    return result


def barycentric2(points, triangle):
    matrix = np.column_stack((triangle[1] - triangle[0], triangle[2] - triangle[0]))
    if abs(float(np.linalg.det(matrix))) <= AREA_EPS * 2:
        raise ValueError("A collapsed or original UV triangle has zero area")
    pair = (np.asarray(points) - triangle[0]) @ np.linalg.inv(matrix).T
    return np.column_stack((1 - pair.sum(axis=1), pair))


def edges_of(face):
    return [tuple(sorted((int(face[i]), int(face[(i + 1) % 3])))) for i in range(3)]


def components(faces):
    edge_faces = defaultdict(list)
    for index, face in enumerate(faces):
        for edge in edges_of(face):
            edge_faces[edge].append(index)
    labels = np.full(len(faces), -1, dtype=int)
    groups = []
    for first in range(len(faces)):
        if labels[first] >= 0:
            continue
        component = len(groups)
        members, pending = [], deque([first])
        labels[first] = component
        while pending:
            current = pending.popleft()
            members.append(current)
            for edge in edges_of(faces[current]):
                for neighbour in edge_faces[edge]:
                    if labels[neighbour] < 0:
                        labels[neighbour] = component
                        pending.append(neighbour)
        groups.append(members)
    return labels, groups, edge_faces


def affine_normal_lower_bound(values):
    anchor = values.sum(axis=0)
    length = float(np.linalg.norm(anchor))
    return 0.0 if length <= 1e-12 else max(0.0, float(np.min(values @ (anchor / length))))


class UVReference:
    """Unchanging full-domain surface used by every accepted collapse."""

    def __init__(self, attributes, faces, transform):
        self.attributes = attributes
        self.faces = np.asarray(faces, dtype=int).copy()
        self.uv = np.asarray(attributes["TEXCOORD_0"], dtype=float)
        matrix = transform_matrix(transform)
        self.world = np.asarray(attributes["POSITION"], dtype=float) @ matrix[:3, :3].T + matrix[:3, 3]
        self.normals = np.asarray(attributes["NORMAL"], dtype=float) @ np.linalg.inv(matrix[:3, :3])
        self.triangles = self.uv[self.faces]
        self.low = self.triangles.min(axis=1)
        self.high = self.triangles.max(axis=1)
        self.labels, self.groups, self.edges = components(self.faces)
        self.origin = self.uv.min(axis=0)
        self.cell = np.maximum((self.uv.max(axis=0) - self.origin) / 64.0, 1e-8)
        self.index = defaultdict(list)
        self.cache = {}
        self.queries = 0
        self.valid_uv = np.asarray([abs(signed_area(tri)) > AREA_EPS for tri in self.triangles])
        for index, triangle in enumerate(self.triangles):
            if self.valid_uv[index]:
                for cell in self.cells(triangle):
                    self.index[(int(self.labels[index]), *cell)].append(index)

    def cells(self, triangle):
        low = np.floor((np.min(triangle, axis=0) - self.origin) / self.cell).astype(int)
        high = np.floor((np.max(triangle, axis=0) - self.origin) / self.cell).astype(int)
        return [(x, y) for x in range(int(low[0]), int(high[0]) + 1)
                for y in range(int(low[1]), int(high[1]) + 1)]

    def candidates(self, triangle, chart):
        ids = set()
        for cell in self.cells(triangle):
            ids.update(self.index.get((int(chart), *cell), []))
        low, high = triangle.min(axis=0), triangle.max(axis=0)
        return [index for index in sorted(ids)
                if np.all(self.low[index] <= high) and np.all(self.high[index] >= low)]

    def certify(self, face, chart, deviation_limit, normal_limit=MAX_NORMAL_ANGLE_DEG):
        if (not math.isfinite(deviation_limit) or deviation_limit <= 0
                or not math.isfinite(normal_limit) or not 0 < normal_limit < 180):
            raise ValueError("Diagnostic deviation and normal limits must be finite and positive")
        key = (int(chart), *map(int, face), float(deviation_limit), float(normal_limit))
        if key in self.cache:
            return self.cache[key]
        self.queries += 1
        face = np.asarray(face, dtype=int)
        uv = self.uv[face]
        area = abs(signed_area(uv))
        if area <= AREA_EPS:
            raise ValueError("Reduced exterior has degenerate UV area")
        missing = [list(uv)]
        coverage, deviation, normal_angle = 0.0, 0.0, 0.0
        references = []
        normal_low = affine_normal_lower_bound(self.normals[face])
        if normal_low <= 1e-9:
            raise ValueError("Reduced normal field has no positive orientation bound")
        secondary = {name: np.asarray(values, dtype=float) for name, values in self.attributes.items()
                     if name.startswith("TEXCOORD_") and name != "TEXCOORD_0"}
        for index in self.candidates(uv, chart):
            original_uv = self.triangles[index]
            polygon = intersect2(list(uv), original_uv)
            intersection_area = polygon_area(polygon)
            if intersection_area <= AREA_EPS:
                continue
            coverage += intersection_area
            references.append(index)
            original_face = self.faces[index]
            original_weights = barycentric2(polygon, original_uv)
            new_weights = barycentric2(polygon, uv)
            delta = original_weights @ self.world[original_face] - new_weights @ self.world[face]
            deviation = max(deviation, float(np.max(np.linalg.norm(delta, axis=1))))
            if deviation > deviation_limit + 1e-10:
                raise ValueError("Complete UV-domain position deviation exceeds its diagnostic limit")
            old_normal = original_weights @ self.normals[original_face]
            new_normal = new_weights @ self.normals[face]
            vector_error = float(np.max(np.linalg.norm(old_normal - new_normal, axis=1)))
            lower = min(normal_low, affine_normal_lower_bound(self.normals[original_face]))
            if lower <= 1e-9:
                raise ValueError("Original normal field has no positive orientation bound")
            # ||normalize(a)-normalize(b)|| <= 2 ||a-b|| / min(||a||,||b||).
            angle = math.degrees(2 * math.asin(min(1.0, vector_error / lower)))
            normal_angle = max(normal_angle, angle)
            if normal_angle > normal_limit + 1e-7:
                raise ValueError("Complete UV-domain normal-angle bound exceeds its diagnostic limit")
            for name, values in secondary.items():
                if np.max(np.abs(original_weights @ values[original_face]
                                 - new_weights @ values[face])) > 1e-7:
                    raise ValueError("A secondary texture-coordinate field changed")
            missing = [part for remaining in missing for part in subtract2(remaining, original_uv)]
        missing_area = sum(polygon_area(part) for part in missing)
        tolerance = max(AREA_EPS * 8, area * DOMAIN_RELATIVE_EPS)
        if missing_area > tolerance or abs(coverage - area) > tolerance:
            raise ValueError("Reduced UV domain is missing, duplicated or overlaps an ambiguous source chart")
        result = {"maximum_position_deviation_m": deviation,
                  "maximum_normal_angle_bound_deg": normal_angle,
                  "new_uv_area": area, "covered_uv_area": coverage,
                  "missing_uv_area": missing_area, "reference_faces": references}
        self.cache[key] = result
        return result


class EndpointReducer:
    def __init__(self, part, transform, spec, deviation_limit, normal_limit=MAX_NORMAL_ANGLE_DEG):
        if (not math.isfinite(deviation_limit) or deviation_limit <= 0
                or not math.isfinite(normal_limit) or not 0 < normal_limit < 180):
            raise ValueError("Diagnostic deviation and normal limits must be finite and positive")
        self.part = part
        self.attributes = {name: np.asarray(values).copy() for name, values in part["attributes"].items()}
        self.faces = [tuple(map(int, face)) for face in np.asarray(part["indices"]).reshape(-1, 3)]
        self.reference = UVReference(self.attributes, self.faces, transform)
        self.positions = self.reference.world
        self.uv = self.reference.uv
        self.limit, self.normal_limit = float(deviation_limit), float(normal_limit)
        self.volumes = [np.asarray(volume["planes"], dtype=float) for volume in spec.get("volumes", [spec])]
        self.incident = [set() for _ in self.positions]
        self.edge_faces = defaultdict(set)
        self.live = np.ones(len(self.faces), dtype=bool)
        self.revisions = np.zeros(len(self.positions), dtype=int)
        self.pinned = set()
        self.heap = []
        self.collapses, self.failures = [], defaultdict(int)
        self.changed_faces = set()
        self.count = len(self.faces)
        for face_index, face in enumerate(self.faces):
            self.add_topology(face_index, face)
        for edge, incident in self.edge_faces.items():
            if len(incident) != 2:
                self.pinned.update(edge)
        for face_index, valid in enumerate(self.reference.valid_uv):
            if not valid:
                self.pinned.update(self.faces[face_index])
        # All near-cut vertices stay exactly where the source-surface recipe
        # put them; this includes every true open rim and partition junction.
        for planes in self.volumes:
            distance = self.positions @ planes[:, :3].T - planes[:, 3]
            self.pinned.update(np.nonzero(np.max(distance, axis=1) < CUT_GUARD_M)[0].tolist())
        directions = np.asarray([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1)
                                 for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)], dtype=float)
        for members in self.reference.groups:
            vertices = np.unique(np.asarray([self.faces[index] for index in members]).reshape(-1))
            self.pinned.update(vertices[np.argmax(self.positions[vertices] @ directions.T, axis=0)].tolist())
        # Two render vertices at the same physical position indicate a UV,
        # authored normal or material seam. Neither side may be collapsed.
        coincident = defaultdict(list)
        for index, position in enumerate(np.asarray(self.attributes["POSITION"], dtype="<f4")):
            coincident[position.tobytes()].append(index)
        for ids in coincident.values():
            if len(ids) > 1:
                self.pinned.update(ids)
        self.original_pinned = sorted(self.pinned)
        for edge in sorted(self.edge_faces):
            self.push_edge(edge)

    def add_topology(self, index, face):
        for vertex in face:
            self.incident[vertex].add(index)
        for edge in edges_of(face):
            self.edge_faces[edge].add(index)

    def remove_topology(self, index, face):
        for vertex in face:
            self.incident[vertex].discard(index)
        for edge in edges_of(face):
            self.edge_faces[edge].discard(index)
            if not self.edge_faces[edge]:
                del self.edge_faces[edge]

    def neighbours(self, vertex):
        return {item for index in self.incident[vertex] for item in self.faces[index] if item != vertex}

    def cost(self, removed, retained):
        delta = self.positions[retained] - self.positions[removed]
        faces = np.asarray([self.faces[index] for index in self.incident[removed]])
        triangles = self.positions[faces]
        raw = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
        lengths = np.linalg.norm(raw, axis=1)
        normals = raw / np.maximum(lengths[:, None], 1e-30)
        return float(np.sum((normals @ delta) ** 2 * lengths) / max(lengths.sum(), 1e-30)
                     + (delta @ delta) * 1e-5)

    def push_edge(self, edge):
        if len(self.edge_faces.get(edge, ())) != 2:
            return
        for removed, retained in (edge, edge[::-1]):
            if removed in self.pinned or not self.incident[removed]:
                continue
            heapq.heappush(self.heap, (self.cost(removed, retained), removed, retained,
                                      int(self.revisions[removed]), int(self.revisions[retained])))

    def propose(self, removed, retained):
        edge = tuple(sorted((removed, retained)))
        edge_faces = self.edge_faces.get(edge, set())
        if len(edge_faces) != 2:
            raise ValueError("edge_topology")
        opposite = {vertex for index in edge_faces for vertex in self.faces[index]
                    if vertex not in edge}
        if len(opposite) != 2 or self.neighbours(removed) & self.neighbours(retained) != opposite:
            raise ValueError("link_condition")
        updates, deleted, new_keys = {}, set(), set()
        for index in sorted(self.incident[removed]):
            old_face = self.faces[index]
            if retained in old_face:
                deleted.add(index)
                continue
            face = tuple(retained if vertex == removed else vertex for vertex in old_face)
            key = tuple(sorted(face))
            if key in new_keys:
                raise ValueError("duplicate_face")
            new_keys.add(key)
            shared = set.intersection(*(self.incident[vertex] for vertex in face))
            if any(existing != index and self.live[existing] for existing in shared):
                raise ValueError("duplicate_face")
            old_uv_area, new_uv_area = signed_area(self.uv[list(old_face)]), signed_area(self.uv[list(face)])
            if abs(new_uv_area) <= AREA_EPS or old_uv_area * new_uv_area <= 0:
                raise ValueError("uv_fold")
            old_triangle, new_triangle = self.positions[list(old_face)], self.positions[list(face)]
            old_normal = np.cross(old_triangle[1] - old_triangle[0], old_triangle[2] - old_triangle[0])
            new_normal = np.cross(new_triangle[1] - new_triangle[0], new_triangle[2] - new_triangle[0])
            norm_product = float(np.linalg.norm(old_normal) * np.linalg.norm(new_normal))
            if norm_product < 1e-25 or float(old_normal @ new_normal) < norm_product * 0.5:
                raise ValueError("geometric_fold")
            for planes in self.volumes:
                distances = new_triangle @ planes[:, :3].T - planes[:, 3]
                if not np.any(np.all(distances >= -1e-7, axis=0)):
                    raise ValueError("measured_clearance")
            try:
                certificate = self.reference.certify(face, int(self.reference.labels[index]),
                                                     self.limit, self.normal_limit)
            except ValueError as error:
                raise ValueError("uv_domain: " + str(error)) from error
            updates[index] = (face, certificate)
        if len(deleted) != 2 or not updates:
            raise ValueError("collapse_without_surface")
        return updates, deleted

    def reduce(self, triangle_target):
        if triangle_target < 1:
            raise ValueError("No exterior triangle budget remains after the physical cut rim")
        while self.count > triangle_target and self.heap:
            _, removed, retained, first_version, second_version = heapq.heappop(self.heap)
            if (removed in self.pinned or first_version != self.revisions[removed]
                    or second_version != self.revisions[retained] or not self.incident[removed]):
                continue
            try:
                updates, deleted = self.propose(removed, retained)
            except ValueError as error:
                self.failures[str(error)] += 1
                continue
            affected_faces = set(updates) | deleted
            affected_vertices = {vertex for index in affected_faces for vertex in self.faces[index]}
            for index in sorted(affected_faces):
                self.remove_topology(index, self.faces[index])
                if index in deleted:
                    self.live[index] = False
                else:
                    self.faces[index] = updates[index][0]
                    self.add_topology(index, self.faces[index])
                    self.changed_faces.add(index)
            self.count -= len(deleted)
            self.collapses.append([int(removed), int(retained)])
            for vertex in affected_vertices:
                self.revisions[vertex] += 1
            edges = {edge for vertex in affected_vertices for index in self.incident[vertex]
                     for edge in edges_of(self.faces[index])}
            for edge in sorted(edges):
                self.push_edge(edge)
        if self.count > triangle_target:
            raise ValueError("Strict far budget blocked by protected geometry: %d > %d; %s" %
                             (self.count, triangle_target, dict(self.failures)))
        return self.export()

    def export(self):
        indices = np.nonzero(self.live)[0]
        faces = np.asarray([self.faces[index] for index in indices], dtype=int)
        used = np.unique(faces.reshape(-1))
        remap = np.full(len(self.positions), -1, dtype=int)
        remap[used] = np.arange(len(used))
        attributes = {name: values[used] for name, values in self.attributes.items() if name != "TANGENT"}
        final_indices = remap[faces].reshape(-1)
        attributes["TANGENT"] = render_tangents(attributes["POSITION"], attributes["NORMAL"],
                                               attributes["TEXCOORD_0"], final_indices)
        facts = []
        for index in indices:
            if index in self.changed_faces:
                facts.append(self.reference.certify(self.faces[index], int(self.reference.labels[index]),
                                                    self.limit, self.normal_limit))
        if not set(self.original_pinned) <= set(used):
            raise ValueError("A protected source endpoint disappeared")
        old = self.part["extras"]["lumo_surface_clearance"]
        metadata = {"schema": SCHEMA, "role": "bounded_far_exterior",
                    "source_primitive": old["source_primitive"],
                    "source_surface_schema": old["schema"],
                    "reference_source_triangles": old["source_triangles"],
                    "reference_vertex_count": len(self.positions),
                    "retained_reference_vertices": used.tolist(),
                    "surviving_reference_faces": indices.tolist(),
                    "edge_collapses": self.collapses,
                    "protected_reference_vertices": self.original_pinned,
                    "maximum_position_deviation_m": self.limit,
                    "maximum_normal_angle_deg": self.normal_limit,
                    "cut_neighbourhood_guard_m": CUT_GUARD_M}
        primitive = {"attributes": attributes, "indices": final_indices.tolist(),
                     "material": self.part["material"],
                     "extras": {"lumo_surface_clearance": metadata}}
        report = {"schema": SCHEMA, "original_exterior_triangles": len(self.reference.faces),
                  "reduced_exterior_triangles": len(faces), "edge_collapses": len(self.collapses),
                  "protected_vertices": len(self.original_pinned),
                  "changed_final_triangles": len(facts),
                  "position_deviation_limit_m": self.limit,
                  "maximum_complete_domain_position_deviation_m":
                      max((row["maximum_position_deviation_m"] for row in facts), default=0.0),
                  "maximum_complete_domain_normal_angle_bound_deg":
                      max((row["maximum_normal_angle_bound_deg"] for row in facts), default=0.0),
                  "maximum_uncovered_uv_area": max((row["missing_uv_area"] for row in facts), default=0.0),
                  "uv_domain_checks": self.reference.queries, "rejected_collapses": dict(self.failures),
                  "new_vertex_positions_introduced": False,
                  "all_protected_endpoints_retained_exactly": True,
                  "scope": "Diagnostic full-domain geometry bounds; independent export, full-skin and actual-distance rendering remain required."}
        return primitive, report


def reduce_far_surface(replacements, transform, spec, level):
    """Preserve every cut-rim byte and meet the existing total LOD budget."""
    if level not in BUDGETS:
        raise ValueError("Endpoint reduction applies only to LOD1 and LOD2")
    result = copy.deepcopy(replacements)
    exterior_indices = [index for index, part in enumerate(result)
                        if part.get("extras", {}).get("lumo_surface_clearance", {}).get("role") == "source_exterior"]
    if len(exterior_indices) != 1:
        raise ValueError("The pinned production far source must have exactly one exterior surface")
    total_before = sum(len(part["indices"]) // 3 for part in result)
    index = exterior_indices[0]
    rim_count = total_before - len(result[index]["indices"]) // 3
    reducer = EndpointReducer(result[index], transform, spec, MAX_DEVIATION_M[level])
    reduced, facts = reducer.reduce(BUDGETS[level] - rim_count)
    result[index] = reduced
    total_after = sum(len(part["indices"]) // 3 for part in result)
    if total_after > BUDGETS[level]:
        raise ValueError("The actually returned far hull exceeds its unchanged production triangle budget")
    facts.update({"level": level, "original_cut_triangles": total_before,
                  "total_export_triangles": total_after, "triangle_budget": BUDGETS[level],
                  "retained_rim_triangles": rim_count,
                  "cut_rim_primitives_changed": False, "runtime_accepted": False})
    return result, facts
