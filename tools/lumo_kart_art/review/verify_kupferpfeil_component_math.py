"""Small mathematical and regression checks for the isolated Kupferpfeil authoring path.

This does not start Blender or Godot and cannot grant runtime/model acceptance.
"""
from __future__ import annotations
import argparse
import ast
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import sys
import subprocess
import tempfile
from types import SimpleNamespace
from unittest.mock import patch
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "karts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import component_seat_profile as p
import derive_kupferpfeil_sections as derive

BASELINE_SHA256 = "90576dd3e8549434d7025de576b98547d95ec2759d16ea7f90da29d130fa6da6"


def contains(points, profile, tolerance=1e-9):
    q = np.asarray(points, dtype=float)
    sections = profile["tail_sections"]
    z = np.array([row["z_m"] for row in sections])
    h = np.array([row["supports_m"] for row in sections])
    angles = np.arange(h.shape[1]) * math.tau / h.shape[1]
    normals = np.column_stack((np.cos(angles), np.sin(angles)))
    inside = (q[:, 2] >= z[0]-tolerance) & (q[:, 2] <= z[-1]+tolerance)
    i = np.clip(np.searchsorted(z, q[:, 2], side="right")-1, 0, len(z)-2)
    t = (q[:, 2]-z[i])/(z[i+1]-z[i])
    bounds = h[i]*(1-t[:, None])+h[i+1]*t[:, None]
    return inside & np.all(q[:, :2] @ normals.T <= bounds+tolerance, axis=1)


def cockpit_trace(source):
    tree = ast.parse(source)
    cls = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "Coachwork")
    function = next(node for node in cls.body if isinstance(node, ast.FunctionDef) and node.name == "cockpit")
    calls = []
    def record(name):
        return lambda *args, **kwargs: calls.append((name, args, kwargs))
    k = SimpleNamespace(loft=record("loft"))
    receiver = SimpleNamespace(component_profile=None, root="root",
        mats={key: key for key in ("p", "t", "a", "c", "m", "s", "l", "b")},
        box=record("box"), bulb=record("bulb"), tube=record("tube"), loft=record("self.loft"))
    namespace = {"k": k, "profile": p}
    exec(compile(ast.Module(body=[function], type_ignores=[]), "<cockpit>", "exec"), namespace)
    namespace["cockpit"](receiver)
    return calls


def geometry_samples():
    result = {}
    vertices = []
    for z, width, height, y in p.sampled_rows(p.COVER_ROWS):
        for col in range(24):
            angle = math.tau * col / 24
            x = math.copysign(abs(math.cos(angle))**.54, math.cos(angle))*width
            yy = y + math.copysign(abs(math.sin(angle))**.54, math.sin(angle))*height
            vertices.append((x, yy, z))
    result["cover_vertices"] = vertices
    for side in (-1, 1):
        for label, wf, hf, offset in (("carbon", 1, 1, 0), ("pad", .8, .68, -.026)):
            vertices = []
            for y, x, z, width, depth in p.sampled_rows(p.BOLSTER_ROWS, 5):
                for col in range(24):
                    angle = math.tau * col / 24
                    vertices.append((side*x+width*wf*math.cos(angle), y,
                                     z+offset+depth*hf*math.sin(angle)))
            result[f"bolster_{side}_{label}"] = vertices
    vertices = []
    for z in (.70, .79, .88, .97):
        row = p.row_at(p.COVER_ROWS, z)
        y = row[2]+row[3]+.012
        vertices.extend((x, y+dy, z+dz) for x in (-.21, 0, .21)
                        for dy in (-.012, .012) for dz in (-.0155, .0155))
    result["rib_bounding_samples"] = vertices
    return result


def run_checks(args):
    checks = []
    def check(name, condition, detail=None):
        checks.append({"name": name, "passed": bool(condition), "detail": detail})
        if not condition:
            raise AssertionError(name + ": " + str(detail))
    def rejected(name, operation):
        try:
            operation()
        except ValueError:
            check(name, True)
        else:
            check(name, False, "invalid input was accepted")

    current_path = Path(p.__file__).with_name("build_fleet.py")
    current = current_path.read_text()
    expected_pin = next(node.value.value for node in ast.parse(current).body
                        if isinstance(node, ast.Assign)
                        and any(isinstance(target, ast.Name)
                                and target.id == "COMPONENT_PROFILE_SHA256" for target in node.targets))
    profile = p.load_profile(args.profile, expected_pin)
    triangles, hashes, count = derive.load_sources(args.capture_dir, args.r03_spec)
    check("nine_pinned_original_skins", len(hashes) == 9 and count == 2463,
          {"poses": len(hashes), "tail_triangles": count, "full_skin_triangles": 34320})
    check("profile_binds_current_authoring_code",
          profile["provenance"]["component_module_sha256"] == p.digest(p.__file__)
          and profile["provenance"]["generator_sha256"] == p.digest(derive.__file__))
    vertices, faces = p.tunnel_mesh(profile)
    edges = Counter(tuple(sorted((a, b))) for face in faces
                    for a, b in zip(face, face[1:]+face[:1]))
    check("operand_closed_edge_topology", bool(edges) and set(edges.values()) == {2},
          {"vertices": len(vertices), "faces": len(faces), "edges": len(edges)})
    quantized = np.asarray(vertices, dtype=np.float32).astype(float)
    welded = [tuple(round(float(v), 7) for v in point) for point in quantized]
    check("operand_has_no_float32_round7_vertex_collapse", len(set(welded)) == len(welded))
    sample_vertices = triangles.reshape(-1, 3)
    probes = [np.zeros(3)]
    probes.extend(np.eye(3)*p.TAIL_RESERVE)
    probes.extend(-np.eye(3)*p.TAIL_RESERVE)
    examined = 0
    for start in range(0, len(sample_vertices), 2048):
        chunk = sample_vertices[start:start+2048]
        for offset in probes:
            candidates = chunk+offset
            if not contains(candidates, profile).all():
                check("actual_tail_axis_reserve_samples", False,
                      {"chunk": start, "offset": offset.tolist()})
            examined += len(candidates)
    check("actual_tail_axis_reserve_samples", True,
          {"evaluated_points": examined,
           "limit": "Sampled authoring containment only, not complete model BVH"})
    classification = {name: {"samples": len(points), "inside_tail_operand": int(contains(points, profile).sum())}
                      for name, points in geometry_samples().items()}
    check("planned_back_cover_and_ribs_vertices_outside_operand",
          all(row["inside_tail_operand"] == 0 for row in classification.values()), classification)
    rejected("invalid_section_resolution_fails", lambda: derive.derive(triangles[:1], radial_steps=7))
    invalid = dict(profile)
    invalid["tail_sections"] = [dict(profile["tail_sections"][0]), dict(profile["tail_sections"][0])]
    rejected("duplicate_z_station_fails", lambda: p.tunnel_mesh(invalid))
    original_read = Path.read_bytes
    skin_path = args.capture_dir / "kupferpfeil_seated_lod0_skin.bin"
    def changed_read(path):
        raw = original_read(path)
        return raw[:-1]+bytes([raw[-1]^1]) if path == skin_path else raw
    with patch.object(Path, "read_bytes", changed_read):
        rejected("one_mutated_original_skin_byte_fails",
                 lambda: derive.load_sources(args.capture_dir, args.r03_spec))
    with tempfile.TemporaryDirectory(prefix="lumo-component-check-") as folder:
        root = Path(folder)
        bad_profile = root / "changed-profile.json"
        changed = json.loads(args.profile.read_text())
        for row in changed["tail_sections"]:
            row["supports_m"] = [value * .5 for value in row["supports_m"]]
        bad_profile.write_text(json.dumps(changed))
        rejected("shrunk_supports_with_unchanged_labels_fail",
                 lambda: p.load_profile(bad_profile, expected_pin))
        changed = json.loads(args.profile.read_text())
        changed["provenance"]["component_module_sha256"] = "0" * 64
        bad_profile.write_text(json.dumps(changed))
        rejected("stale_component_code_binding_fails_even_with_rebound_file_pin",
                 lambda: p.load_profile(bad_profile, p.digest(bad_profile)))
        source = root / "source"
        source.mkdir()
        sentinel = source / "original.glb"
        sentinel.write_bytes(b"original source")
        rejected("candidate_output_inside_source_fails",
                 lambda: p.prepare_candidate_output(source / "candidate", source))
        output = p.prepare_candidate_output(root / "candidate", source)
        rejected("existing_candidate_root_is_preserved",
                 lambda: p.prepare_candidate_output(output, source))
        (output / "assets").symlink_to(source, target_is_directory=True)
        rejected("symlinked_output_parent_fails",
                 lambda: p.candidate_output_path(output, "assets/kart/production/fleet/kupferpfeil.glb"))
        check("symlink_rejection_preserves_original_source", sentinel.read_bytes() == b"original source")
        clean = p.prepare_candidate_output(root / "clean-candidate", source)
        target = p.candidate_output_path(clean, "assets/kart/production/fleet/kupferpfeil.glb")
        target.write_bytes(b"candidate retained")
        rejected("existing_candidate_artifact_is_preserved",
                 lambda: p.candidate_output_path(clean, "assets/kart/production/fleet/kupferpfeil.glb"))
        rejected("different_blender_version_fails", lambda: p.require_candidate_blender((4, 3, 3)))
        check("pinned_blender_version_is_allowed", p.require_candidate_blender((4, 3, 2)) is None)
        old_pass = root / "old-pass.json"
        old_pass.write_text('{"status":"MATHEMATICAL_AUTHORING_CHECKS_PASS"}\n')
        failed = subprocess.run([sys.executable, __file__, "--capture-dir", str(args.capture_dir),
            "--r03-spec", str(args.r03_spec), "--profile", str(bad_profile),
            "--baseline-build-fleet", str(args.baseline_build_fleet), "--output", str(old_pass)],
            capture_output=True, text=True, check=False)
        check("failed_rerun_replaces_old_pass_with_fail",
              failed.returncode != 0 and json.loads(old_pass.read_text())["status"] == "FAIL")
    baseline = args.baseline_build_fleet.read_text()
    check("original_generator_baseline_pin",
          hashlib.sha256(args.baseline_build_fleet.read_bytes()).hexdigest() == BASELINE_SHA256)
    old_trace, new_trace = cockpit_trace(baseline), cockpit_trace(current)
    check("default_cockpit_authoring_calls_are_identical",
          old_trace == new_trace, {"original_calls": len(old_trace), "current_calls": len(new_trace)})
    for path in (current_path, Path(p.__file__), Path(derive.__file__)):
        compile(path.read_text(), str(path), "exec")
    check("candidate_sources_compile", True)

    result = {"status": "MATHEMATICAL_AUTHORING_CHECKS_PASS",
              "math_environment": {"python": sys.version, "numpy": np.__version__},
              "checks": checks, "check_count": len(checks),
              "profile_sha256": p.digest(args.profile),
              "generator_sha256": p.digest(current_path),
              "component_module_sha256": p.digest(p.__file__),
              "section_generator_sha256": p.digest(derive.__file__),
              "checker_sha256": p.digest(__file__),
              "source_skin_sha256": hashes,
              "blender_started": False, "godot_started": False,
              "production_registered": False,
              "limits": "No actual candidate GLB, full-surface BVH, seat support, render or fleet acceptance. Vertex containment is a pre-export diagnostic only."}
    return result


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--capture-dir", required=True, type=Path)
    cli.add_argument("--r03-spec", required=True, type=Path)
    cli.add_argument("--profile", required=True, type=Path)
    cli.add_argument("--baseline-build-fleet", required=True, type=Path)
    cli.add_argument("--output", required=True, type=Path)
    args = cli.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps({"status": "RUNNING", "production_registered": False})+"\n")
    try:
        result = run_checks(args)
        print(json.dumps({"status": result["status"], "checks": len(result["checks"]),
                          "profile_sha256": result["profile_sha256"]}))
        args.output.write_text(json.dumps(result, indent=2)+"\n")
    except Exception as error:
        args.output.write_text(json.dumps({"status": "FAIL", "production_registered": False,
                                          "error": type(error).__name__ + ": " + str(error)})+"\n")
        raise


if __name__ == "__main__":
    main()
