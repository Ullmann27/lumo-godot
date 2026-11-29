"""Verify that explicitly authored hull levels are the only imported hull LODs.

The earlier compression A/B remains an immutable independent cause report.
This follow-up permits exactly one further import option change, compares
material-separated, winding-preserving Float32 base triangles, and requires
zero internally generated index-LOD entries. Driver/contact and image gates
remain separate and mandatory.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_imported_driver_surfaces import inspect, read_indices, read_vectors, sha256


def canonical_triangles(points, indices):
    """Exact Float32 coordinates; cyclic rotation only, never winding reversal."""
    encoded = [struct.pack("<fff", *point) for point in points]
    triangles = []
    for offset in range(0, len(indices), 3):
        vertices = [encoded[index] for index in indices[offset:offset + 3]]
        triangles.append(min(b"".join(vertices[rotation:] + vertices[:rotation])
                             for rotation in range(3)))
    return hashlib.sha256(b"".join(sorted(triangles))).hexdigest()


def capture_signatures(folder):
    raw = json.loads((folder / "capture.json").read_text())
    records = {}
    for asset in raw["assets"]:
        meshes = []
        for mesh in asset["meshes"]:
            surfaces = []
            for surface in mesh["surfaces"]:
                vertex_path = folder / surface["vertex_file"]
                index_path = folder / surface["index_file"]
                if vertex_path.parent != folder or index_path.parent != folder:
                    raise ValueError("Surface capture escaped its explicit directory")
                if sha256(vertex_path) != surface["vertex_sha256"] or sha256(index_path) != surface["index_sha256"]:
                    raise ValueError("A captured base surface does not match its original digest")
                points = read_vectors(vertex_path)
                indices = read_indices(index_path, len(points))
                surfaces.append({"surface": surface["surface"], "material": surface["material"],
                                 "triangles": len(indices) // 3,
                                 "float32_winding_triangle_sha256": canonical_triangles(points, indices)})
            meshes.append({"node": mesh["node"], "surfaces": surfaces})
        records[asset["path"]] = meshes
    return records


def validate_pair(before, actual, before_signatures, actual_signatures):
    path = actual["path"]
    if before["path"] != path or before["source_sha256"] != actual["source_sha256"]:
        raise ValueError(path + ": the delivered GLB changed between the two LOD-owner imports")
    before_options = dict(before["import_options"])
    if not before_options.get("meshes/force_disable_compression", False):
        raise ValueError(path + ": the reference import does not preserve exact uncompressed boundaries")
    if not before_options.get("meshes/generate_lods", True):
        raise ValueError(path + ": generated LODs were not enabled before this separate control")
    expected = {**before_options, "meshes/generate_lods": False}
    if actual["import_options"] != expected:
        raise ValueError(path + ": an unrelated import setting changed")
    for row in (before, actual):
        if not row["source"]["closed"] or not row["imported"]["closed"]:
            raise ValueError(path + ": the source or an imported base hull is not closed")
        if any(row["compressed_surfaces"]) or not all(row["exact_position_sets_preserved_per_surface"]):
            raise ValueError(path + ": exact original Float32 positions were not preserved")
    if actual["generated_lod_entries"] != [0] * len(actual["generated_lod_entries"]):
        raise ValueError(path + ": automatic internal index LODs remain active")
    if not actual["generated_lod_entries"]:
        raise ValueError(path + ": no actual hull surface was captured")
    if before["surface_formats"] != actual["surface_formats"]:
        raise ValueError(path + ": a base render-surface format changed")
    if before_signatures != actual_signatures:
        raise ValueError(path + ": material-separated, oriented base triangles changed")
    return {"path": path, "source_sha256": actual["source_sha256"],
            "base_triangles_unchanged": True, "material_surface_identity_unchanged": True,
            "float32_positions_exact": True, "closed_before_and_after": True,
            "generated_lod_entries_before": before["generated_lod_entries"],
            "generated_lod_entries_after": actual["generated_lod_entries"],
            "render_base_buffer_bytes_before": before["render_buffer_bytes"],
            "render_base_buffer_bytes_after": actual["render_buffer_bytes"],
            "base_surface_signatures": actual_signatures,
            "import_configuration_sha256": actual["import_configuration_sha256"]}


def run(args):
    failures = []
    report = {"status": "FAIL", "accepted": False, "gameplay_acceptance": False,
              "device_measurement": False, "assets": [], "failures": failures,
              "method": "Independent follow-up to the immutable compression-only cause comparison. Same GLB bytes and material-separated oriented Float32 base triangles, all other import settings unchanged, no epsilon welding, no internally generated index LODs.",
              "remaining": "Current evaluated driver/body/tail/support and actual view gates remain mandatory."}
    try:
        before, before_engine = inspect(args.before_capture, args.source_root)
        actual, engine = inspect(args.capture, args.source_root)
        if before_engine != engine:
            raise ValueError("The two imports used different actual engine versions")
        report["engine"] = engine
        report["before_capture_sha256"] = sha256(args.before_capture / "capture.json")
        report["actual_capture_sha256"] = sha256(args.capture / "capture.json")
        compression = json.loads(args.compression_report.read_text())
        if compression["status"] not in (
                "COMPRESSION_SEAM_CAUSE_CONFIRMED_AND_CONTROLLED_IMPORT_CLOSED", "EXACT_IMPORT_ALREADY_CLOSED") or compression["failures"]:
            raise ValueError("The separate compression comparison has not passed")
        report["compression_cause_report_sha256"] = sha256(args.compression_report)
        compression_sources = {row["path"]: row["source_sha256"] for row in compression["assets"]}
        old = {row["path"]: row for row in before}
        new = {row["path"]: row for row in actual}
        if set(old) != set(new) or not old or compression_sources != {path: row["source_sha256"] for path, row in old.items()}:
            raise ValueError("The explicit source-bound asset sets differ")
        old_signatures = capture_signatures(args.before_capture)
        new_signatures = capture_signatures(args.capture)
        for path in sorted(old):
            report["assets"].append(validate_pair(old[path], new[path], old_signatures[path], new_signatures[path]))
        report["status"] = "EXPLICIT_AUTHORED_LODS_ONLY_BASE_GEOMETRY_UNCHANGED"
    except Exception as error:
        failures.append(type(error).__name__ + ": " + str(error))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print("[DriverExplicitLOD]", "PASS" if not failures else "FAIL", report["status"], flush=True)
    return not failures


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before-capture", type=Path, required=True)
    parser.add_argument("--capture", type=Path, required=True)
    parser.add_argument("--compression-report", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    arguments = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    raise SystemExit(0 if run(arguments) else 1)
