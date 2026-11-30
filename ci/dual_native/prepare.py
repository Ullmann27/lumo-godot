#!/usr/bin/env python3
"""Bind current unchanged workflow commands to the mandatory native test plan."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import yaml

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import verify_dual_platform_provenance as provenance


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def blob_sha(raw: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def bind_jobs(root: Path, plan: dict, setup: dict) -> list[dict]:
    jobs = []
    for item in plan["jobs"]:
        raw = (root / item["workflow"]).read_bytes()
        workflow = yaml.safe_load(raw)
        source = workflow["jobs"][item["source_job"]]
        provenance.require("defaults" not in source and "services" not in source, "New execution defaults/services need provider review")
        steps = []
        for index, step in enumerate(source["steps"]):
            provenance.require(step.get("shell", "bash") == "bash" and "working-directory" not in step and not step.get("continue-on-error", False),
                               "Unreviewed shell, working directory or allowed failure in " + item["key"])
            uses = step.get("uses")
            code = step.get("run")
            digest = hashlib.sha256(code.encode()).hexdigest() if code is not None else None
            if uses:
                if uses == "actions/checkout@v4": kind = "checkout"
                elif uses == "actions/upload-artifact@v4": kind = "artifact"
                elif uses == "actions/cache@v4":
                    provenance.require(".godot" not in step.get("with", {}).get("path", ""), "Import caches must never be restored")
                    kind = "engine_cache"
                else: raise provenance.GateError("Unreviewed provider action: " + uses)
            elif digest in setup: kind = setup[digest]
            elif code is not None:
                provenance.require(not re.search(r"\bgit\s+(push|commit)\b|\bgh\s+(release|api)\b", code), "Mutating historical workflow is not acceptance: " + item["key"])
                provenance.require("$GITHUB_PATH" not in code, "New setup block needs provider review: " + item["key"])
                kind = "run"
            else: raise provenance.GateError("Unknown source step")
            steps.append({"index": index, "name": step.get("name", uses or str(index)), "kind": kind,
                          "run_sha256": digest, "condition": step.get("if")})
        timeout = source.get("timeout-minutes")
        provenance.require(isinstance(timeout, int) and timeout > 0, "Original job needs its full explicit execution budget")
        combined = "\n".join(step.get("run", "") for step in source["steps"])
        jobs.append({**item, "workflow_blob": blob_sha(raw), "workflow_sha256": hashlib.sha256(raw).hexdigest(),
                     "steps": steps, "source_timeout_minutes": timeout,
                     "requires_real_renderer": "xvfb-run" in combined or item["key"] == "lumo-nextgen-fleet-review",
                     "workflow_env": workflow.get("env", {})})
    provenance.require(len({j["key"] for j in jobs}) == len(jobs), "Duplicate native jobs")
    return jobs


def build_manifest(root: Path, provider: str, output: Path) -> dict:
    policy = provenance.read_json(root / "ci/dual-platform-policy.json")
    provenance.validate_policy(policy)
    plan = provenance.read_json(root / "ci/dual_native/plan.json")
    jobs = bind_jobs(root, plan, provenance.read_json(root / "ci/dual_native/setup-bindings.json"))
    provenance.require({check["id"] for check in policy["required_checks"]} == {job["key"] for job in jobs} | {"pck-export-boot"}, "Policy and executable roster differ")
    source, inventory = provenance.collect_source(root, policy)
    for commit in sorted({sha for job in jobs for sha in job["baseline_commits"]}):
        provenance.require(git(root, "rev-parse", commit + "^{commit}") == commit, "Historical comparison commit is missing")
    if provider == "github":
        provenance.require(os.environ.get("GITHUB_ACTIONS") == "true" and os.environ.get("GITHUB_REPOSITORY") == policy["repository"], "Wrong execution provider")
        provenance.require(os.environ.get("GITHUB_SHA") == source["commit"], "GitHub run and actual checkout differ")
        run_id, job_id = os.environ["GITHUB_RUN_ID"], os.environ["GITHUB_JOB"]
        url = f"https://github.com/{policy['repository']}/actions/runs/{run_id}"
        project_id = None
        execution_commit, execution_tree = source["commit"], source["tree"]
    else:
        provenance.require(os.environ.get("GITLAB_CI") == "true", "Wrong independent execution provider")
        allowed = {str(item["id"]): item["path"] for item in policy["gitlab_projects"]}
        project_id = os.environ.get("CI_PROJECT_ID", "")
        provenance.require(project_id in allowed, "Unexpected GitLab project")
        provenance.require(os.environ.get("LUMO_PRODUCT_COMMIT") == source["commit"], "Canonical checkout differs from requested product")
        execution_root = Path(os.environ["CI_PROJECT_DIR"])
        execution_commit, execution_tree = git(execution_root, "rev-parse", "HEAD"), git(execution_root, "rev-parse", "HEAD^{tree}")
        provenance.require(os.environ.get("CI_COMMIT_SHA") == execution_commit, "GitLab execution checkout differs from pipeline commit")
        provenance.require(policy.get("gitlab_source_transport") == "fresh-canonical-checkout", "Canonical source transport is not approved")
        run_id, job_id = os.environ["CI_PIPELINE_ID"], os.environ["CI_JOB_ID"]
        url = f"https://gitlab.com/{allowed[project_id]}/-/pipelines/{run_id}"
        first_run = os.environ.get("LUMO_GITHUB_ACCEPTANCE_RUN", "")
        provenance.require(first_run.isdigit(), "Completed first GitHub run is required")
        first = provenance.api_get(f"https://api.github.com/repos/{policy['repository']}/actions/runs/{first_run}", "github")
        provenance.require(first.get("head_sha") == source["commit"] and first.get("status") == "completed" and first.get("conclusion") == "success"
                           and first.get("path", "").split("@", 1)[0] == policy["github_workflow_path"], "Complete first GitHub acceptance has not succeeded on this exact commit")
    manifest = {"schema_version": 2, "execution_provider": provider, "checkout_root": str(root),
                "product_commit": source["commit"], "product_tree": source["tree"], "source": source,
                "engine": policy["engine"], "policy_sha256": provenance.object_sha256(policy),
                "pipeline_id": run_id, "job_id": job_id, "project_id": project_id, "pipeline_url": url,
                "repository_url": f"https://github.com/{policy['repository']}.git", "started_at": datetime.now(timezone.utc).isoformat(),
                "jobs": jobs, "run_attempt": str(os.environ.get("GITHUB_RUN_ATTEMPT", "1")),
                "execution_commit": execution_commit, "execution_tree": execution_tree,
                "source_transport": "provider-checkout" if provider == "github" else "fresh-canonical-checkout",
                "github_acceptance_run": os.environ.get("LUMO_GITHUB_ACCEPTANCE_RUN")}
    output.mkdir(parents=True, exist_ok=True)
    manifest["source_manifest_path"] = str(output / "source-files.json")
    (output / "source-files.json").write_text(json.dumps(inventory, indent=2) + "\n")
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--provider", choices=("github", "gitlab"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    manifest = build_manifest(ROOT, args.provider, args.output.resolve())
    print(json.dumps({"provider": args.provider, "commit": manifest["product_commit"], "tree": manifest["product_tree"], "jobs": len(manifest["jobs"])}))


if __name__ == "__main__":
    main()
