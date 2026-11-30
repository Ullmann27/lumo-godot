"""Kupferpfeil component authoring; opt-in and independent of production selection.

The sectional cutter is generated from pinned, complete original skin captures.
It is an authoring operand only. The unchanged full-skin BVH remains the gate.
Pure geometry functions can run without Blender.
"""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

SCHEMA = "lumo.kupferpfeil.component-profile/v1"
TAIL_RESERVE = 0.055
PHASES = ("seated", "left", "right", "drift", "boost", "jump",
          "landing", "hit", "celebrate")
EXPECTED_CAPTURE_SHA256 = "955fbe1687a05b5e091f7355bf39ab1829acfbfa68364b29226a459fa4dc1aa7"
EXPECTED_SPEC_SHA256 = "1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00"
BOLSTER_ROWS = (
    # y, absolute centre x, centre z, half width, half depth
    (.32, .235, .430, .055, .028),
    (.40, .295, .380, .045, .033),
    (.52, .315, .320, .035, .033),
    (.65, .300, .285, .032, .025),
    (.70, .285, .285, .018, .018),
)
COVER_ROWS = (
    # z, half width, half height, centre y
    (.51, .31, .055, .285),
    (.65, .36, .075, .285),
    (.87, .37, .110, .425),
    (1.06, .31, .097, .575),
)


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def seat_rake(z):
    """A smooth 30-mm rearward drop; the front support lip stays in place."""
    t = min(1.0, max(0.0, (z - .08) / .10))
    return .030 * t * t * (3.0 - 2.0 * t)


def sampled_rows(rows, steps=3):
    """The same Catmull-Rom sampling as the original build_karts.loft."""
    if len(rows) < 2 or steps < 1:
        raise ValueError("At least two profile rows and a positive step count are required")
    result = []
    for index in range(len(rows) - 1):
        a, b, c, d = [rows[min(max(i, 0), len(rows) - 1)]
                      for i in (index - 1, index, index + 1, index + 2)]
        for j in range(steps):
            t = j / steps
            result.append(tuple(.5 * (2 * bb + (-aa + cc) * t
                + (2 * aa - 5 * bb + 4 * cc - dd) * t * t
                + (-aa + 3 * bb - 3 * cc + dd) * t * t * t)
                for aa, bb, cc, dd in zip(a, b, c, d)))
    result.append(tuple(rows[-1]))
    return result


def row_at(rows, coordinate):
    sampled = sampled_rows(rows)
    if not all(a[0] < b[0] for a, b in zip(sampled, sampled[1:])):
        raise ValueError("The sampled authoring axis must remain strictly increasing")
    if not sampled[0][0] <= coordinate <= sampled[-1][0]:
        raise ValueError("The requested authoring coordinate is outside its profile")
    for a, b in zip(sampled, sampled[1:]):
        if a[0] <= coordinate <= b[0]:
            t = (coordinate - a[0]) / (b[0] - a[0])
            return tuple(x + (y - x) * t for x, y in zip(a, b))
    return sampled[-1]


def section_polygon(supports):
    """Intersections of consecutive support lines, without rounding or filtering."""
    count = len(supports)
    if count < 8 or any(not math.isfinite(value) for value in supports):
        raise ValueError("Invalid sectional supports")
    normals = [(math.cos(math.tau * i / count), math.sin(math.tau * i / count))
               for i in range(count)]
    vertices = []
    for i, (nx, ny) in enumerate(normals):
        j = (i + 1) % count
        mx, my = normals[j]
        determinant = nx * my - ny * mx
        x = (supports[i] * my - ny * supports[j]) / determinant
        y = (nx * supports[j] - supports[i] * mx) / determinant
        if any(a * x + b * y > bound + 1e-9
               for (a, b), bound in zip(normals, supports)):
            raise ValueError("Redundant or non-convex sectional support data")
        vertices.append((x, y))
    return vertices


def tunnel_mesh(profile):
    sections = profile["tail_sections"]
    if len(sections) < 2:
        raise ValueError("A tunnel needs at least two sections")
    count = len(sections[0]["supports_m"])
    vertices, faces = [], []
    previous = -math.inf
    for row in sections:
        z = float(row["z_m"])
        if not math.isfinite(z) or z <= previous or len(row["supports_m"]) != count:
            raise ValueError("Tunnel stations must be finite, ordered and equally sampled")
        previous = z
        vertices.extend((x, y, z) for x, y in section_polygon(row["supports_m"]))
    for row in range(len(sections) - 1):
        for col in range(count):
            a, b = row * count + col, row * count + (col + 1) % count
            faces.append((a, b, b + count, a + count))
    faces.append(tuple(reversed(range(count))))
    faces.append(tuple((len(sections) - 1) * count + i for i in range(count)))
    return vertices, faces


def load_profile(path, expected_sha256):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected_sha256:
        raise ValueError("The complete component profile differs from the reviewed authoring pin")
    profile = json.loads(raw)
    if profile.get("schema") != SCHEMA or profile.get("design") != "kupferpfeil":
        raise ValueError("This component authoring path is limited to Kupferpfeil")
    if profile.get("production_registered") is not False:
        raise ValueError("A development profile must not assert production registration")
    provenance = profile.get("provenance", {})
    generator = Path(__file__).resolve().parents[1] / "review/derive_kupferpfeil_sections.py"
    if (provenance.get("component_module_sha256") != digest(__file__)
            or provenance.get("generator_sha256") != digest(generator)):
        raise ValueError("The component profile is not bound to the current authoring code")
    if (provenance.get("capture_sha256") != EXPECTED_CAPTURE_SHA256
            or provenance.get("r03_spec_sha256") != EXPECTED_SPEC_SHA256
            or profile.get("tail_reserve_m") != TAIL_RESERVE
            or tuple(provenance.get("phases", ())) != PHASES):
        raise ValueError("The original-skin source binding or unchanged reserve differs")
    tunnel_mesh(profile)
    return profile


def require_candidate_blender(version):
    if tuple(version) != (4, 3, 2):
        raise ValueError("The component candidate requires exactly Blender 4.3.2")


def prepare_candidate_output(output_root, source_root):
    original = Path(output_root)
    target, source = original.resolve(), Path(source_root).resolve()
    if original.is_symlink() or target == source or source in target.parents:
        raise ValueError("Candidate output must be a separate fresh directory")
    if target.exists():
        raise ValueError("Candidate output already exists; retain it and choose a fresh directory")
    target.mkdir(parents=True, exist_ok=False)
    return target


def candidate_output_path(output_root, relative):
    """Reject existing targets and every symlinked output parent before each write."""
    root, suffix = Path(output_root), Path(relative)
    if (not root.is_dir() or root.is_symlink() or root.resolve() != root
            or suffix.is_absolute() or not suffix.parts
            or any(part in (".", "..") for part in suffix.parts)):
        raise ValueError("Invalid candidate output path")
    current = root
    for part in suffix.parts[:-1]:
        current = current / part
        if current.is_symlink() or (current.exists() and not current.is_dir()):
            raise ValueError("Candidate output parent is not an ordinary directory")
        current.mkdir(exist_ok=True)
    target = current / suffix.name
    if target.exists() or target.is_symlink() or root not in target.resolve().parents:
        raise ValueError("Candidate output must not replace or escape through an existing target")
    return target


def build_seat(c, k):
    """Create named original cockpit components with a coherent lower U-shaped back."""
    import bpy
    from mathutils import Vector

    base = c.box("Seat base", (0, .217, .24), (.53, .113, .47), "c", .045)
    cushion = c.bulb("Seat squab", (0, .27, .20), (.26, .048, .23), "s")
    bpy.context.view_layer.update()
    # Deform only these authored meshes in their real Godot world coordinates.
    # The mechanical DriverSeat marker and the driver adapter are not touched.
    for obj in (base, cushion):
        forward = obj.matrix_world.copy()
        inverse = forward.inverted()
        for vertex in obj.data.vertices:
            world = forward @ vertex.co
            point = Vector((world.x, world.z, -world.y))
            point.y -= seat_rake(point.z)
            vertex.co = inverse @ k.g(point)
        obj.data.update()
    for side, label in ((-1, "L"), (1, "R")):
        for name, material, width_factor, depth_factor, z_offset in (
                ("Bucket back", "c", 1.0, 1.0, 0.0),
                ("Padded back", "s", .80, .68, -.026)):
            rows = sampled_rows(BOLSTER_ROWS, 5)
            vertices, faces, uv = [], [], []
            rings = 24
            for index, (y, x, z, width, depth) in enumerate(rows):
                for col in range(rings):
                    angle = math.tau * col / rings
                    vertices.append((side * x + width * width_factor * math.cos(angle),
                                     y, z + z_offset + depth * depth_factor * math.sin(angle)))
                    uv.append((col / rings, index / (len(rows) - 1)))
            for row in range(len(rows) - 1):
                for col in range(rings):
                    a, b = row * rings + col, row * rings + (col + 1) % rings
                    faces.append((a, b, b + rings, a + rings))
            faces.extend((tuple(reversed(range(rings))),
                          tuple((len(rows) - 1) * rings + i for i in range(rings))))
            k.mesh(name + " " + label, vertices, faces, c.mats[material], c.root, uv)
    c.tube("Bucket back lower bridge",
           [(-.235, .322, .430), (-.12, .309, .465), (0, .302, .478),
            (.12, .309, .465), (.235, .322, .430)], .023, "c")
    return base, cushion


def harness_points(side):
    return [(side * row[1], row[0], row[2] - row[4] - .028)
            for row in BOLSTER_ROWS[-2::-1]]


def stitch_segments(side):
    result = []
    for y in (.40, .445, .49, .535, .58, .625, .67):
        a = row_at(BOLSTER_ROWS, y)
        b = row_at(BOLSTER_ROWS, y + .012)
        result.append(((side * a[1], a[0], a[2] - .026 - a[4] * .68 - .003),
                       (side * b[1], b[0], b[2] - .026 - b[4] * .68 - .003)))
    return result


def cut_seat_passage(c, k):
    """Difference the two profiled seat solids jointly; never the whole body."""
    import bpy

    vertices, faces = tunnel_mesh(c.component_profile)
    cutter = k.mesh("Candidate rounded tail passage", vertices, faces, c.mats["c"])
    targets = [obj for obj in c.root.children if obj.name in ("Seat base", "Seat squab")]
    if len(targets) != 2:
        bpy.data.objects.remove(cutter, do_unlink=True)
        raise ValueError("Both original seat components are required for the passage")
    try:
        # Independent differences of overlapping closed solids create coincident
        # cut caps. Keep this operation joint, bounded to these two seat parts.
        bpy.ops.object.select_all(action="DESELECT")
        for obj in targets:
            obj.select_set(True)
        seat = targets[0]
        bpy.context.view_layer.objects.active = seat
        bpy.ops.object.join()
        seat.name = "Profiled seat assembly"
        modifier = seat.modifiers.new("Measured rounded tail passage", "BOOLEAN")
        modifier.operation = "DIFFERENCE"
        modifier.solver = "EXACT"
        modifier.use_self = True
        modifier.use_hole_tolerant = True
        modifier.object = cutter
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        used_materials = {seat.data.materials[face.material_index].name
                          for face in seat.data.polygons
                          if 0 <= face.material_index < len(seat.data.materials)}
        if not {c.mats["c"].name, c.mats["s"].name}.issubset(used_materials):
            raise ValueError("The passage must preserve actual carbon and upholstery polygons")
    finally:
        bpy.data.objects.remove(cutter, do_unlink=True)

