"""Independent source-area and convex-space proof for a near Meshy surface.

This contract does not turn open art into a closed solid. The caller must bind
the original GLB, R03 specification, exact complete-skin capture and nine poses.
It independently intersects original faces, checks delivered paint attributes,
and restricts every added face to a short connected return at a real cut edge.
No geometry-producing function is imported or called.
"""

from itertools import combinations
import math

import numpy as np

SCHEMA = "meshy-source-surface-and-cut-rim-v1"
MAX_RETURN_M = 0.004
MAX_CLIP_ROUNDING_M = 1e-7


def require(condition, detail):
    if not condition:
        raise ValueError("Source-surface contract: " + detail)


def half_ulp(values):
    values = np.asarray(values, dtype="<f4")
    high = np.nextafter(values, np.float32(np.inf)).astype(float)
    low = np.nextafter(values, np.float32(-np.inf)).astype(float)
    return np.maximum(high - values, values - low) * 0.5


def world_rounding(points, basis):
    return np.linalg.norm(half_ulp(points) @ np.abs(basis).T, axis=-1) + 2e-14


def area3(triangle):
    return float(np.linalg.norm(np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])) * 0.5)


def area_rounding(triangle, radii):
    first, second = radii[0] + radii[1], radii[0] + radii[2]
    return 0.5 * (first * np.linalg.norm(triangle[2] - triangle[0])
                  + second * np.linalg.norm(triangle[1] - triangle[0]) + first * second) + 1e-15


def area2(polygon):
    if len(polygon) < 3:
        return 0.0
    edges = np.asarray(polygon)[1:] - polygon[0]
    return abs(float(np.sum(edges[:-1, 0] * edges[1:, 1] - edges[:-1, 1] * edges[1:, 0]))) * 0.5


def intersect(polygon, constraints):
    """Intersection in original-face coordinates, independent of 3D subtraction."""
    polygon = np.asarray(polygon, dtype=float)
    for a, b, limit in constraints:
        signed = polygon @ [a, b] - limit
        if np.all(signed <= 0):
            continue
        if np.all(signed > 0):
            return np.empty((0, 2))
        result = []
        for index, point in enumerate(polygon):
            following = (index + 1) % len(polygon)
            first, second = signed[index], signed[following]
            if first <= 0:
                result.append(point)
            if first < 0 < second or second < 0 < first:
                result.append(point + (polygon[following] - point) * first / (first - second))
        polygon = np.asarray(result)
        if len(polygon) < 3:
            return np.empty((0, 2))
    return polygon


def face_coordinates(triangle, points):
    a, b = triangle[1] - triangle[0], triangle[2] - triangle[0]
    normal = np.cross(a, b)
    require(np.linalg.norm(normal) > 0, "a delivered face references a degenerate original")
    dropped = int(np.abs(normal).argmax())
    axes = [(dropped + 1) % 3, (dropped + 2) % 3]
    inverse = np.linalg.inv(np.column_stack((a[axes], b[axes])))
    gradient = np.zeros((2, 3))
    gradient[:, axes] = inverse
    uv = (points - triangle[0]) @ gradient.T
    for corner, value in enumerate(((0, 0), (1, 0), (0, 1))):
        uv[np.all(points == triangle[corner], axis=1)] = value
    return np.column_stack((1 - uv.sum(axis=1), uv)), gradient


def distance_to_triangle(points, triangle):
    normal = np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])
    normal /= np.linalg.norm(normal)
    signed = (points - triangle[0]) @ normal
    projected = points - signed[:, None] * normal
    weights, _ = face_coordinates(triangle, projected)
    distance = np.abs(signed)
    outside = np.any(weights < 0, axis=1)
    edges = []
    for first, second in ((0, 1), (1, 2), (2, 0)):
        axis = triangle[second] - triangle[first]
        fraction = np.clip((points - triangle[first]) @ axis / (axis @ axis), 0, 1)
        edges.append(np.linalg.norm(points - triangle[first] - fraction[:, None] * axis, axis=1))
    distance[outside] = np.min(edges, axis=0)[outside]
    return distance


def expected_area(triangle, volumes):
    total = area3(triangle)
    if total == 0:
        return 0.0
    selected = []
    for planes in volumes:
        signed = triangle @ planes[:, :3].T - planes[:, 3]
        if np.any(np.all(signed >= 0, axis=0)):
            continue
        if np.all(signed <= 0):
            return 0.0
        selected.append(np.column_stack(((triangle[1] - triangle[0]) @ planes[:, :3].T,
            (triangle[2] - triangle[0]) @ planes[:, :3].T, planes[:, 3] - triangle[0] @ planes[:, :3].T)))
    removed = 0.0
    for count in range(1, len(selected) + 1):
        for subset in combinations(selected, count):
            polygon = intersect([[0, 0], [1, 0], [0, 1]], np.concatenate(subset))
            removed += (1 if count % 2 else -1) * area2(polygon)
    return max(0.0, 1.0 - removed * 2.0) * total



def expected_cut_edges(triangle, volumes):
    """Derive new union-boundary segments from the original face, not metadata."""
    corners = np.asarray([[0., 0.], [1., 0.], [0., 1.]])
    first, second = triangle[1] - triangle[0], triangle[2] - triangle[0]
    normal = np.cross(first, second)
    if np.linalg.norm(normal) == 0:
        return []
    normal /= np.linalg.norm(normal)
    result = []
    for volume_index, planes in enumerate(volumes):
        signed = triangle @ planes[:, :3].T - planes[:, 3]
        if np.any(np.all(signed >= 0, axis=0)):
            continue
        constraints = np.column_stack((first @ planes[:, :3].T,
            second @ planes[:, :3].T, planes[:, 3] - triangle[0] @ planes[:, :3].T))
        polygon = intersect(corners, constraints)
        for start, end in zip(polygon, np.roll(polygon, -1, axis=0)):
            barycentric = np.column_stack((1 - np.asarray([start, end]).sum(axis=1), [start, end]))
            if np.any(np.all(np.abs(barycentric) <= 1e-12, axis=0)):
                continue
            edge = barycentric @ triangle
            direction = edge[1] - edge[0]
            length = float(np.linalg.norm(direction))
            if length <= 1e-13:
                continue
            # The clipped polygon is CCW in original-face coordinates.
            # Only another volume covering its OUTSIDE side removes this
            # cut boundary. A coincident plane with the same inward side
            # does not erase a boundary shared by overlapping cut volumes.
            outward = np.cross(direction / length, normal)
            hidden = []
            for other_index, other in enumerate(volumes):
                if other_index == volume_index:
                    continue
                distance = edge @ other[:, :3].T - other[:, 3]
                coincident = np.max(np.abs(distance), axis=0) <= 2e-10
                if np.any(coincident & ((other[:, :3] @ outward) > 1e-12)):
                    continue
                lower, upper = 0.0, 1.0
                for a, b in distance.T:
                    change = b - a
                    if abs(change) <= 1e-15:
                        if a > 2e-10:
                            upper = -1.0
                            break
                    elif change > 0:
                        upper = min(upper, -a / change)
                    else:
                        lower = max(lower, -a / change)
                if upper > lower:
                    hidden.append((max(0.0, lower), min(1.0, upper)))
            remaining = [(0.0, 1.0)]
            for low, high in hidden:
                next_remaining = []
                for a, b in remaining:
                    if high <= a or low >= b:
                        next_remaining.append((a, b))
                    else:
                        if low > a:
                            next_remaining.append((a, low))
                        if high < b:
                            next_remaining.append((high, b))
                remaining = next_remaining
            for low, high in remaining:
                if (high - low) * length > 1e-13:
                    result.append(edge[0] + np.asarray([low, high])[:, None] * direction)
    return result

def overlap_area(first, second):
    constraints = []
    for start, finish in zip(second, np.roll(second, -1, axis=0)):
        direction = finish - start
        normal = np.array([direction[1], -direction[0]])
        constraints.append([*normal, normal @ start])
    return area2(intersect(first, constraints))


def planes_for(spec, design):
    volumes = [np.asarray(spec["planes"], dtype=float)]
    volumes += [np.asarray(row["planes"], dtype=float) for row in spec["platform_volumes"][spec["platform_of"][design]]]
    require(len(volumes) == 5 and all(plane.ndim == 2 and plane.shape[1] == 4
        and len(plane) >= 4 and np.isfinite(plane).all()
        and np.max(np.abs(np.linalg.norm(plane[:, :3], axis=1) - 1)) < 1e-10 for plane in volumes),
        "five finite measured volumes with unit support normals are required")
    return volumes


def validate_volumes(volumes):
    require(bool(volumes) and all(plane.ndim == 2 and plane.shape[1] == 4 and len(plane) >= 4
        and np.isfinite(plane).all() and np.max(np.abs(np.linalg.norm(plane[:, :3], axis=1) - 1)) < 1e-10
        for plane in volumes), "finite unit-normal convex volumes are required")


def has_surface_provenance(asset, mesh_index):
    return any("lumo_surface_clearance" in part.get("extras", {})
               for part in asset.document["meshes"][mesh_index]["primitives"])


def _attribute_contract(new_values, old_values, ids, source_ids, weights, gradient, points, source_triangle):
    coordinate_error = half_ulp(points)
    for name in ("TEXCOORD_0", "TEXCOORD_1", "NORMAL"):
        if name not in old_values:
            require(name not in new_values, "an unbound original paint attribute was added")
            continue
        require(name in new_values, "an original paint attribute disappeared")
        old = old_values[name][source_ids]
        actual = new_values[name][ids]
        expected = weights @ old
        derivative = np.column_stack((old[1] - old[0], old[2] - old[0])) @ gradient
        propagated = coordinate_error @ np.abs(derivative).T
        if name != "NORMAL":
            bound = propagated + half_ulp(actual) + 2e-13
            require(np.all(np.abs(actual - expected) <= bound), "original texture coordinates were changed")
            continue
        geometric = np.cross(source_triangle[1] - source_triangle[0], source_triangle[2] - source_triangle[0])
        geometric /= np.linalg.norm(geometric)
        length = np.linalg.norm(expected, axis=1)
        uncertainty = np.linalg.norm(propagated, axis=1)
        for corner in range(3):
            if length[corner] <= 1e-12:
                # An exact original zero-normal vertex has no interpolated
                # direction. Only that source face's geometric normal is allowed.
                exact_zero = any(np.array_equal(points[corner], source_triangle[index])
                                 and np.linalg.norm(old[index]) <= 1e-12 for index in range(3))
                require(exact_zero, "ambiguous vanishing interpolated original normal")
                expected[corner] = geometric
                bound = np.linalg.norm(half_ulp(actual[corner])) + 2e-13
            else:
                require(length[corner] > uncertainty[corner], "normal cannot be bound within export rounding")
                expected[corner] /= length[corner]
                bound = (2 * uncertainty[corner] / (length[corner] - uncertainty[corner])
                         + np.linalg.norm(half_ulp(actual[corner])) + 2e-13)
            require(np.linalg.norm(actual[corner] - expected[corner]) <= bound,
                    "original surface normal was changed")


def _coverage(triangles, edge, tolerance):
    axis = edge[1] - edge[0]
    length = float(np.linalg.norm(axis))
    require(length > tolerance, "cut edge is smaller than its verifiable export precision")
    fractions = ((triangles - edge[0]) @ axis) / (axis @ axis)
    nearest = edge[0] + np.clip(fractions, 0, 1)[:, :, None] * axis
    distances = np.linalg.norm(triangles - nearest, axis=2)
    intervals = []
    for triangle, positions in zip(triangles, fractions):
        for first, second in ((0, 1), (1, 2), (2, 0)):
            difference = positions[second] - positions[first]
            if abs(difference) < 1e-15:
                continue
            low, high = sorted(np.clip([positions[first], positions[second]], 0, 1))
            if high <= low:
                continue
            # Clip the long paint edge before measuring its distance. Testing
            # its distant endpoints would amplify a short float32 cut edge's
            # angular rounding and incorrectly reject a physically joined rim.
            at = np.asarray([low, high])
            selected = triangle[first] + ((at - positions[first]) / difference)[:, None] * (triangle[second] - triangle[first])
            distances_to_cut = np.linalg.norm(selected - edge[0] - at[:, None] * axis, axis=1)
            if distances_to_cut.max() <= tolerance:
                intervals.append([low, high])
    end, largest = 0.0, 0.0
    for low, high in sorted(intervals):
        largest = max(largest, low - end)
        end = max(end, high)
    return max(largest, 1 - end) * length, float(distances.max())


def source_surface_contract(original, candidate, mesh_index, transform, volumes):
    """Check actual exported triangles; candidate metadata is only a claim."""
    matrix = np.asarray(transform, dtype=float)
    require(matrix.shape == (4, 4) and np.isfinite(matrix).all()
            and np.max(np.abs(matrix[3] - [0, 0, 0, 1])) < 1e-12
            and abs(np.linalg.det(matrix[:3, :3])) > 1e-12, "invalid original-fit transform")
    basis, offset = matrix[:3, :3], matrix[:3, 3]
    validate_volumes(volumes)
    source_parts = original.document["meshes"][mesh_index]["primitives"]
    sources, source_attributes, groups, rim_parts, all_world = [], [], {}, [], []
    for part in source_parts:
        require(not (set(part["attributes"]) - {"POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1"}),
                "original attributes need an additional reviewed interpolation contract")
        require({"POSITION", "NORMAL", "TEXCOORD_0"} <= set(part["attributes"]), "original paint attributes are incomplete")
        positions = original.array(part["attributes"]["POSITION"]).astype(float)
        indices = original.array(part["indices"]).reshape(-1, 3).astype(int)
        sources.append((positions, indices, positions[indices] @ basis.T + offset))
        source_attributes.append({name: original.array(index, normalized=True).astype(float)
                                  for name, index in part["attributes"].items()})
    max_plane_deficit = 0.0
    rim_faces_seen = set()
    exterior_count, rim_count = 0, 0
    for part in candidate.document["meshes"][mesh_index]["primitives"]:
        metadata = part.get("extras", {}).get("lumo_surface_clearance", {})
        require(metadata.get("schema") == SCHEMA, "every exported primitive needs exact surface provenance")
        positions = candidate.array(part["attributes"]["POSITION"]).astype(float)
        indices = candidate.array(part["indices"]).reshape(-1, 3).astype(int)
        world = positions @ basis.T + offset
        all_world.extend(world[indices])
        radii = world_rounding(positions, basis)
        role = metadata.get("role")
        clipping = 0.0
        if role == "cut_rim":
            clipping = metadata.get("clipping_rounding_m")
            require(type(clipping) in (float, int) and math.isfinite(clipping)
                    and 0 <= clipping <= MAX_CLIP_ROUNDING_M, "rim clipping reserve was enlarged")
            require(part.get("material") == max(1, len(original.document.get("materials", []))),
                    "a cut rim does not use the separately checked interior material")
            rim_parts.append((part, metadata, positions, indices, world, radii))
            rim_count += len(indices)
            for triangle in positions[indices]:
                signature = tuple(sorted(tuple(point) for point in triangle))
                require(signature not in rim_faces_seen, "duplicate physical rim triangles")
                rim_faces_seen.add(signature)
        else:
            require(role == "source_exterior", "unrecognized additional geometry role")
        for plane in volumes:
            separation = np.min((world @ plane[:, :3].T - plane[:, 3])[indices], axis=1).max(axis=1)
            require(np.all(separation >= -(radii[indices].max(axis=1) + clipping)),
                    "an exported triangle intrudes into measured driver space")
            max_plane_deficit = max(max_plane_deficit, -float(separation.min()))
        if role == "cut_rim":
            continue
        primitive = metadata.get("source_primitive")
        require(type(primitive) is int and 0 <= primitive < len(sources), "invalid original primitive reference")
        require(part.get("material", 0) == source_parts[primitive].get("material", 0), "original paint material binding changed")
        references = metadata.get("source_triangles")
        require(isinstance(references, list) and len(references) == len(indices), "incomplete exterior face provenance")
        old_positions, old_indices, old_world = sources[primitive]
        attributes = {name: candidate.array(index).astype(float) for name, index in part["attributes"].items()}
        for face_index, (ids, reference) in enumerate(zip(indices, references)):
            require(type(reference) is int and 0 <= reference < len(old_indices), "invalid original face reference")
            source_ids = old_indices[reference]
            source_triangle, delivered = old_positions[source_ids], positions[ids]
            weights, gradient = face_coordinates(source_triangle, delivered)
            points = world[ids]
            require(np.all(distance_to_triangle(points, old_world[reference]) <= radii[ids]),
                    "an exterior face left its exact original triangle")
            orientation = np.dot(np.cross(points[1] - points[0], points[2] - points[0]),
                                 np.cross(old_world[reference, 1] - old_world[reference, 0], old_world[reference, 2] - old_world[reference, 0]))
            require(orientation > 0, "an exterior face changed original winding")
            _attribute_contract(attributes, source_attributes[primitive], ids, source_ids,
                                weights, gradient, delivered, source_triangle)
            groups.setdefault((primitive, reference), []).append((weights[:, 1:], points,
                area3(points), area_rounding(points, radii[ids])))
        exterior_count += len(indices)
    expected_total, actual_total, max_area_error, max_overlap = 0.0, 0.0, 0.0, 0.0
    for primitive, (positions, indices, triangles) in enumerate(sources):
        for reference, triangle in enumerate(triangles):
            desired = expected_area(triangle, volumes)
            delivered = groups.get((primitive, reference), [])
            measured = sum(row[2] for row in delivered)
            allowed = area_rounding(triangle, world_rounding(positions[indices[reference]], basis))
            allowed += sum(row[3] for row in delivered) + area3(triangle) * 1e-12
            require(abs(measured - desired) <= allowed, "original surface area was lost or duplicated outside the measured cut")
            for first, second in combinations(delivered, 2):
                overlap = overlap_area(first[0], second[0]) * 2 * area3(triangle)
                require(overlap <= first[3] + second[3] + allowed * 1e-3,
                        "overlapping exterior faces conceal a missing original surface")
                max_overlap = max(max_overlap, overlap)
            expected_total += desired
            actual_total += measured
            max_area_error = max(max_area_error, abs(measured - desired))
    edges_checked, max_gap, max_width = 0, 0.0, 0.0
    rim_edges_seen = set()
    actual_returns = {}
    for part, metadata, positions, indices, world, radii in rim_parts:
        maximum = metadata.get("maximum_width_m")
        require(type(maximum) in (float, int) and math.isfinite(maximum) and 0 < maximum <= MAX_RETURN_M,
                "the physical rim is wider than four millimetres")
        edges, references = metadata.get("edges"), metadata.get("triangle_edges")
        require(isinstance(edges, list) and edges and isinstance(references, list)
                and len(references) == len(indices) and all(type(value) is int and 0 <= value < len(edges) for value in references),
                "incomplete cut-edge provenance")
        require(set(references) == set(range(len(edges))), "a measured cut edge has no physical return")
        references = np.asarray(references)
        for edge_index, edge in enumerate(edges):
            primitive, reference = edge.get("source_primitive"), edge.get("source_triangle")
            require(type(primitive) is int and type(reference) is int and (primitive, reference) in groups,
                    "rim is not attached to a retained original face")
            old_positions, old_indices, triangles = sources[primitive]
            weights = np.asarray(edge.get("endpoint_barycentric"), dtype=float)
            require(weights.shape == (2, 3) and np.isfinite(weights).all()
                    and np.min(weights) >= -1e-12 and np.max(np.abs(weights.sum(axis=1) - 1)) < 1e-12,
                    "rim endpoints are outside their original face")
            require(not np.any(np.all(np.abs(weights) <= 1e-12, axis=0)),
                    "a pre-existing original triangle edge needs a separate cut-boundary proof")
            local_edge = weights @ old_positions[old_indices[reference]]
            exact = local_edge @ basis.T + offset
            edge_points = local_edge.astype("<f4").astype(float) @ basis.T + offset
            signature = tuple(sorted(tuple(point) for point in edge_points))
            require(signature not in rim_edges_seen, "duplicate physical returns at the same cut edge")
            rim_edges_seen.add(signature)
            volume, plane_index = edge.get("clearance_volume"), edge.get("clearance_plane")
            require(type(volume) is int and 0 <= volume < len(volumes) and type(plane_index) is int
                    and 0 <= plane_index < len(volumes[volume]), "invalid measured boundary reference")
            boundaries = volumes[volume]
            distance = exact @ boundaries[:, :3].T - boundaries[:, 3]
            require(np.abs(distance[:, plane_index]).max() <= 2e-10 and distance.max() <= 2e-10,
                    "rim follows an unbounded partition instead of a measured convex face")
            require(expected_area(triangles[reference], [boundaries]) < area3(triangles[reference]),
                    "rim is unrelated to an actual cut in its original face")
            selected = references == edge_index
            delivered = world[indices[selected]]
            rounding = max(float(radii[indices[selected]].max()), float(world_rounding(local_edge.astype("<f4"), basis).max()))
            # Four independently rounded endpoints can meet at a clipped edge.
            # The declared 100 nm clipping reserve is added once, not scaled.
            connection_tolerance = 4 * rounding + float(metadata["clipping_rounding_m"])
            require(connection_tolerance <= 5e-7, "cut-edge precision is outside this near-surface contract")
            gap, width = _coverage(delivered, edge_points, connection_tolerance)
            require(gap <= connection_tolerance and width <= maximum + 2 * rounding,
                    "physical rim is detached, incomplete or extends beyond its source cut")
            actual_returns.setdefault((primitive, reference), []).append(
                (delivered, connection_tolerance))
            paint = np.asarray([row[1] for row in groups[(primitive, reference)]])
            paint_gap, _ = _coverage(paint, edge_points, connection_tolerance)
            require(paint_gap <= connection_tolerance,
                    "physical rim %d has no matching delivered paint edge: %.9g > %.9g m"
                    % (edge_index, paint_gap, connection_tolerance))
            edges_checked += 1
            max_gap, max_width = max(max_gap, gap), max(max_width, width)
    expected_segments, maximum_missing_return = 0, 0.0
    for primitive, (_, _, triangles) in enumerate(sources):
        for reference, triangle in enumerate(triangles):
            desired = expected_area(triangle, volumes)
            if desired <= 0 or desired >= area3(triangle):
                continue
            edges = expected_cut_edges(triangle, volumes)
            require(edges, "a clipped original face has no independently resolved cut boundary")
            returns = actual_returns.get((primitive, reference), [])
            require(returns, "an actual source cut has no declared physical rim")
            delivered = np.concatenate([row[0] for row in returns])
            tolerance = max(row[1] for row in returns)
            for edge in edges:
                gap, _ = _coverage(delivered, edge, tolerance)
                require(gap <= tolerance, "an independently measured cut edge has no complete physical return")
                maximum_missing_return = max(maximum_missing_return, gap)
                expected_segments += 1
    return {"contract": SCHEMA, "exterior_triangles": exterior_count, "rim_triangles": rim_count,
        "cut_edges": edges_checked, "independently_resolved_cut_segments": expected_segments,
        "maximum_independent_return_gap_m": maximum_missing_return,
        "expected_original_area_m2": expected_total,
        "delivered_original_area_m2": actual_total, "maximum_source_area_error_m2": max_area_error,
        "maximum_pair_overlap_m2": max_overlap, "maximum_rim_connection_gap_m": max_gap,
        "maximum_rim_width_m": max_width, "maximum_halfspace_deficit_m": max_plane_deficit,
        "closed_solid_claimed": False, "runtime_accepted": False}, np.asarray(all_world)


def complete_skin_margin(points, faces, volumes, exported_deficit):
    """A complete triangle must fit one common convex volume, not three unions."""
    points, faces = np.asarray(points, dtype=float), np.asarray(faces, dtype=int)
    validate_volumes(volumes)
    require(points.ndim == 2 and points.shape[1] == 3 and faces.ndim == 2 and faces.shape[1] == 3
            and len(faces) and np.isfinite(points).all() and faces.min() >= 0 and faces.max() < len(points),
            "invalid complete-skin triangle input")
    margins = []
    for plane in volumes:
        worst = (points @ plane[:, :3].T - plane[:, 3]).max(axis=1)
        margins.append(-worst[faces].max(axis=1))
    margin = float(np.stack(margins).max(axis=0).min())
    require(math.isfinite(exported_deficit) and exported_deficit >= 0 and margin > exported_deficit,
            "a complete skin triangle has no positive separating volume margin")
    return {"complete_skin_triangles": len(faces), "minimum_common_volume_margin_m": margin,
            "conservative_triangle_separation_m": margin - exported_deficit}
