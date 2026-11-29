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

SPEC_SHA256 = "d002c89c8a4cc542d09c8e704e04bbdf9e8f9074a7cb38f314cee6c5ed1c6613"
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


def reference_inputs(spec_path, original_root):
    # Explicit pins bind the declared archive/skin hashes and the distance-LOD
    # provenance to reviewed inputs, rather than trusting candidate metadata.
    spec = pinned_json(spec_path, SPEC_SHA256, "R02 clearance specification")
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
    # original capture. Only the exact archive measured for R02 is admissible.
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
    return {row["key"]: row for row in samples}


def matrix_keys(designs, meshy_designs, fleet_only=False):
    return {"%s_%s_%s_lod%d" % (design, family, phase, level)
            for design in designs
            for family in (("authored", "meshy") if design in meshy_designs and not fleet_only else ("authored",))
            for phase in PHASES for level in range(3)}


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


def source_contract(candidate, original, expected_source_sha, level):
    if original.sha256 != expected_source_sha:
        raise ValueError("Original source differs from its independently pinned provenance")
    revision = candidate.document.get("asset", {}).get("extras", {}).get("lumo_tail_passage", {})
    if (revision.get("source_sha256") != expected_source_sha
            or revision.get("spec_sha256") != SPEC_SHA256 or revision.get("level") != level):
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


def run(args):
    # Keep provenance/format contracts importable without starting Blender.
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from build_tail_passage import captured_transform, node_transforms
    import verify_tail_fleet as geometry

    spec, meshy_sources = reference_inputs(args.spec, args.original_root)
    verify_capture_archive(args.capture, spec)
    complete_keys = matrix_keys(spec["designs"], meshy_sources)
    if len(complete_keys) != 1026:
        raise ValueError("The complete production pose contract changed")
    designs = args.designs.split(",") if args.designs else spec["designs"]
    if not unique_strings(designs, "Selected designs") <= set(spec["designs"]):
        raise ValueError("Invalid design selection")
    selected_keys = matrix_keys(designs, meshy_sources, args.fleet_only)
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
            original_node, _ = mesh_node(original, "LOD1")
            original_transform = node_transforms(original.document)[original_node]
            candidate_path = args.family_root / "fleet" / (design + ".glb")
            fleet = StaticGLB(args.candidate_root / candidate_path)
            source_contract(fleet, original, expected_fleet_sha, -1)
            assets[candidate_path.as_posix()] = fleet.sha256
            fleet_transforms = node_transforms(fleet.document)
            poses = []
            for phase in PHASES:
                key = "%s_%s_lod0" % (design, phase)
                source_pose = samples["%s_%s_lod1" % (design, phase)]
                body_piece = next(piece for piece in source_pose["pieces"] if piece["node"].endswith("/LOD1"))
                body_inverse = (captured_transform(body_piece["transform"]) @ original_transform.inverted()).inverted()
                skin_raw = archive.read("tail/" + samples[key]["skin"])
                known_skin_sha = spec["source_skin_sha256"].get(key)
                if known_skin_sha is not None and hashlib.sha256(skin_raw).hexdigest() != known_skin_sha:
                    raise ValueError("Captured platform skin differs from its measured digest")
                skin = [body_inverse @ Vector(point) for point in skin_points(skin_raw, vertex_count)]
                poses.append((phase, skin, BVHTree.FromPolygons(skin, driver_faces, all_triangles=True)))
            families = ["authored"]
            if not args.fleet_only and design in meshy_sources:
                families.append("meshy")
            for family in families:
                previous_triangles = None
                for level in range(3):
                    points, faces = [], []
                    if family == "authored":
                        node_index, mesh_index = mesh_node(fleet, "LOD%d" % level)
                        facts = hull_contract(fleet, mesh_index, family, level)
                        original_triangles = source_triangle_count(original, mesh_index)
                        append_mesh(fleet, mesh_index, fleet_transforms[node_index], points, faces)
                    else:
                        relative = args.family_root / ("meshy" if level == 0 else "meshy_lods") / (
                            design + ("" if level == 0 else "_lod%d" % level) + ".glb")
                        source = StaticGLB(args.candidate_root / relative)
                        original_relative, source_sha = meshy_sources[design][level]
                        original_meshy = StaticGLB(args.original_root / original_relative)
                        source_contract(source, original_meshy, source_sha, level)
                        assets[relative.as_posix()] = source.sha256
                        nodes = [(index, node["mesh"]) for index, node in enumerate(source.document["nodes"]) if "mesh" in node]
                        if len(nodes) != 1:
                            raise ValueError("Expected one exported Meshy exterior node")
                        node_index, mesh_index = nodes[0]
                        facts = hull_contract(source, mesh_index, family, level, previous_triangles)
                        original_triangles = source_triangle_count(original_meshy, mesh_index)
                        transform = captured_transform(spec["meshy_transforms"][design])
                        transform = transform @ node_transforms(source.document)[node_index]
                        append_mesh(source, mesh_index, transform, points, faces)
                    previous_triangles = facts["triangles"]
                    facts["source_triangles"] = original_triangles
                    facts["triangle_delta"] = facts["triangles"] - original_triangles
                    mesh_facts["%s_%s_lod%d" % (design, family, level)] = facts
                    # Showroom detail is part of the close hull even when a
                    # racing scene hides it. Validate its delivered bytes too.
                    if level == 0:
                        detail_node, detail_mesh = mesh_node(fleet, "ShowroomDetail")
                        geometry_contract(fleet, detail_mesh)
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
                        rows.append(row)
                        if crossings or inside or open_components:
                            failures.append(row)
                    print(json.dumps({"design": design, "family": family, "lod": level,
                                      "crossings": sum(row["crossings"] for row in rows[-len(poses):]),
                                      "inside": sum(row["inside_vertices"] for row in rows[-len(poses):]),
                                      "open_components": open_components}), flush=True)
    result = {**matrix_result(rows, selected_keys, complete_keys, failures),
              "samples": rows, "failures": failures, "candidate_asset_sha256": assets,
              "exported_mesh_contracts": mesh_facts,
              "triangle_budget_scope": "Only Meshy LOD1/2 use the existing 8000/3000 and strictly-decreasing production limits. Authored source/output counts are reported without inventing an absolute threshold.",
              "spec_sha256": SPEC_SHA256, "lod_manifest_sha256": LOD_MANIFEST_SHA256,
              "capture_sha256": spec["capture_sha256"],
              "source_archive_sha256": spec["source_archive_sha256"],
              "full_skin_topology": "full_faces" in topology, "runtime_accepted": False,
              "verifier_sha256": digest(__file__),
              "limits": "Independent exported-float32 hull test against the pinned original skin. Old captures omit attachment transition faces. Full-skin Godot capture, contact tests, source-surface/render comparison and device performance remain separate gates."}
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
