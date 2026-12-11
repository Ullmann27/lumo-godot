#!/usr/bin/env python3
"""Produce real native acceptance only after every original native cell passed."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
import prepare
import run_job

provenance = prepare.provenance
ERROR_PATTERN = re.compile(r"SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:")
BOOT_MARKERS = ("[EventBus] online - signals registered", "[Router] loaded:games", "[NativePckBoot] PASS route=games lumo=usable bones=65 audio=released")
BOOT_LEAK_PATTERN = re.compile(r"ObjectDB instances leaked at exit|resources still in use at exit|Leaked instance:|Resource still in use:")


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def validate_cell(directory: Path, expected: dict, manifest: dict) -> dict:
    result = read_json(directory / "result.json")
    for field, value in (("schema_version", 2), ("job", expected["key"]), ("provider", manifest["execution_provider"]),
                         ("product_commit", manifest["product_commit"]), ("product_tree", manifest["product_tree"]),
                         ("pipeline_id", manifest["pipeline_id"]), ("policy_sha256", manifest["policy_sha256"]),
                         ("workflow_blob", expected["workflow_blob"]), ("source", manifest["source"]),
                         ("execution_commit", manifest["execution_commit"]), ("source_transport", manifest["source_transport"]),
                         ("engine_version", manifest["engine"]["version"]), ("engine_binary_sha256", manifest["engine"]["binary_sha256"]),
                         ("status", "passed"), ("fresh_checkout", True), ("fresh_import", True)):
        provenance.require(result.get(field) == value, f"Native cell {expected['key']} contradicts {field}")
    provenance.require(result.get("source_integrity", {}).get("passed") is True, "Native tests modified source")
    provenance.require(result.get("initial_import", {}).get("exit_code") == 0, "Fresh native import failed")
    actual_steps = result.get("steps", [])
    provenance.require(len(actual_steps) == len(expected["steps"]), "Original step coverage is incomplete")
    for actual, bound in zip(actual_steps, expected["steps"]):
        for field in ("index", "kind", "run_sha256", "condition"):
            provenance.require(actual.get(field) == bound.get(field), "Original step binding changed")
        if bound["kind"] == "run" and run_job.condition_applies(bound["condition"], expected["matrix"], False):
            provenance.require(actual.get("status") == "passed" and actual.get("exit_code") == 0 and actual.get("timed_out") is False,
                               "Mandatory original step was skipped or unsuccessful")
    archive = directory / "proof.zip"
    descriptor = result.get("archive", {})
    provenance.require(archive.stat().st_size == descriptor.get("bytes") and run_job.sha256(archive) == descriptor.get("sha256"), "Original proof archive changed")
    with zipfile.ZipFile(archive) as proof:
        names = proof.namelist()
        provenance.require(len(names) == len(set(names)), "Duplicate native proof members")
        provenance.require(json.loads(proof.read("result.json")) == {k: v for k, v in result.items() if k != "archive"}, "Native result differs from original archive")
        provenance.require(json.loads(proof.read("runner/source-integrity.json"))["passed"] is True, "Original source integrity proof is absent")
        provenance.require(not ERROR_PATTERN.search(proof.read("runner/initial-import.log").decode(errors="replace")), "Fresh import emitted an engine error")
        files = json.loads(proof.read("artifact-manifest.json"))
        provenance.require(bool(files), "Original native artifacts are absent")
        for item in files:
            provenance.require(proof.getinfo(item["path"]).file_size == item["bytes"], "Original artifact size changed")
            with proof.open(item["path"]) as source:
                provenance.require(hashlib.file_digest(source, "sha256").hexdigest() == item["sha256"], "Original artifact bytes changed")
    return result


def checked_engine(command: list[str], root: Path, env: dict, log: Path, timeout: int, required: tuple[str, ...] = ()) -> dict:
    result = run_job.run_process(command, root, env, log, timeout)
    text = log.read_text(errors="replace")
    provenance.require(result["exit_code"] == 0 and not result["timed_out"], "Godot command did not complete: " + log.name)
    provenance.require(not ERROR_PATTERN.search(text), "Godot emitted an error despite exit status: " + log.name)
    provenance.require(all(marker in text for marker in required), "Required engine output is missing: " + log.name)
    return result


def validate_boot_report(report: dict) -> None:
    provenance.require(isinstance(report, dict), "Pack boot result is not an object")
    provenance.require(report.get("schema") == "game.native-pck-boot/v2" and report.get("status") == "passed"
                       and type(report.get("failure_count")) is int and report["failure_count"] == 0,
                       "Pack boot did not pass the real runtime probe")
    checks = report.get("checks", [])
    provenance.require(isinstance(checks, list) and len(checks) >= 33
                       and all(isinstance(check, dict) and check.get("passed") is True and isinstance(check.get("detail"), str)
                               and bool(check["detail"]) for check in checks)
                       and len({check["detail"] for check in checks}) == len(checks),
                       "Pack boot runtime checks are missing or failed")
    observations = report.get("observations", {})
    provenance.require(isinstance(observations, dict), "Pack boot observations are not an object")
    required = {"configured_main_scene": "res://scenes/app/boot.tscn", "hub_scene": "res://scenes/games/game_hub.tscn",
                "lumo_usable": True, "model_load_kind": "imported_packed_scene", "bone_count": 65,
                "soundscape_route": "games", "music": "", "ambience": "playroom",
                "hub_playroom_playing": True, "hub_music_playing": False,
                "gameplay_scene": "res://scenes/creative/puzzle_world.tscn",
                "gameplay_route": "puzzle", "gameplay_music": "puzzle", "gameplay_ambience": "playroom",
                "gameplay_music_playing": True, "gameplay_ambience_playing": True,
                "retained_playbacks": [], "retained_streams": []}
    provenance.require(all(type(observations.get(key)) is type(value) and observations[key] == value for key, value in required.items()),
                       "Pack boot did not observe the production route, Lumo or released audio")
    for key, minimum in (("visible_meshes", 1), ("tracked_playbacks", 2), ("tracked_streams", 2), ("shutdown_frames", 8)):
        provenance.require(type(observations.get(key)) is int and observations[key] >= minimum,
                           "Pack boot omitted real mesh/audio/teardown observations: " + key)
    for key, limit in (("boot_elapsed_ms", 45000), ("shutdown_elapsed_ms", 2000)):
        provenance.require(type(observations.get(key)) is int and 0 <= observations[key] < limit,
                           "Pack boot exceeded a bounded readiness or teardown deadline: " + key)
    players = observations.get("audio_players_before_release", [])
    provenance.require(isinstance(players, list) and len(players) == observations["tracked_playbacks"]
                       and all(isinstance(player, str) and player.startswith("/root/") for player in players)
                       and len(set(players)) == len(players),
                       "Pack boot did not identify the actual audio players")


def validate_boot_log(text: str) -> None:
    provenance.require(all(marker in text for marker in BOOT_MARKERS), "Pack boot runtime marker is missing")
    provenance.require(not ERROR_PATTERN.search(text), "Pack boot emitted a native engine error")
    provenance.require(not BOOT_LEAK_PATTERN.search(text), "Pack boot retained instances or resources at engine shutdown")


def export_locations(manifest: dict) -> tuple[Path, Path, Path, Path]:
    """Keep provider locations unchanged; permit explicit fresh candidate roots."""
    checkout = Path(manifest["checkout_root"]).resolve()
    custom = any(key in manifest for key in ("candidate_work_root", "candidate_tools_root"))
    provenance.require(not custom or manifest.get("execution_provider") not in ("github", "gitlab"),
                       "Candidate location overrides cannot alter a provider acceptance manifest")

    def absolute_location(key: str, fallback: Path) -> Path:
        if key not in manifest:
            return fallback
        value = manifest[key]
        provenance.require(isinstance(value, str) and bool(value), "Invalid candidate location: " + key)
        path = Path(value)
        provenance.require(path.is_absolute() and path.resolve() == path, "Candidate location must be absolute and canonical: " + key)
        return path

    work_root = absolute_location("candidate_work_root", checkout / ".native-ci")
    tools_root = absolute_location("candidate_tools_root", checkout / ".native-tools")
    if "candidate_work_root" in manifest:
        provenance.require(not work_root.exists(), "Refusing an existing candidate work directory")
    return tools_root / "bin" / run_job.ENGINE_NAME, work_root, work_root / "pck-export", work_root / "pck-profile"


def export_and_boot(manifest: dict, output: Path) -> dict:
    checkout = Path(manifest["checkout_root"])
    engine, work_root, workspace, profile = export_locations(manifest)
    provenance.require(run_job.sha256(engine) == manifest["engine"]["binary_sha256"], "Export engine binary changed")
    provenance.require(subprocess.check_output([str(engine), "--version"], text=True).strip() == manifest["engine"]["version"], "Export engine version changed")
    work_root.mkdir(parents=True, exist_ok="candidate_work_root" not in manifest)
    run_job.create_worktree(checkout, workspace, manifest["product_commit"])
    provenance.require(not (workspace / ".godot").exists(), "PCK export would reuse an import cache")
    env = dict(os.environ, XDG_DATA_HOME=str(profile), LIBGL_ALWAYS_SOFTWARE="1")
    logs = output / "checks/pck-export-boot"
    logs.mkdir(parents=True)
    imported = checked_engine([str(engine), "--headless", "--single-threaded-scene", "--path", str(workspace), "--editor", "--import", "--quit"], workspace, env, logs / "import.log", 900)
    derivatives = run_job.imported_derivatives(workspace)
    run_job.write_json(logs / "import-derivatives.json", derivatives)
    pack = output / "lumo3d.pck"
    exported = checked_engine([str(engine), "--headless", "--single-threaded-scene", "--path", str(workspace), "--export-pack", "Android", str(pack)], workspace, env, logs / "export.log", 900)
    provenance.require(pack.stat().st_size > 0, "Export produced no PCK")
    with pack.open("rb") as source:
        provenance.require(source.read(4) == b"GDPC", "Export output is not a Godot PCK")
    probe = workspace / "tools/ci/native_pck_boot_probe.gd"
    provenance.require(probe.is_file(), "External pack boot probe is absent")
    shutil.copyfile(probe, logs / "native_pck_boot_probe.gd")
    report = logs / "boot-runtime.json"
    with tempfile.TemporaryDirectory(prefix="lumo-pack-boot-") as empty:
        booted = checked_engine([str(engine), "--headless", "--single-threaded-scene", "--audio-driver", "Dummy", "--max-fps", "60",
                                 "--main-pack", str(pack), "--script", str(probe), "--", "--proof-output=" + str(report)],
                                Path(empty), env, logs / "boot.log", 300, BOOT_MARKERS)
    validate_boot_log((logs / "boot.log").read_text(errors="replace"))
    validate_boot_report(read_json(report))
    integrity = run_job.check_source(workspace, manifest["product_commit"], manifest["product_tree"], derivatives)
    provenance.require(integrity["passed"], "Export altered authored source or import derivatives")
    result = {"status": "passed", "executed": True, "return_code": 0, "source_commit": manifest["product_commit"], "source_tree": manifest["product_tree"],
              "fresh_checkout": True, "fresh_import": True, "import": imported, "export": exported, "boot": booted, "source_integrity": integrity,
              "pck_sha256": run_job.sha256(pack), "pck_bytes": pack.stat().st_size,
              "boot_probe_sha256": run_job.sha256(probe), "boot_runtime_sha256": run_job.sha256(report), "import_derivatives_sha256": run_job.sha256(logs / "import-derivatives.json")}
    run_job.write_json(logs / "result.json", result)
    return result


def aggregate(manifest: dict, evidence: Path, output: Path) -> dict:
    provenance.require(not output.exists(), "Refusing an earlier acceptance output")
    output.mkdir(parents=True)
    checkout = Path(manifest["checkout_root"])
    policy = provenance.read_json(checkout / "ci/dual-platform-policy.json")
    provenance.require(provenance.object_sha256(policy) == manifest["policy_sha256"], "Policy changed after preparation")
    expected = {job["key"] for job in manifest["jobs"]}
    provenance.require({path.parent.name for path in evidence.glob("*/result.json")} == expected, "Native roster is missing or contains unexpected cells")
    checks, results, dependencies = [], [], {}
    for job in manifest["jobs"]:
        original = evidence / job["key"]
        result = validate_cell(original, job, manifest)
        results.append(result)
        destination = output / "checks" / job["key"]
        destination.mkdir(parents=True)
        shutil.copyfile(original / "result.json", destination / "result.json")
        with zipfile.ZipFile(original / "proof.zip") as archive:
            for name in ("artifact-manifest.json", "runner/source.json", "runner/source-integrity.json", "runner/platform-packages.txt", "runner/python-packages.txt", "runner/import-derivatives.json"):
                (destination / Path(name).name).write_bytes(archive.read(name))
            dependencies[job["key"]] = {"platform_packages": archive.read("runner/platform-packages.txt").decode(), "python_packages": archive.read("runner/python-packages.txt").decode()}
        record = destination / "result.json"
        checks.append({"id": job["key"], "status": "passed", "executed": True, "return_code": 0, "evidence": record.relative_to(output).as_posix(), "evidence_sha256": run_job.sha256(record)})
    exported = export_and_boot(manifest, output)
    record = output / "checks/pck-export-boot/result.json"
    checks.append({"id": "pck-export-boot", "status": "passed", "executed": True, "return_code": 0, "evidence": record.relative_to(output).as_posix(), "evidence_sha256": run_job.sha256(record)})
    dependencies["pck-export-boot"] = {"platform_packages": (checkout / "native-proof/platform-packages.txt").read_text(), "python_packages": (checkout / "native-proof/python-packages.txt").read_text()}
    run_job.write_json(output / "build-dependencies.json", dependencies)
    shutil.copyfile(manifest["source_manifest_path"], output / "source-files.json")
    environment = {"provider": manifest["execution_provider"], "run_id": manifest["pipeline_id"], "job_id": manifest["job_id"], "project_id": manifest["project_id"], "url": manifest["pipeline_url"],
                   "fresh_checkout": True, "fresh_import": True, "engine_version": manifest["engine"]["version"], "engine_binary_sha256": manifest["engine"]["binary_sha256"],
                   "started_at": min(result["started_at"] for result in results), "finished_at": datetime.now(timezone.utc).isoformat(),
                   "source_transport": manifest["source_transport"], "execution_commit": manifest["execution_commit"], "execution_tree": manifest["execution_tree"],
                   "github_acceptance_run": manifest["github_acceptance_run"], "dependency_manifest": "build-dependencies.json", "dependency_manifest_sha256": run_job.sha256(output / "build-dependencies.json")}
    record = {"schema": provenance.PROVENANCE_SCHEMA, "source": manifest["source"], "source_manifest": "source-files.json", "environment": environment,
              "validation": {"status": "passed", "plan_sha256": manifest["policy_sha256"], "checks": checks},
              "artifacts": [{"kind": "pck", "path": "lumo3d.pck", "source_commit": manifest["product_commit"], "sha256": exported["pck_sha256"], "bytes": exported["pck_bytes"]}]}
    provenance.validate_record(record, output, policy, manifest["execution_provider"])
    run_job.write_json(output / "provenance.json", record)
    (output / "SHA256SUMS").write_text(f"{exported['pck_sha256']}  lumo3d.pck\n")
    run_job.write_json(output / "lumo_game_source.json", {"revision": manifest["product_commit"], "tree": manifest["product_tree"], "engine": "4.6.3", "engine_version_full": manifest["engine"]["version"], "engine_binary_sha256": manifest["engine"]["binary_sha256"], "pck_sha256": exported["pck_sha256"], "bytes": exported["pck_bytes"], "acceptance_status": "one-provider-complete-awaiting-independent-gate"})
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        manifest = run_job.load_manifest()
        result = aggregate(manifest, args.evidence.resolve(), args.output.resolve())
        print(json.dumps({"status": "one-provider-complete", "provider": manifest["execution_provider"], "checks": len(result["validation"]["checks"]), "source": manifest["product_commit"], "pck": result["artifacts"][0]}))
        return 0
    except Exception as error:
        print("NATIVE ACCEPTANCE BLOCKED: " + str(error), file=sys.stderr)
        if args.output.is_dir():
            (args.output / "provenance.json").unlink(missing_ok=True)
            run_job.write_json(args.output / "blocked.json", {"status": "blocked", "error": str(error)})
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
