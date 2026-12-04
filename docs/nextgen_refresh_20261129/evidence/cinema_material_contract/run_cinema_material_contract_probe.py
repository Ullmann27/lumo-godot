#!/usr/bin/env python3
"""Run the exact Cinema test helper against existing Godot imports.

No editor/import command is invoked. Product scripts and source resources are
hashed before and after; mutations exist only on in-memory resource copies.
The negative logs intentionally contain one source-bound expected assertion.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

CANDIDATE_GIT_BLOB = "a8644be8d9edc4b2d38aab25dbebf42874d3cbca"
BASELINE_GIT_BLOB = "f63a2ebf9094925af36b9ee544ce198efa7fed64"
EXPECTED_ENGINE_VERSION = "4.6.3.stable.official.7d41c59c4"
HELPER_NAME = "_check_imported_material_binding"
EXPECTED_MESHY = {
    "comet", "gecko_velo", "boru_rally", "glider", "nala_comet", "noa_tide",
    "iva_aurora", "turbo", "zuri_volt", "blitz", "terra", "koloss", "phantom", "stella",
}
CASES = {
    "legacy_assert": (
        "_check_legacy_material_binding",
        'assert(active is StandardMaterial3D, "Imported authored PBR remains active")',
    ),
    "foreign_shader": (HELPER_NAME, 'assert(finish.shader == MESHY_FINISH.PAINT_SHADER,'),
    "wrong_atlas": (HELPER_NAME, 'assert(finish.get_shader_parameter("original_albedo")'),
    "wrong_albedo_factor": (HELPER_NAME, 'assert(finish.get_shader_parameter("original_albedo_factor")'),
    "wrong_uv_scale": (HELPER_NAME, 'assert(finish.get_shader_parameter("source_uv_scale")'),
    "wrong_uv_offset": (HELPER_NAME, 'assert(finish.get_shader_parameter("source_uv_offset")'),
    "wrong_roughness": (HELPER_NAME, 'assert(is_equal_approx(float(finish.get_shader_parameter("factory_roughness"))'),
    "wrong_metallic": (HELPER_NAME, 'assert(is_equal_approx(float(finish.get_shader_parameter("factory_metallic"))'),
    "wrong_specular": (HELPER_NAME, 'assert(is_equal_approx(float(finish.get_shader_parameter("factory_specular"))'),
    "rich_source_normal": (HELPER_NAME, 'assert(MESHY_FINISH._supports_finish(source),'),
    "missing_meshy_meta": (HELPER_NAME, 'assert(bool(mesh.get_meta("meshy_visual_only", false)),'),
    "authored_shader": (
        HELPER_NAME,
        'assert(active is StandardMaterial3D, "Imported authored PBR remains active")',
    ),
}
ERROR_LINE = re.compile(r"SCRIPT ERROR:|(?:^|\s)ERROR:|Parse Error:|Compile Error:")
IMPORTED_PATH = re.compile(r'"res://(\.godot/imported/[^"]+)"')


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def git_blob(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()


def extract_function(text: str, name: str) -> tuple[str, int]:
    start = text.find("func " + name + "(")
    if start < 0:
        raise ValueError("Missing bound function: " + name)
    boundary = text.find("\nfunc ", start + 1)
    end = boundary + 1 if boundary >= 0 else len(text)
    return text[start:end], text[:start].count("\n") + 1


def rejection_line(probe: str, mode: str) -> int:
    function, needle = CASES[mode]
    body, first_line = extract_function(probe, function)
    matches = [
        first_line + offset
        for offset, line in enumerate(body.splitlines())
        if needle in line
    ]
    if len(matches) != 1:
        raise ValueError("Expected exactly one bound rejection line for " + mode)
    return matches[0]


def source_snapshot(project: Path, test_file: Path, template: Path) -> dict:
    paths = {project / "project.godot", test_file, template}
    for relative in ("scripts", "assets/kart/production", "assets/shaders"):
        directory = project / relative
        if directory.is_dir():
            paths.update(path for path in directory.rglob("*") if path.is_file())
    for path in tuple(paths):
        if path.suffix == ".import":
            text = path.read_text(encoding="utf-8")
            for relative in IMPORTED_PATH.findall(text):
                imported = project / relative
                if not imported.is_file():
                    raise ValueError("Missing actual imported resource: " + str(imported))
                paths.add(imported)
    result = {}
    for path in sorted(paths, key=str):
        if not path.is_file():
            raise ValueError("Missing bound source: " + str(path))
        try:
            key = path.relative_to(project).as_posix()
        except ValueError:
            key = str(path)
        result[key] = {"bytes": path.stat().st_size, "sha256": sha256_file(path)}
    return result


def execute(command: list[str], log: Path, timeout: int, records: list[dict]) -> tuple[str, int | None]:
    record = {"command": command, "log": log.name, "timeout_seconds": timeout}
    try:
        completed = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   timeout=timeout, check=False)
        raw = completed.stdout
        code = completed.returncode
        record["returncode"] = code
        record["timed_out"] = False
    except subprocess.TimeoutExpired as error:
        raw = error.stdout or b""
        code = None
        record["returncode"] = None
        record["timed_out"] = True
    log.write_bytes(raw)
    record["log_bytes"] = len(raw)
    record["log_sha256"] = hashlib.sha256(raw).hexdigest()
    records.append(record)
    return raw.decode("utf-8", errors="replace"), code


def assert_clean(output: str, code: int | None, label: str) -> None:
    if code != 0 or any(ERROR_LINE.search(line) for line in output.splitlines()):
        raise ValueError(label + " failed; see its unmodified engine log")


def checkout_identity(project: Path) -> dict:
    result = {}
    for name, expression in (("head", "HEAD"), ("tree", "HEAD^{tree}")):
        completed = subprocess.run(
            ["git", "-C", str(project), "rev-parse", "--verify", expression],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False, timeout=10,
        )
        if completed.returncode != 0:
            return {"git_checkout_available": False}
        result[name] = completed.stdout.decode("ascii").strip()
    result["git_checkout_available"] = True
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--project", type=Path, required=True,
                        help="Already imported product or minimal production fixture")
    parser.add_argument("--parser-project", type=Path,
                        help="Already prepared capture-parser fixture; defaults to --project")
    parser.add_argument("--test-file", type=Path, required=True,
                        help="Exact patched Cinema test, bound to CANDIDATE_GIT_BLOB")
    parser.add_argument("--probe-template", type=Path,
                        default=Path(__file__).with_name("cinema_material_contract_probe.gd.txt"))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--rendering-method", choices=("gl_compatibility", "mobile", "forward_plus"))
    args = parser.parse_args()
    project = args.project.resolve()
    parser_project = (args.parser_project or args.project).resolve()
    test_file = args.test_file.resolve()
    template = args.probe_template.resolve()
    godot = args.godot.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("--output must be a new or empty evidence directory")
    report = {
        "schema": "lumo-cinema-material-contract-probe-v1",
        "status": "RUNNING",
        "candidate_test_git_blob": CANDIDATE_GIT_BLOB,
        "legacy_test_git_blob": BASELINE_GIT_BLOB,
        "engine_expected_version": EXPECTED_ENGINE_VERSION,
        "rendering_method": args.rendering_method or "project_default",
        "project": str(project),
        "parser_project": str(parser_project),
        "commands": [],
        "rejections": [],
    }
    before = None
    passed = False
    try:
        test_raw = test_file.read_bytes()
        if git_blob(test_raw) != CANDIDATE_GIT_BLOB:
            raise ValueError("Patched Cinema test does not match the frozen candidate blob")
        probe_raw = template.read_bytes()
        test_text = test_raw.decode("utf-8")
        probe_text = probe_raw.decode("utf-8")
        helper, _ = extract_function(test_text, HELPER_NAME)
        copied_helper, _ = extract_function(probe_text, HELPER_NAME)
        if copied_helper != helper:
            raise ValueError("External probe helper differs from the exact product-test helper")
        report["helper_sha256"] = hashlib.sha256(helper.encode("utf-8")).hexdigest()
        report["probe_sha256"] = hashlib.sha256(probe_raw).hexdigest()
        report["probe_git_blob"] = git_blob(probe_raw)
        report["engine_sha256"] = sha256_file(godot)
        report["checkout_identity"] = checkout_identity(project)
        before = source_snapshot(project, test_file, template)
        (output / "source-bindings-before.json").write_text(
            json.dumps(before, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        (output / "executed-probe.gd.txt").write_bytes(probe_raw)
        version, code = execute([str(godot), "--version"], output / "engine-version.log",
                                15, report["commands"])
        assert_clean(version, code, "Pinned Godot version query")
        if version.strip() != EXPECTED_ENGINE_VERSION:
            raise ValueError("Unexpected Godot version: " + version.strip())
        common = [str(godot), "--headless"]
        if args.rendering_method:
            common.extend(["--rendering-method", args.rendering_method])
        parse_command = common + [
            "--path", str(parser_project), "--check-only", "--script", str(test_file),
        ]
        parsed, code = execute(parse_command, output / "cinema-test-check-only.log",
                               60, report["commands"])
        assert_clean(parsed, code, "Exact patched Cinema test check-only")
        with tempfile.TemporaryDirectory(prefix="lumo-cinema-material-contract-") as temporary:
            script = Path(temporary) / "cinema_material_contract_probe.gd"
            script.write_bytes(probe_raw)
            base = common + ["--path", str(project)]
            checked, code = execute(base + ["--check-only", "--script", str(script)],
                                    output / "probe-check-only.log", 60, report["commands"])
            assert_clean(checked, code, "External probe check-only")
            legacy_line = rejection_line(probe_text, "legacy_assert")
            ordered_modes = ["legacy_assert", "positive"] + [
                mode for mode in CASES if mode != "legacy_assert"
            ]
            for mode in ordered_modes:
                log = output / (mode + ".log")
                captured, code = execute(
                    base + ["--script", str(script), "--", mode], log,
                    180 if mode == "positive" else 45, report["commands"],
                )
                errors = [line for line in captured.splitlines() if ERROR_LINE.search(line)]
                if mode == "positive":
                    assert_clean(captured, code, "Complete real-fleet positive probe")
                    if "[CinemaMaterialProbe] PASS:" not in captured:
                        raise ValueError("Positive probe lacks its completion marker")
                    rows = [
                        json.loads(line.split(" FAMILY ", 1)[1])
                        for line in captured.splitlines()
                        if line.startswith("[CinemaMaterialProbe] FAMILY ")
                    ]
                    counters = [
                        json.loads(line.split(" COUNTS ", 1)[1])
                        for line in captured.splitlines()
                        if line.startswith("[CinemaMaterialProbe] COUNTS ")
                    ]
                    if len(rows) != 24 or len({row["identity"] for row in rows}) != 24:
                        raise ValueError("Positive probe did not cover 24 distinct actual vehicles")
                    actual_meshy = {row["identity"] for row in rows if row["meshy_shells"] == 3}
                    if actual_meshy != EXPECTED_MESHY or len(counters) != 1:
                        raise ValueError("Positive probe did not cover the exact 14 Meshy families")
                    if counters[0]["meshy_shells"] != 42 or counters[0]["material_checks"] <= 0:
                        raise ValueError("Positive probe lacks complete shell/material checks")
                    if sum(row["shader_surfaces"] for row in rows) <= 0:
                        raise ValueError("No actual installed Meshy paint shader was exercised")
                    report["positive"] = {"counts": counters[0], "families": rows}
                    print("[CinemaMaterialProbeRunner] positive: accepted all 24 actual vehicles")
                else:
                    expected_line = legacy_line if mode == "legacy_assert" else rejection_line(probe_text, mode)
                    expected_frame = re.escape(script.name) + ":" + str(expected_line) + r"(?:\D|$)"
                    if code not in (0, 1) or len(errors) != 1:
                        raise ValueError(mode + " did not produce exactly one expected assertion")
                    if "SCRIPT ERROR: Assertion failed" not in errors[0]:
                        raise ValueError(mode + " failed for a different error category")
                    if not re.search(expected_frame, captured):
                        raise ValueError(mode + " failed at a different source assertion")
                    if "[CinemaMaterialProbe] CASE_END " + mode not in captured:
                        raise ValueError(mode + " did not finish its prepared imported-resource case")
                    if "[CinemaMaterialProbe] PASS:" in captured:
                        raise ValueError(mode + " incorrectly emitted the positive completion marker")
                    report["rejections"].append({
                        "case": mode, "expected_function": CASES[mode][0],
                        "expected_line": expected_line, "observed_error": errors[0],
                        "result": "EXPECTED_ASSERTION",
                    })
                    print("[CinemaMaterialProbeRunner] " + mode + ": expected assertion verified")
        after = source_snapshot(project, test_file, template)
        (output / "source-bindings-after.json").write_text(
            json.dumps(after, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        report["source_unchanged"] = before == after
        if before != after:
            raise ValueError("Product sources or actual imported buffers changed during the probe")
        report["status"] = "PASS"
        passed = True
        print("[CinemaMaterialProbeRunner] PASS: exact helper RED/GREEN, 11 scoped negative cases, unchanged sources")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        report["status"] = "FAIL"
        report["failure"] = str(error)
        print("[CinemaMaterialProbeRunner] FAIL: " + str(error), file=sys.stderr)
    finally:
        if before is not None and "source_unchanged" not in report:
            try:
                after = source_snapshot(project, test_file, template)
                (output / "source-bindings-after.json").write_text(
                    json.dumps(after, indent=2, sort_keys=True) + "\n", encoding="utf-8")
                report["source_unchanged"] = before == after
            except (OSError, ValueError) as error:
                report["after_snapshot_error"] = str(error)
        (output / "report.json").write_text(
            json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
