#!/usr/bin/env python3
"""Run the existing native jobs and derive policy checks from same-run evidence.

This records native execution, not Android acceptance. The host-dependent scope
stays blocked until an independently validated actual host proof is integrated.
That block does not prevent the PCK job from producing an internal test artifact.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import sys
import zipfile

import run_native as native


HERE = Path(__file__).resolve().parent
REPOSITORY = "Ullmann27/lumo-godot"


def require(value: bool, message: str) -> None:
    if not value:
        raise ValueError(message)


def read_json(path: Path) -> dict:
    require(path.is_file() and not path.is_symlink(), "Missing regular JSON evidence: " + str(path))
    require(path.stat().st_size <= 16_000_000, "Oversized JSON evidence")
    value = json.loads(path.read_text())
    require(isinstance(value, dict), "Expected JSON object")
    return value


def load_plan() -> dict:
    plan = read_json(HERE / "acceptance-plan.json")
    require(plan.get("schema_version") == 1 and plan.get("repository") == REPOSITORY, "Wrong acceptance plan")
    names = [job["key"] for job in plan["jobs"]]
    require(len(names) == len(set(names)) and len(names) >= 30, "Incomplete or duplicate job roster")
    require(len(plan["legacy_required_jobs"]) == 30 and set(plan["legacy_required_jobs"]) <= set(names),
            "An original required native job is absent")
    for check in plan["checks"].values():
        require(bool(check["jobs"]) and set(check["jobs"]) <= set(names), "A policy scope has unmapped execution")
    return plan


def classify_step(step: dict) -> str:
    if step.get("uses"):
        return {"actions/checkout@v4": "checkout", "actions/upload-artifact@v4": "artifact",
                "actions/cache@v4": "engine_cache"}[step["uses"]]
    code = step["run"]
    if code.strip() in {"bash tools/quality_refresh/setup_ci.sh", "bash ci/native/bootstrap.sh"}:
        return "engine_setup"
    if "godotengine/godot/releases/download/4.6.3-stable/" in code and "curl " in code:
        return "engine_setup"
    if "apt-get" in code and all(not line.strip() or line.startswith("sudo apt-get") for line in code.splitlines()):
        return "display_setup"
    return "publication_to_job_artifact" if "gh release " in code else "run"


def bound_manifest(plan: dict, root: Path, provider: str) -> dict:
    if provider == "github":
        commit = native.git(root, "rev-parse", "HEAD")
        require(commit == os.environ.get("LUMO_SOURCE_REVISION"), "Checked-out GitHub candidate differs from workflow input")
        return {"schema_version": 1, "product_commit": commit,
                "product_tree": native.git(root, "rev-parse", "HEAD^{tree}"),
                "gitlab_project_id": "88341388", "gitlab_project_path": "continuum-devicce-ai-group1/lumo-godot",
                "engine": plan["engine"], "jobs": plan["jobs"]}
    manifest = read_json(HERE / "jobs.json")
    require(manifest["jobs"] == plan["jobs"] and manifest["engine"] == plan["engine"],
            "GitLab source pin does not contain the complete current acceptance plan")
    return manifest


def execution_identity(provider: str, manifest: dict, env: dict[str, str]) -> dict:
    if provider == "github":
        require(env.get("GITHUB_ACTIONS") == "true" and env.get("GITHUB_REPOSITORY") == REPOSITORY,
                "A real canonical GitHub run is required")
        run_id = env.get("GITHUB_RUN_ID", "")
        harness = manifest["product_commit"]
    else:
        require(provider == "gitlab" and str(env.get("CI_PROJECT_ID")) == str(manifest["gitlab_project_id"]),
                "A real configured GitLab pipeline is required")
        run_id = env.get("CI_PIPELINE_ID", "")
        harness = env.get("CI_COMMIT_SHA", "")
    require(bool(re.fullmatch(r"[0-9]+", run_id)), "Missing execution run ID")
    require(bool(re.fullmatch(r"[0-9a-f]{40}", harness)), "Missing immutable CI source")
    return {"provider": provider, "pipeline_id": run_id, "ci_harness_commit": harness,
            "product_commit": manifest["product_commit"], "product_tree": manifest["product_tree"]}


def validate_result(result: dict, job: dict, identity: dict) -> None:
    for key, value in identity.items():
        require(result.get(key) == value, "Foreign or stale native evidence: " + key)
    require(result.get("status") == "passed" and result.get("job") == job["key"], "Native job did not pass")
    require(result.get("workflow") == job["workflow"] and result.get("workflow_blob") == job["workflow_blob"],
            "Changed workflow evidence")
    integrity = result.get("source_integrity", {})
    require(integrity.get("passed") is True and integrity.get("changes") == [], "Source integrity is incomplete or failed")
    source = result.get("source_inventory", {})
    require(source.get("commit") == identity["product_commit"] and source.get("tree") == identity["product_tree"],
            "Full pre-import source inventory is absent")
    require(all(re.fullmatch(r"[0-9a-f]{64}", str(source.get(key, ""))) for key in
                ("files_sha256", "resources_sha256", "dependencies_sha256")), "Incomplete source inventory hashes")
    steps = result.get("steps", [])
    require(len(steps) == len(job["steps"]), "Required native execution steps are missing")
    for expected, observed in zip(job["steps"], steps):
        require(all(observed.get(key) == expected.get(key) for key in ("index", "kind", "run_sha256", "condition")),
                "Changed source command binding")
        if expected["kind"] == "run":
            selected = native.condition_applies(expected["condition"], job["matrix"], False)
            if selected:
                require(observed.get("status") == "passed" and observed.get("exit_code") == 0 and
                        observed.get("timed_out") is False, "A required native command did not finish successfully")
                require(bool(re.fullmatch(r"[0-9a-f]{64}", str(observed.get("log_sha256", "")))),
                        "Executed command log hash is absent")
            else:
                require(observed.get("status") == "skipped", "Unselected matrix branch has inconsistent evidence")


def verify_archive(path: Path, result: dict) -> tuple[dict, dict]:
    expected = result.get("archive", {})
    require(path.is_file() and not path.is_symlink() and path.stat().st_size == expected.get("bytes"), "Missing original archive")
    require(native.sha256(path) == expected.get("sha256"), "Original archive checksum mismatch")
    with zipfile.ZipFile(path) as archive:
        infos = archive.infolist()
        require(len(infos) <= 100_000 and len({item.filename for item in infos}) == len(infos), "Duplicate/excessive archive entries")
        for info in infos:
            name = PurePosixPath(info.filename)
            require(not name.is_absolute() and ".." not in name.parts and str(name) == info.filename and
                    not stat.S_ISLNK(info.external_attr >> 16) and not info.is_dir(), "Unsafe archive path")
        nested = json.loads(archive.read("result.json"))
        for key in ("provider", "pipeline_id", "job_id", "ci_harness_commit", "product_commit", "product_tree", "workflow_blob", "status", "steps"):
            require(nested.get(key) == result.get(key), "Nested execution result mismatch: " + key)
        source_bytes = archive.read("runner/source-inventory.json")
        require(hashlib.sha256(source_bytes).hexdigest() == result["source_inventory_sha256"], "Source inventory bytes changed")
        source_files = json.loads(source_bytes)
        inventory_digest = hashlib.sha256(json.dumps(source_files, ensure_ascii=False, sort_keys=True,
                                                    separators=(",", ":")).encode()).hexdigest()
        require(inventory_digest == result["source_inventory"]["files_sha256"], "Complete source-file manifest does not match its identity")
        entries = json.loads(archive.read("artifact-manifest.json"))
        records = {entry["path"]: entry for entry in entries}
        require(len(records) == len(entries), "Duplicate archive manifest entries")
        for step in result["steps"]:
            if step["kind"] == "run" and step["status"] == "passed":
                name = f"runner/steps/{step['index']:02d}.log"
                require(records.get(name, {}).get("sha256") == step["log_sha256"], "Missing actual step log")
                with archive.open(name) as stream:
                    require(hashlib.file_digest(stream, "sha256").hexdigest() == step["log_sha256"], "Actual step log changed")
        return result["source_inventory"], records


def make_receipt(root: Path, job: dict, identity: dict) -> dict:
    target = root / "native-receipts" / job["key"]
    target.mkdir(parents=True, exist_ok=True)
    receipt = {"schema_version": 1, **identity, "job": job["key"], "status": "failed", "executed": False}
    try:
        original = root / "native-proof" / job["key"]
        result = read_json(original / "result.json")
        receipt["result"] = result
        validate_result(result, job, identity)
        source, members = verify_archive(original / "proof.zip", result)
        receipt.update(status="passed", executed=True, source=source,
                       result_sha256=native.sha256(original / "result.json"), archive=result["archive"])
        with zipfile.ZipFile(original / "proof.zip") as archive:
            if job["key"] == "lumo-nextgen-fleet-review":
                (target / "source-manifest.json").write_bytes(archive.read("runner/source-inventory.json"))
            if job["key"] == "policy-pck-export-boot":
                name = "original-artifacts/workspace/quality-proof/pck/lumo-native.pck"
                record = members[name]
                pack = target / "lumo-native.pck"
                with archive.open(name) as source_stream, pack.open("wb") as output:
                    shutil.copyfileobj(source_stream, output)
                require(pack.stat().st_size == record["bytes"] and native.sha256(pack) == record["sha256"], "Exported PCK identity mismatch")
                with pack.open("rb") as stream:
                    require(stream.read(4) == b"GDPC", "Export is not an actual Godot pack")
                receipt["pck"] = {"kind": "pck", "path": "lumo-native.pck", "bytes": record["bytes"], "sha256": record["sha256"]}
    except (OSError, KeyError, ValueError, zipfile.BadZipFile) as error:
        receipt.update(status="failed", error=str(error))
    native.write_json(target / "receipt.json", receipt)
    return receipt


def collect_checks(plan: dict, root: Path, identity: dict) -> tuple[list[dict], dict, list[dict]]:
    receipts, errors = {}, {}
    common_source = None
    for job in plan["jobs"]:
        try:
            receipt = read_json(root / "native-receipts" / job["key"] / "receipt.json")
            require(receipt.get("status") == "passed" and receipt.get("executed") is True, "Missing successful execution receipt")
            require(all(receipt.get(key) == value for key, value in identity.items()), "Receipt belongs to another source/run")
            validate_result(receipt["result"], job, identity)
            expected_result = (json.dumps(receipt["result"], indent=2, ensure_ascii=False) + "\n").encode()
            require(hashlib.sha256(expected_result).hexdigest() == receipt.get("result_sha256"), "Original execution result bytes changed")
            require(receipt.get("archive") == receipt["result"].get("archive"), "Original archive receipt changed")
            source = receipt["result"]["source_inventory"]
            if common_source is None:
                common_source = source
            require(source == common_source, "Parallel jobs tested different complete source inventories")
            receipts[job["key"]] = receipt
        except (OSError, KeyError, ValueError) as error:
            errors[job["key"]] = str(error)
    checks = []
    artifacts = []
    for check_id, mapping in plan["checks"].items():
        missing = {key: errors.get(key, "Missing job") for key in mapping["jobs"] if key not in receipts}
        status = "failed" if missing else "passed"
        details = {"id": check_id, "status": status, "executed": not missing, "return_code": 1 if missing else 0,
                   "jobs": mapping["jobs"], "errors": missing, "source": common_source}
        if not missing and mapping.get("require_fresh_import"):
            if not all(receipts[key]["result"].get("fresh_import") is True for key in mapping["jobs"]):
                details.update(status="failed", return_code=1, error="Successful fresh product import is absent")
        if not missing and mapping.get("required_pck_member"):
            try:
                receipt = receipts[mapping["jobs"][0]]
                pack = root / "native-receipts" / mapping["jobs"][0] / receipt["pck"]["path"]
                require(pack.is_file() and not pack.is_symlink() and pack.stat().st_size == receipt["pck"]["bytes"] and
                        native.sha256(pack) == receipt["pck"]["sha256"], "Actual exported and booted PCK is absent or changed")
                artifacts.append({**receipt["pck"], "path": str(pack.relative_to(root))})
            except (KeyError, OSError, ValueError) as error:
                details.update(status="failed", return_code=1, error=str(error))
        if not missing and mapping.get("external_requirement"):
            details.update(status="blocked", executed=False, return_code=None,
                           unresolved=mapping["external_requirement"], native_subchecks_passed=True)
        details["job_evidence"] = [{"job": key, "receipt_sha256": native.sha256(root / "native-receipts" / key / "receipt.json"),
                                   "original_archive": receipts[key]["archive"]} for key in mapping["jobs"] if key in receipts]
        checks.append(details)
    return checks, common_source or {}, artifacts


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("matrix", "run", "collect", "check-plan"))
    parser.add_argument("--provider", choices=("github", "gitlab"), default="github")
    parser.add_argument("--job")
    parser.add_argument("--root", type=Path, default=Path.cwd())
    args = parser.parse_args()
    root = args.root.resolve()
    plan = load_plan()
    if args.action == "matrix":
        print(json.dumps({"include": [{"job": job["key"], "timeout": job["job_timeout_minutes"],
                                       "blender": "1" if job.get("requires_blender") else "0"} for job in plan["jobs"]]}))
        return 0
    if args.action == "check-plan":
        policy = read_json(root / "ci/dual-platform-policy.json")
        require(set(plan["checks"]) == {check["id"] for check in policy["required_checks"]}, "Policy scopes differ from actual execution mapping")
        for job in plan["jobs"]:
            definition = native.workflow_definition(root / job["workflow"], job)
            require(definition["timeout-minutes"] == job["source_timeout_minutes"], "Original native budget changed")
            for original, bound in zip(definition["steps"], job["steps"]):
                require(classify_step(original) == bound["kind"], "A required original command was reclassified")
        print(json.dumps({"scope": "Static executable bindings only", "jobs": len(plan["jobs"]), "checks": len(plan["checks"])}))
        return 0
    manifest = bound_manifest(plan, root, args.provider)
    identity = execution_identity(args.provider, manifest, dict(os.environ))
    if args.action == "run":
        require(bool(args.job), "A native job key is required")
        job = native.find_job(manifest, args.job)
        try:
            code = native.execute(args.job, manifest, args.provider, read_json(HERE / "generated-import-files.json"))
        finally:
            receipt = make_receipt(root, job, identity)
        return code if code else (0 if receipt["status"] == "passed" else 1)
    checks, source, artifacts = collect_checks(plan, root, identity)
    status = "failed" if any(check["status"] == "failed" for check in checks) else "blocked" if any(check["status"] == "blocked" for check in checks) else "passed"
    output = root / "dual-proof"
    for check in checks:
        native.write_json(output / "checks" / (check["id"] + ".json"), check)
    native.write_json(output / "checks.json", {"schema_version": 1, **identity, "source": source,
                      "created_at": datetime.now(timezone.utc).isoformat(), "status": status, "checks": checks,
                      "artifacts": artifacts, "release_accepted": False, "android_device_acceptance": False,
                      "internal_pck_available": bool(artifacts)})
    print(json.dumps({"status": status, "checks": {item["id"]: item["status"] for item in checks},
                      "internal_pck_available": bool(artifacts), "report": "dual-proof/checks.json"}))
    return 1 if status == "failed" else 2 if status == "blocked" else 0


if __name__ == "__main__":
    raise SystemExit(main())
