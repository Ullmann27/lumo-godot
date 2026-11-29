"""Independently verify exported hulls against the pinned original driver capture.

A complete recorded-pose matrix is 24 authored and 14 Meshy families, each at
three distances and nine poses. Subset diagnostics are PARTIAL and exit 2.
This check precedes actual Godot re-import and a new complete-skin capture;
it does not certify rendering, animation between samples or device performance.
"""

import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys
import zipfile

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB
import verify_meshy_surface_clearance as surface_geometry

SPEC_SHA256 = "d002c89c8a4cc542d09c8e704e04bbdf9e8f9074a7cb38f314cee6c5ed1c6613"
R03_SPEC_SHA256 = "1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00"
SPEC_PROFILES = {
    SPEC_SHA256: {"revision": "driver_passage_r02",
        "capture_sha256": "3163c9ecd83b6c4372fd8bd8774c2e2d91f5a013c192425bd7cc293f8cdf090c",
        "source_archive_sha256": "1ee9c875bc1da7956567b838b04cb55367b3a460fd082958a47f5917c1a4d464"},
    R03_SPEC_SHA256: {"revision": "driver_passage_r03",
        "capture_sha256": "92a67f1df7eecf1699ad7fff0f20cd61e3f5b3275ffa996df3ef7f6ef9cc0975",
        "source_archive_sha256": "0ed3239548d4d3673fc67c12ab2e8266c2694311947ad48957a0e81f0c3b19ec"},
}
R03_FRAME_CONTRACT = {"skin_points": "kart_local", "comparison_hulls": "sprung_body_local",
    "sample_transform_field": "sprung_transform", "transform_from": "sprung_body_local",
    "transform_to": "kart_local", "encoding": "basis_columns_xyz_then_origin_xyz",
    "comparison_operation": "inverse(sprung_transform) * skin_point", "rigid_tolerance": 1e-5}
LOD_MANIFEST_SHA256 = "183f3de94d9fbf805cf677b40074169e604081c363e02a885813d989398aca12"
PHASES = ("seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate")
# Mirrors kart_production_vehicle.gd MESHY_LOD_TRIANGLE_BUDGETS. Original
# authored hulls have different measured counts and no such absolute limit.
MESHY_LOD_BUDGETS = {1: 8000, 2: 3000}
INNER_MATERIAL = {"name": "TailPassageInterior", "pbrMetallicRoughness": {
    "baseColorFactor": [0.028, 0.044, 0.060, 1.0], "metallicFactor": 0.08,
    "roughnessFactor": 0.68}, "doubleSided": False}
EXTERIOR_MATERIAL = {"name": "DriverExterior", "pbrMetallicRoughness": {
    "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}
PASS = "EXPORTED_DRIVER_HULL_PASS"


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def pinned_json(path, expected_sha, label):
    raw = Path(path).read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected_sha:
        raise ValueError(label + " differs from the reviewed reference")
    return json.loads(raw)


def unique_strings(values, label):
    if (not isinstance(values, list) or not values
            or any(not isinstance(value, str) or not value for value in values)
            or len(set(values)) != len(values)):
        raise ValueError(label + " must contain distinct nonempty strings")
    return set(values)


def reviewed_spec(path):
    raw = Path(path).read_bytes()
    sha = hashlib.sha256(raw).hexdigest()
    profile = SPEC_PROFILES.get(sha)
    if profile is None:
        raise ValueError("Clearance specification differs from the reviewed R02/R03 references")
    spec = json.loads(raw)
    if any(spec.get(key) != value for key, value in profile.items()):
        raise ValueError("Reviewed specification has inconsistent source identity")
    if sha == R03_SPEC_SHA256 and spec.get("frame_contract") != R03_FRAME_CONTRACT:
        raise ValueError("R03 source frame semantics differ from the reviewed contract")
    return spec


def spec_sha256(spec):
    matches = [sha for sha, profile in SPEC_PROFILES.items() if profile["revision"] == spec.get("revision")]
    if len(matches) != 1:
        raise ValueError("Unknown reviewed clearance revision")
    return matches[0]


def reference_inputs(spec_path, original_root):
    # Explicit pins bind the declared archive/skin hashes and the distance-LOD
    # provenance to reviewed inputs, rather than trusting candidate metadata.
    spec = reviewed_spec(spec_path)
    designs = unique_strings(spec["designs"], "Specification designs")
    if len(designs) != 24 or len(spec["meshy_transforms"]) != 14:
        raise ValueError("The complete production design contract changed")
    manifest = pinned_json(original_root / "assets/kart/production/meshy_lods/manifest.json",
                           LOD_MANIFEST_SHA256, "Original Meshy LOD manifest")
    entries = manifest["vehicles"]
    ids = unique_strings([entry["id"] for entry in entries], "LOD manifest designs")
    if ids != set(spec["meshy_transforms"]) or not ids <= designs:
        raise ValueError("Meshy source families do not match the measured specification")
    sources = {}
    for entry in entries:
        design = entry["id"]
        expected_source = "assets/kart/production/meshy/" + design + ".glb"
        if (entry["source"]["path"] != expected_source
                or entry["source"]["sha256"] != spec["asset_sha256"]["res://" + expected_source]):
            raise ValueError("Meshy close-source provenance does not match the specification")
        if [row["level"] for row in entry["lods"]] != [1, 2]:
            raise ValueError("Original distance-LOD levels are incomplete")
        sources[design] = {0: (expected_source, entry["source"]["sha256"])}
        for level, row in enumerate(entry["lods"], 1):
            expected_path = "assets/kart/production/meshy_lods/%s_lod%d.glb" % (design, level)
            if row["path"] != expected_path:
                raise ValueError("Original distance-LOD path differs from its reviewed family")
            sources[design][level] = (expected_path, row["sha256"])
    return spec, sources


def verify_capture_archive(path, spec):
    # A compact repack with a self-declared skin_index is not an immutable
    # original capture. Only the exact archive of the reviewed revision is admissible.
    if digest(path) != spec["source_archive_sha256"]:
        raise ValueError("Skin archive differs from the pinned original capture; compact replacements are not accepted")


def capture_contract(capture, spec):
    if capture.get("status") != "PASS" or capture.get("failures") != []:
        raise ValueError("Original driver acquisition did not pass")
    if unique_strings(capture["designs"], "Capture designs") != set(spec["designs"]):
        raise ValueError("Original capture omits a production design")
    if unique_strings(capture["phases"], "Capture phases") != set(PHASES):
        raise ValueError("Original capture omits a required driver pose")
    samples = capture["samples"]
    keys = unique_strings([row["key"] for row in samples], "Capture sample keys")
    expected = {"%s_%s_lod%d" % (design, phase, level)
                for design in spec["designs"] for phase in PHASES for level in range(3)}
    if keys != expected:
        raise ValueError("Original capture does not contain the complete 648-sample matrix")
    if not capture.get("topology"):
        raise ValueError("The original capture has no driver topology")
    if spec.get("revision") == "driver_passage_r03":
        topology = capture["topology"][0]
        if (len(capture["topology"]) != 1 or topology.get("vertex_count") != 24027
                or len(topology.get("full_faces", [])) != 34320
                or len(topology.get("weights", [])) != 24027):
            raise ValueError("R03 requires the complete 24027-vertex / 34320-triangle original skin")
        if capture.get("code_sha256") != spec["source_code_sha256"]:
            raise ValueError("R03 capture code differs from the reviewed acquisition")
        if any(capture["asset_sha256"].get(path) != sha for path, sha in spec["asset_sha256"].items()):
            raise ValueError("R03 capture changed an original source asset")
        if set(spec["source_skin_sha256"]) != keys or set(spec["source_samples"]) != keys:
            raise ValueError("R03 must bind every complete-skin sample")
        by_key = {row["key"]: row for row in samples}
        for row in samples:
            design, phase, suffix = row["key"].rsplit("_", 2)
            if (row.get("design") != design or row.get("phase") != phase or
                    row.get("lod") != int(suffix[-1]) or row.get("skin") != row["key"] + "_skin.bin"):
                raise ValueError("R03 sample metadata differs from its exact matrix key")
            sprung_frame(row)
            first = "%s_%s_lod0" % (design, phase)
            if (spec["source_skin_sha256"][row["key"]] != spec["source_skin_sha256"][first]
                    or row["sprung_transform"] != by_key[first]["sprung_transform"]):
                raise ValueError("R03 distance levels no longer share the reviewed original skin/frame")
    return {row["key"]: row for row in samples}


def sprung_frame(sample):
    values = sample.get("sprung_transform")
    if (not isinstance(values, list) or len(values) != 12 or any(
            isinstance(value, bool) or not isinstance(value, (int, float)) for value in values)):
        raise ValueError("R03 requires twelve measured finite sprung-frame values")
    values = np.asarray(values, dtype=float)
    if not np.isfinite(values).all():
        raise ValueError("R03 requires twelve measured finite sprung-frame values")
    result = np.eye(4)
    result[:3, :3] = values[:9].reshape(3, 3).T
    result[:3, 3] = values[9:12]
    basis = result[:3, :3]
    if (np.max(np.abs(basis.T @ basis - np.eye(3))) > 1e-5 or abs(np.linalg.det(basis) - 1) > 1e-5):
        raise ValueError("R03 measured sprung frame must be rigid and right-handed")
    return result


def resting_skin_points(points, sample):
    inverse = np.linalg.inv(sprung_frame(sample))
    return points @ inverse[:3, :3].T + inverse[:3, 3]


def parse_levels(value):
    parts = value.split(",")
    if not parts or any(part.strip() not in ("0", "1", "2") for part in parts):
        raise ValueError("Levels must be a nonempty distinct selection from 0,1,2")
    levels = tuple(sorted(int(part.strip()) for part in parts))
    if len(set(levels)) != len(levels):
        raise ValueError("Levels must be a nonempty distinct selection from 0,1,2")
    return levels


def matrix_keys(designs, meshy_designs, fleet_only=False, levels=(0, 1, 2)):
    return {"%s_%s_%s_lod%d" % (design, family, phase, level)
            for design in designs
            for family in (("authored", "meshy") if design in meshy_designs and not fleet_only else ("authored",))
            for phase in PHASES for level in levels}


def matrix_result(rows, selected_keys, complete_keys, failures):
    keys = [row["key"] for row in rows]
    if len(set(keys)) != len(keys) or set(keys) != selected_keys or not keys:
        raise ValueError("Candidate pose matrix is incomplete or contains duplicate/unexpected samples")
    complete = set(keys) == complete_keys
    return {"status": "FAIL" if failures else PASS if complete else "PARTIAL",
            "complete_matrix": complete, "sample_count": len(rows),
            "expected_selected_samples": len(selected_keys),
            "expected_complete_samples": len(complete_keys),
            "missing_complete_samples": sorted(complete_keys - set(keys))}


def mesh_node(asset, name):
    matches = [(index, node["mesh"]) for index, node in enumerate(asset.document["nodes"])
               if node.get("name") == name and "mesh" in node]
    if len(matches) != 1:
        raise ValueError("Expected one original mesh node: " + name)
    return matches[0]


def append_mesh(asset, mesh_index, transform, points, faces):
    from mathutils import Vector

    for primitive in asset.document["meshes"][mesh_index]["primitives"]:
        start = len(points)
        points.extend(transform @ Vector(point) for point in asset.array(primitive["attributes"]["POSITION"]))
        faces.extend(tuple(start + int(index) for index in face)
                     for face in asset.array(primitive["indices"]).reshape(-1, 3))


def skin_points(raw, expected_vertices):
    if len(raw) < 4:
        raise ValueError("Invalid captured skin header")
    count, = struct.unpack_from("<I", raw)
    if count != expected_vertices or len(raw) != 4 + 12 * count or not count:
        raise ValueError("Invalid captured skin byte count or topology")
    points = np.frombuffer(raw, dtype="<f4", offset=4).reshape(count, 3)
    if not np.isfinite(points).all():
        raise ValueError("Captured skin contains non-finite positions")
    return points


def source_contract(candidate, original, expected_source_sha, level, expected_spec_sha=SPEC_SHA256):
    if expected_spec_sha not in SPEC_PROFILES:
        raise ValueError("Unknown candidate clearance-spec pin")
    if original.sha256 != expected_source_sha:
        raise ValueError("Original source differs from its independently pinned provenance")
    revision = candidate.document.get("asset", {}).get("extras", {}).get("lumo_tail_passage", {})
    if (revision.get("source_sha256") != expected_source_sha
            or revision.get("spec_sha256") != expected_spec_sha or revision.get("level") != level):
        raise ValueError("Candidate source/spec/level identity does not match the pinned inputs")
    for key in ("nodes", "scene", "scenes", "textures", "samplers", "extensionsUsed", "extensionsRequired"):
        if candidate.document.get(key) != original.document.get(key):
            raise ValueError("Candidate changed original scene or texture binding: " + key)
    materials = original.document.get("materials", [])
    extras = [INNER_MATERIAL] if materials else [EXTERIOR_MATERIAL, INNER_MATERIAL]
    if candidate.document.get("materials") != materials + extras:
        raise ValueError("Candidate changed original materials or the allowed inner-wall addition")
    image_info = lambda asset: [{key: value for key, value in image.items() if key != "bufferView"}
                                for image in asset.document.get("images", [])]
    if (candidate.image_hashes() != original.image_hashes()
            or image_info(candidate) != image_info(original)):
        raise ValueError("Candidate changed embedded images or their rendering declarations")


def geometry_contract(asset, mesh_index, triangle_budget=None, require_exterior=False):
    triangles, material_counts = 0, {}
    materials = asset.document.get("materials", [])
    for primitive in asset.document["meshes"][mesh_index]["primitives"]:
        if primitive.get("mode", 4) != 4 or primitive.get("targets") or primitive.get("extensions"):
            raise ValueError("Unsupported exported hull primitive")
        attributes = primitive["attributes"]
        required = {"POSITION": 3, "NORMAL": 3, "TEXCOORD_0": 2, "TANGENT": 4}
        if not set(required) <= set(attributes):
            raise ValueError("Exported hull has incomplete rendering attributes")
        values = {}
        count = None
        for name, index in attributes.items():
            width = required.get(name, 2 if name == "TEXCOORD_1" else None)
            if width is None:
                raise ValueError("Unexpected exported hull attribute: " + name)
            accessor = asset.document["accessors"][index]
            if accessor.get("componentType") != 5126 or accessor.get("type") != "VEC%d" % width:
                raise ValueError("Exported render attributes must use the declared float32 vectors")
            array = asset.array(index)
            count = len(array) if count is None else count
            if array.shape != (count, width) or not count or not np.isfinite(array).all():
                raise ValueError("Invalid exported hull attribute buffer")
            values[name] = array
        positions, normals, tangents = values["POSITION"], values["NORMAL"], values["TANGENT"]
        if (np.any(np.abs(np.linalg.norm(normals, axis=1) - 1.0) > 0.001)
                or np.any(np.abs(np.linalg.norm(tangents[:, :3], axis=1) - 1.0) > 0.001)
                or np.any(np.abs((normals * tangents[:, :3]).sum(axis=1)) > 0.001)
                or np.any(np.abs(np.abs(tangents[:, 3]) - 1.0) > 0.001)):
            raise ValueError("Exported normal/tangent frame is invalid")
        index_accessor = asset.document["accessors"][primitive["indices"]]
        if (index_accessor.get("type") != "SCALAR"
                or index_accessor.get("componentType") not in (5121, 5123, 5125)):
            raise ValueError("Exported hull indices must be unsigned scalar integers")
        indices = asset.array(primitive["indices"]).reshape(-1)
        if not len(indices) or len(indices) % 3 or int(indices.max()) >= len(positions):
            raise ValueError("Invalid exported hull index buffer")
        faces = positions[indices.reshape(-1, 3)]
        area = np.linalg.norm(np.cross(faces[:, 1] - faces[:, 0], faces[:, 2] - faces[:, 0]), axis=1) * 0.5
        if np.any(area <= 1e-14):
            raise ValueError("Degenerate float32 exported hull triangle")
        material = primitive.get("material")
        if type(material) is not int or not 0 <= material < len(materials):
            raise ValueError("Exported hull has an invalid material binding")
        amount = len(indices) // 3
        triangles += amount
        material_counts[material] = material_counts.get(material, 0) + amount
    if not triangles or (triangle_budget is not None and triangles > triangle_budget):
        raise ValueError("Exported hull exceeds its independent triangle budget or is empty")
    if require_exterior and 0 not in material_counts:
        raise ValueError("Meshy hull no longer has its original exterior material")
    return {"triangles": triangles, "triangle_budget": triangle_budget, "material_triangles": material_counts}


def hull_contract(asset, mesh_index, family, level, previous_triangles=None):
    if family not in ("authored", "meshy") or level not in (0, 1, 2):
        raise ValueError("Unknown production hull family or distance")
    budget = MESHY_LOD_BUDGETS.get(level) if family == "meshy" else None
    facts = geometry_contract(asset, mesh_index, budget, require_exterior=family == "meshy")
    if family == "meshy" and level > 0 and (previous_triangles is None or facts["triangles"] >= previous_triangles):
        raise ValueError("Meshy exported distance hulls must have strictly decreasing triangle counts")
    facts["budget_scope"] = "production_meshy_lod_contract" if family == "meshy" else "authored_count_observation_only"
    return facts


def source_triangle_count(asset, mesh_index):
    return sum(asset.array(part["indices"]).size // 3
               for part in asset.document["meshes"][mesh_index]["primitives"])


def uses_measured_surface_contract(family, level, expected_spec_sha, has_provenance):
    if not has_provenance:
        return False
    if family != "meshy" or level != 0 or expected_spec_sha != R03_SPEC_SHA256:
        raise ValueError("Measured open-surface acceptance is restricted to R03 Meshy near geometry")
    return True


def run(args):
    # Keep provenance/format contracts importable without starting Blender.
    levels = parse_levels(args.levels)
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from build_tail_passage import captured_transform, node_transforms
    import verify_tail_fleet as geometry

    spec, meshy_sources = reference_inputs(args.spec, args.original_root)
    expected_spec_sha = spec_sha256(spec)
    verify_capture_archive(args.capture, spec)
    complete_keys = matrix_keys(spec["designs"], meshy_sources)
    if len(complete_keys) != 1026:
        raise ValueError("The complete production pose contract changed")
    designs = args.designs.split(",") if args.designs else spec["designs"]
    if not unique_strings(designs, "Selected designs") <= set(spec["designs"]):
        raise ValueError("Invalid design selection")
    selected_keys = matrix_keys(designs, meshy_sources, args.fleet_only, levels)
    failures, rows, assets, mesh_facts = [], [], {}, {}
    with zipfile.ZipFile(args.capture) as archive:
        raw = archive.read("tail/captures.json")
        if hashlib.sha256(raw).hexdigest() != spec["capture_sha256"]:
            raise ValueError("Capture JSON is not the exact measured source")
        capture = json.loads(raw)
        samples = capture_contract(capture, spec)
        topology = capture["topology"][0]
        driver_faces = topology["full_faces"] if "full_faces" in topology else topology["body_faces"] + topology["tail_faces"]
        vertex_count = topology["vertex_count"]
        if (type(vertex_count) is not int or vertex_count <= 0 or not driver_faces
                or any(len(face) != 3 or any(type(index) is not int or not 0 <= index < vertex_count
                                             for index in face) for face in driver_faces)):
            raise ValueError("Captured driver has invalid triangle topology")
        driver_ids = sorted({index for face in driver_faces for index in face})
        for design in designs:
            original_path = Path("assets/kart/production/fleet") / (design + ".glb")
            original = StaticGLB(args.original_root / original_path)
            expected_fleet_sha = spec["asset_sha256"]["res://" + original_path.as_posix()]
            if capture["asset_sha256"]["res://" + original_path.as_posix()] != expected_fleet_sha:
                raise ValueError("Fleet capture provenance differs from its specification")
            original_transform = None
            if expected_spec_sha == SPEC_SHA256:
                original_node, _ = mesh_node(original, "LOD1")
                original_transform = node_transforms(original.document)[original_node]
            candidate_path = args.family_root / "fleet" / (design + ".glb")
            fleet = StaticGLB(args.candidate_root / candidate_path)
            source_contract(fleet, original, expected_fleet_sha, -1, expected_spec_sha)
            assets[candidate_path.as_posix()] = fleet.sha256
            fleet_transforms = node_transforms(fleet.document)
            poses = []
            for phase in PHASES:
                key = "%s_%s_lod0" % (design, phase)
                skin_raw = archive.read("tail/" + samples[key]["skin"])
                known_skin_sha = spec["source_skin_sha256"].get(key)
                if known_skin_sha is not None and hashlib.sha256(skin_raw).hexdigest() != known_skin_sha:
                    raise ValueError("Captured platform skin differs from its measured digest")
                points = skin_points(skin_raw, vertex_count)
                if expected_spec_sha == R03_SPEC_SHA256:
                    # The full current Meshy shell hides the original /LOD1.
                    # Bind the explicit frame from the SAME actual skin sample;
                    # no missing-node fallback or guessed transform is allowed.
                    skin = [Vector(point) for point in resting_skin_points(points, samples[key])]
                else:
                    source_pose = samples["%s_%s_lod1" % (design, phase)]
                    body_piece = next(piece for piece in source_pose["pieces"] if piece["node"].endswith("/LOD1"))
                    body_inverse = (captured_transform(body_piece["transform"]) @ original_transform.inverted()).inverted()
                    skin = [body_inverse @ Vector(point) for point in points]
                poses.append((phase, skin, BVHTree.FromPolygons(skin, driver_faces, all_triangles=True)))
            families = ["authored"]
            if not args.fleet_only and design in meshy_sources:
                families.append("meshy")
            for family in families:
                previous_triangles = None
                # Higher selected Meshy LODs still need the preceding actual
                # geometry counts for the established decreasing-size contract.
                # Unselected levels never create a claimed BVH matrix row.
                for level in range(max(levels) + 1):
                    points, faces = [], []
                    surface_facts, surface_volumes = None, None
                    if family == "authored":
                        node_index, mesh_index = mesh_node(fleet, "LOD%d" % level)
                        uses_measured_surface_contract(family, level, expected_spec_sha,
                            surface_geometry.has_surface_provenance(fleet, mesh_index))
                        facts = hull_contract(fleet, mesh_index, family, level)
                        original_triangles = source_triangle_count(original, mesh_index)
                        append_mesh(fleet, mesh_index, fleet_transforms[node_index], points, faces)
                    else:
                        relative = args.family_root / ("meshy" if level == 0 else "meshy_lods") / (
                            design + ("" if level == 0 else "_lod%d" % level) + ".glb")
                        source = StaticGLB(args.candidate_root / relative)
                        original_relative, source_sha = meshy_sources[design][level]
                        original_meshy = StaticGLB(args.original_root / original_relative)
                        source_contract(source, original_meshy, source_sha, level, expected_spec_sha)
                        assets[relative.as_posix()] = source.sha256
                        nodes = [(index, node["mesh"]) for index, node in enumerate(source.document["nodes"]) if "mesh" in node]
                        if len(nodes) != 1:
                            raise ValueError("Expected one exported Meshy exterior node")
                        node_index, mesh_index = nodes[0]
                        facts = hull_contract(source, mesh_index, family, level, previous_triangles)
                        original_triangles = source_triangle_count(original_meshy, mesh_index)
                        transform = captured_transform(spec["meshy_transforms"][design])
                        transform = transform @ node_transforms(source.document)[node_index]
                        if uses_measured_surface_contract(family, level, expected_spec_sha,
                                surface_geometry.has_surface_provenance(source, mesh_index)):
                            surface_volumes = surface_geometry.planes_for(spec, design)
                            surface_facts, _ = surface_geometry.source_surface_contract(
                                original_meshy, source, mesh_index,
                                np.asarray([list(row) for row in transform]), surface_volumes)
                            facts["source_surface"] = surface_facts
                        append_mesh(source, mesh_index, transform, points, faces)
                    previous_triangles = facts["triangles"]
                    facts["source_triangles"] = original_triangles
                    facts["triangle_delta"] = facts["triangles"] - original_triangles
                    mesh_facts["%s_%s_lod%d" % (design, family, level)] = facts
                    if level not in levels:
                        continue
                    # Showroom detail is part of the close hull even when a
                    # racing scene hides it. Validate its delivered bytes too.
                    if level == 0:
                        detail_node, detail_mesh = mesh_node(fleet, "ShowroomDetail")
                        geometry_contract(fleet, detail_mesh)
                        if surface_facts is not None:
                            # The near Meshy proof covers only its original-bound
                            # paint/rim surface. Showroom detail keeps the strict
                            # solid contract and the same complete-skin BVH test.
                            detail_points, detail_faces = [], []
                            append_mesh(fleet, detail_mesh, fleet_transforms[detail_node],
                                        detail_points, detail_faces)
                            detail_components = geometry.components(detail_points, detail_faces)
                            if not detail_components or any(not part["closed"] for part in detail_components):
                                raise ValueError("Showroom detail must remain a closed physical solid")
                        append_mesh(fleet, detail_mesh, fleet_transforms[detail_node], points, faces)
                    hull = BVHTree.FromPolygons(points, faces, all_triangles=True)
                    components = geometry.components(points, faces)
                    if not components:
                        raise ValueError("Exported hull contains no nondegenerate physical component")
                    solids = [(BVHTree.FromPolygons(points, part["faces"], all_triangles=True),
                               geometry.point_bounds([points[index] for index in part["vertices"]]))
                              for part in components if part["closed"]]
                    open_components = len(components) - len(solids)
                    for phase, skin, driver in poses:
                        crossings = len(hull.overlap(driver))
                        inside = sum(geometry.strictly_inside(skin[index], tree, bounds)
                                     for tree, bounds in solids for index in driver_ids
                                     if geometry.in_bounds(skin[index], bounds, -geometry.EPSILON))
                        row = {"key": "%s_%s_%s_lod%d" % (design, family, phase, level),
                               "crossings": crossings, "inside_vertices": inside,
                               "closed_components": len(solids), "open_components": open_components}
                        if surface_facts is not None:
                            row["complete_skin_surface_proof"] = surface_geometry.complete_skin_margin(
                                np.asarray([list(point) for point in skin]), driver_faces,
                                surface_volumes, surface_facts["maximum_halfspace_deficit_m"])
                            row["historical_open_art_components"] = open_components
                            row["closed_solid_claimed"] = False
                        rows.append(row)
                        if crossings or inside or (open_components and surface_facts is None):
                            failures.append(row)
                    print(json.dumps({"design": design, "family": family, "lod": level,
                                      "crossings": sum(row["crossings"] for row in rows[-len(poses):]),
                                      "inside": sum(row["inside_vertices"] for row in rows[-len(poses):]),
                                      "open_components": open_components}), flush=True)
    result = {**matrix_result(rows, selected_keys, complete_keys, failures),
              "samples": rows, "failures": failures, "candidate_asset_sha256": assets,
              "exported_mesh_contracts": mesh_facts,
              "surface_acceptance_scope": "Only original-bound R03 Meshy near paint/rim geometry with independently complete cut edges and all nine complete recorded-skin poses. No authored, Showroom-detail, far-LOD or intermediate-animation closure exemption.",
              "surface_verifier_sha256": digest(surface_geometry.__file__),
              "triangle_budget_scope": "Only Meshy LOD1/2 use the existing 8000/3000 and strictly-decreasing production limits. Authored source/output counts are reported without inventing an absolute threshold.",
              "spec_sha256": expected_spec_sha, "spec_revision": spec["revision"],
              "selected_levels": list(levels), "inspected_geometry_levels": list(range(max(levels) + 1)),
              "lod_manifest_sha256": LOD_MANIFEST_SHA256,
              "capture_sha256": spec["capture_sha256"],
              "source_archive_sha256": spec["source_archive_sha256"],
              "full_skin_topology": "full_faces" in topology, "runtime_accepted": False,
              "verifier_sha256": digest(__file__),
              "limits": "Independent exported-float32 hull test against the pinned original skin. Historical R02 captures omit attachment transition faces; R03 requires the complete current topology and measured sprung frame. The R03 near-surface alternative is recorded per mesh and pose; it does not certify a closed solid. New full-skin Godot capture, contact tests, actual render comparison and device performance remain separate gates."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print("[DriverClearanceExport]", result["status"], len(rows), flush=True)
    return result


def exit_code(result):
    return 0 if result["status"] == PASS else 2 if result["status"] == "PARTIAL" else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--spec", type=Path, required=True)
    parser.add_argument("--candidate-root", type=Path, required=True)
    parser.add_argument("--original-root", type=Path, required=True)
    parser.add_argument("--family-root", type=Path, default=Path("assets/kart/production/driver_clearance"))
    parser.add_argument("--fleet-only", action="store_true")
    parser.add_argument("--designs")
    parser.add_argument("--levels", default="0,1,2",
                        help="Diagnostic subset of 0,1,2; incomplete matrices remain PARTIAL with exit 2")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    try:
        return exit_code(run(args))
    except Exception as error:
        result = {"status": "FAIL", "complete_matrix": False, "runtime_accepted": False,
                  "failures": [{"error": str(error)}], "verifier_sha256": digest(__file__)}
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2) + "\n")
        print("[DriverClearanceExport] FAIL", str(error), file=sys.stderr, flush=True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
