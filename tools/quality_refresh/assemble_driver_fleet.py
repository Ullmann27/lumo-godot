"""Assemble three complete measured driver families without overwriting registries.

This local filesystem operation never publishes, starts a runner, downloads a
source or converts an incomplete numeric/visual review into acceptance.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lumo_kart_art/review"))
import build_driver_import_contract as import_contract

GROUPS = {
    "comet": {"comet", "boru_rally", "nala_comet", "zuri_volt", "terra", "koloss",
              "kupferpfeil", "duenenspur", "schneewacht", "mooslaeufer", "werkmeister"},
    "glider": {"glider", "gecko_velo", "noa_tide", "iva_aurora",
               "kristallfalter", "hafenflitzer", "wolkenkurier"},
    "turbo": {"turbo", "blitz", "phantom", "stella", "glutstrom", "mondsprint"},
}
MESHY = {"comet", "boru_rally", "nala_comet", "zuri_volt", "terra", "koloss",
         "glider", "gecko_velo", "noa_tide", "iva_aurora",
         "turbo", "blitz", "phantom", "stella"}
PHASES = {"seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate"}
VIEWS = {"rear", "side", "rear_quarter", "cockpit"}
BASE = Path("assets/kart/production/tail_passage")
SPEC = BASE / "r02_driver_clearance.json"
FIT = BASE / "runtime_fit.json"
LOD = BASE / "lod_families.json"
IMPORTS = BASE / "surface_imports.json"
MESHY_MANIFEST = Path("assets/kart/production/meshy/manifest.json")
GENERATED = {
    str(FIT), str(LOD), str(IMPORTS), str(MESHY_MANIFEST),
    "scripts/games/kart_driver_fit_bounds.gd",
    "scripts/games/kart_driver_lod_family.gd",
}


def digest(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def selected_path(root, relative):
    path = PurePosixPath(relative)
    require(not path.is_absolute() and ".." not in path.parts and "\\" not in relative,
            "A candidate member escaped its root")
    target = root / Path(path)
    require(target.is_file() and not target.is_symlink(), "Missing or symlinked candidate member: " + relative)
    return target


def matrix_keys(rows, fields):
    values = [tuple(row[field] for field in fields) for row in rows]
    require(len(values) == len(set(values)), "Repeated measured pose/view")
    return set(values)


def validate_group(folder):
    candidate = folder / "candidate"
    review = read(folder / "authoring_review.json")
    require(review["status"] == "NUMERICAL_CANDIDATE_PASS_VISUAL_REVIEW_PENDING"
            and review["engine_checked"] is True and review["accepted"] is False,
            "Only an explicitly unaccepted complete numerical review can be assembled")
    require(review["godot"] == "4.6.3.stable.official.7d41c59c4"
            and review["blender"] == "Blender 4.3.2", "Wrong measured engine/authoring version")
    designs = set(review["designs"])
    groups = [name for name, values in GROUPS.items() if designs == values]
    require(len(groups) == 1 and len(designs) == len(review["designs"]), "Unknown or partial fleet group")
    require(review.get("current_operand_donor_capture_sha256"), "Current corrected skin operands were not recorded")
    require(all(stage["status"] == "PASS" for stage in review["stages"]), "A numerical review stage failed")

    clearance = read(folder / "current_clearance.json")
    require(clearance["status"] == "PASS" and not clearance["failures"], "Actual current clearance failed")
    require(clearance["full_body_clearance_checked"] and clearance["physical_support_checked"]
            and clearance["closed_production_hulls_required"]
            and clearance["vehicle_geometry_contract"] == "unsnapped_gpu_triangles_v1",
            "A required current geometry gate was absent")
    expected = {(design, phase, lod) for design in designs for phase in PHASES for lod in (0, 1, 2)}
    require(matrix_keys(clearance["samples"], ("design", "phase", "lod")) == expected
            and clearance["sample_count"] == len(expected), "Incomplete current pose/LOD matrix")
    for sample in clearance["samples"]:
        for key in ("tail_vehicle_intersections", "body_vehicle_intersections",
                    "contained_tail_vertices", "contained_body_vertices", "free_tail_body_intersections"):
            require(sample[key] == 0, "A recorded current skin collision was hidden by the summary")
        require(sample["selected_production_hulls"] >= 1, "No selected primary hull was checked")
        support = sample["physical_support_result"]
        require(support["checked"] and not support["failures"]
                and {contact["part"] for contact in support["contacts"]} == {"Pedal_L", "Pedal_R", "SeatCushion"},
                "The actual seat or pedal contact is incomplete")
    visual = read(folder / "current_engine_views/visual_index.json")
    require(visual["status"] == "CAPTURED_FOR_VISUAL_REVIEW" and not visual["failures"],
            "Original rendered view acquisition failed")
    expected_views = {(design, phase, lod, view) for design, phase, lod in expected for view in VIEWS}
    require(matrix_keys(visual["samples"], ("design", "phase", "lod", "view")) == expected_views
            and visual["expected_images"] == len(expected_views), "Incomplete actual review image matrix")
    for image in visual["samples"]:
        require(image["resolution"] == [1280, 720], "Unexpected actual review resolution")
        selected_path(folder / "current_engine_views", image["file"])

    installed = review["installed_candidate_sha256"]
    for relative, expected_hash in installed.items():
        require(digest(selected_path(candidate, relative)) == expected_hash,
                "Generated candidate changed after its recorded engine review: " + relative)
    expected_glbs = {f"assets/kart/production/fleet/{design}.glb" for design in designs}
    expected_glbs |= {f"assets/kart/production/meshy/{design}.glb" for design in designs & MESHY}
    expected_glbs |= {f"{BASE.as_posix()}/lods/{design}_lod{level}.glb"
                      for design in designs & MESHY for level in (1, 2)}
    require({path for path in installed if path.endswith(".glb")} == expected_glbs,
            "Wrong actual generated GLB set")
    for relative in expected_glbs:
        capture_path = "res://" + relative
        if "/fleet/" in relative and Path(relative).stem in MESHY:
            # This authored fallback exists, but was not the selected primary
            # shell in the required coherent-family capture.
            continue
        require(clearance["asset_sha256"].get(capture_path) == installed[relative],
                "Actual skin geometry was evaluated against a different GLB")

    spec = read(candidate / SPEC)
    require(spec["revision"] == "driver_passage_r03_current_controls"
            and spec["current_body_provenance"], "Historical-only operand package is not a fleet revision")
    fit, lod, imports = read(candidate / FIT), read(candidate / LOD), read(candidate / IMPORTS)
    require(set(fit["fits"]) == designs & MESHY and fit["spec_sha256"] == digest(candidate / SPEC),
            "Wrong original fit registry scope")
    require(lod["schema_version"] == 1 and lod["revision"] == "opened_hull_coherent_lods_r02"
            and set(lod["families"]) == designs & MESHY, "Wrong coherent LOD registry scope")
    require(imports["schema_version"] == 2 and imports["revision"] == import_contract.REVISION,
            "Missing explicit authored-LOD selected-hull import contract")
    compression_report = folder / "import_surface_after.json"
    if not compression_report.is_file():
        compression_report = folder / "import_surface_before.json"
    measured_imports = import_contract.build(candidate, folder / "explicit_lod_owner.json",
        compression_report, folder / "import_surface_explicit_lods/capture.json")
    require(imports == measured_imports,
            "The final candidate import contract differs from the exact independent LOD-owner evidence")
    expected_imports = {path + ".import" for path in expected_glbs
                        if not ("/fleet/" in path and Path(path).stem in MESHY)}
    require(set(installed) == expected_glbs | expected_imports | GENERATED | {str(SPEC)},
            "An unrelated or missing generated member entered the selected candidate")
    import_rows = {row["path"]: row for row in imports["files"]}
    require(len(import_rows) == len(imports["files"]) and set(import_rows) == expected_imports,
            "Wrong selected-hull import configuration set")
    for path, row in import_rows.items():
        require(installed.get(path) == row["sha256"]
                and installed.get(row["source_path"]) == row["source_sha256"],
                "Import configuration is not bound to the measured candidate")
    return {"group": groups[0], "folder": folder, "candidate": candidate, "review": review,
            "clearance": clearance, "visual": visual, "installed": installed,
            "fit": fit, "lod": lod, "imports": imports}


def write_data_scripts(output, fit, lod):
    fit_source = ('extends RefCounted\n## Generated original fit boxes for authored driver openings.\n'
        + 'const REVISION: String = ' + json.dumps(fit["revision"]) + '\n'
        + 'const ENTRIES: Dictionary = ' + json.dumps(fit["fits"], indent="\t") + '\n\n'
        + 'static func for_design(design: String) -> Dictionary:\n'
        + '\tvar entry: Dictionary = ENTRIES.get(design, {})\n'
        + '\tif entry.is_empty():\n\t\treturn {}\n'
        + '\treturn {"target_box": AABB(_vector(entry.target_min), _vector(entry.target_size)),\n'
        + '\t\t"source_box": AABB(_vector(entry.source_min), _vector(entry.source_size)), "revision": REVISION}\n\n'
        + 'static func _vector(values: Array) -> Vector3:\n'
        + '\treturn Vector3(float(values[0]), float(values[1]), float(values[2]))\n')
    entries = {}
    for design, family in lod["families"].items():
        entries[design] = {"near_path": "res://" + family["near_path"],
            "near_sha256": family["near_sha256"], "material_slots": family["material_slots"],
            "paths": ["res://" + row["path"] for row in family["levels"]],
            "sha256": [row["sha256"] for row in family["levels"]],
            "triangles": [row["triangles"] for row in family["levels"]]}
    lod_source = ('extends RefCounted\n## Generated coherent derivatives of the same opened near hull.\n'
        + 'const REVISION: String = ' + json.dumps(lod["revision"]) + '\n'
        + 'const ENTRIES: Dictionary = ' + json.dumps(entries, indent="\t") + '\n\n'
        + 'static func for_design(design: String) -> Dictionary:\n'
        + '\treturn ENTRIES.get(design, {}).duplicate(true)\n')
    for relative, text in [("scripts/games/kart_driver_fit_bounds.gd", fit_source),
                           ("scripts/games/kart_driver_lod_family.gd", lod_source)]:
        path = output / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")


def assemble(folders, output):
    require(len(folders) == 3 and len({folder.resolve() for folder in folders}) == 3,
            "Exactly three distinct platform result folders are required")
    require(not output.exists(), "Output must be a fresh directory")
    groups = [validate_group(folder) for folder in folders]
    require({group["group"] for group in groups} == set(GROUPS), "Missing or duplicate platform result")
    commits = {group["review"]["source_commit"] for group in groups}
    require(len(commits) == 1, "Platform results used different source commits")
    for relative in (SPEC,):
        require(len({digest(group["candidate"] / relative) for group in groups}) == 1,
                "Platform results did not use the same complete current operand specification")
    source_codes = []
    for group in groups:
        source_codes.append({path: value for path, value in group["review"]["source_code_sha256"].items()
                             if path not in GENERATED})
    require(all(value == source_codes[0] for value in source_codes[1:]),
            "Measured non-generated source code differs across platform jobs")

    near_manifests = [read(group["candidate"] / MESHY_MANIFEST) for group in groups]
    normalized = []
    for manifest in near_manifests:
        value = json.loads(json.dumps(manifest))
        for vehicle in value["vehicles"]:
            vehicle.pop("bytes", None)
            vehicle.pop("sha256", None)
        normalized.append(value)
    require(all(value == normalized[0] for value in normalized[1:]),
            "An unrelated Meshy manifest or garage field changed")
    near = near_manifests[0]
    near_vehicles = {vehicle["id"]: vehicle for vehicle in near["vehicles"]}
    require(set(near_vehicles) == MESHY, "Unexpected established near-hull catalogue")
    fit = {"revision": groups[0]["fit"]["revision"], "spec_sha256": digest(groups[0]["candidate"] / SPEC), "fits": {}}
    lod = {"schema_version": 1, "revision": "opened_hull_coherent_lods_r02", "families": {}}
    engines = {group["imports"]["engine"] for group in groups}
    require(len(engines) == 1, "Selected hulls used different actual import engines")
    imports = {"schema_version": 2, "revision": import_contract.REVISION,
               "engine": next(iter(engines)), "source_contracts": [], "files": [],
               "limits": "Merged exact selected primary-hull imports from three individually checked groups: uncompressed source-bound Float32 base surfaces and no internally generated index LODs. Each source contract retains its separate compression and LOD-owner comparison. Visual review, equipped parts, continuous animation, racing-camera integration and device performance remain separate."}
    copy_sources = {}
    for group, manifest in zip(groups, near_manifests):
        fit["fits"].update(group["fit"]["fits"])
        lod["families"].update(group["lod"]["families"])
        imports["files"].extend(group["imports"]["files"])
        imports["source_contracts"].append({"group": group["group"],
            "sha256": digest(group["candidate"] / IMPORTS),
            **{key: group["imports"][key] for key in (
                "compression_before_report_sha256", "compression_after_report_sha256",
                "compression_cause_status", "lod_owner_report_sha256",
                "lod_owner_status", "capture_sha256")}})
        for vehicle in manifest["vehicles"]:
            if vehicle["id"] in GROUPS[group["group"]]:
                near_vehicles[vehicle["id"]]["bytes"] = vehicle["bytes"]
                near_vehicles[vehicle["id"]]["sha256"] = vehicle["sha256"]
        for relative, expected in group["installed"].items():
            if relative in GENERATED:
                continue
            if relative in copy_sources:
                require(copy_sources[relative][1] == expected, "Conflicting source for one candidate path")
            copy_sources[relative] = (selected_path(group["candidate"], relative), expected)

    fit["fits"] = dict(sorted(fit["fits"].items()))
    lod["families"] = dict(sorted(lod["families"].items()))
    imports["files"].sort(key=lambda row: row["path"])
    imports["source_contracts"].sort(key=lambda row: row["group"])
    require(len(fit["fits"]) == 14 and len(lod["families"]) == 14 and len(imports["files"]) == 52,
            "The merged fleet registry is incomplete")
    output.mkdir(parents=True)
    for relative, (source, expected) in sorted(copy_sources.items()):
        destination = output / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
        require(digest(destination) == expected, "Copy changed candidate bytes")
    write(output / FIT, fit)
    write(output / LOD, lod)
    write(output / IMPORTS, imports)
    write(output / MESHY_MANIFEST, near)
    write_data_scripts(output, fit, lod)
    files = {path.relative_to(output).as_posix(): {"sha256": digest(path), "bytes": path.stat().st_size}
             for path in sorted(output.rglob("*")) if path.is_file()}
    require(sum(path.endswith(".glb") for path in files) == 66, "The assembled fleet has missing GLBs")
    report = {"status": "FLEET_PACKAGE_ASSEMBLED_NUMERICAL_REVIEW_ONLY", "accepted": False,
              "source_commit": next(iter(commits)), "designs": sorted(set.union(*GROUPS.values())),
              "actual_pose_samples": sum(group["clearance"]["sample_count"] for group in groups),
              "actual_captured_images": sum(group["visual"]["expected_images"] for group in groups),
              "visually_reviewed": False, "device_checked": False,
              "source_reports": [{"group": group["group"],
                                  "authoring_sha256": digest(group["folder"] / "authoring_review.json"),
                                  "clearance_sha256": digest(group["folder"] / "current_clearance.json"),
                                  "visual_index_sha256": digest(group["folder"] / "current_engine_views/visual_index.json")}
                                 for group in groups],
              "files": files,
              "remaining": ["Review actual pose/LOD images and final racing-camera integration",
                            "Continuous animation, equipment and target-device measurements"]}
    write(output / "fleet_package.json", report)
    print("[DriverFleetAssembly]", report["status"], "designs=24 samples=648", flush=True)
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", action="append", type=Path, required=True,
                        help="Extracted driver-authoring folder of one complete platform result")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    assemble(args.group, args.output)
