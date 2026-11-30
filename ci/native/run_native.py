#!/usr/bin/env python3
"""Execute preserved native QA recipes on the verified current GitHub/GitLab source."""

from __future__ import annotations

import argparse
import glob
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import traceback
import xml.etree.ElementTree as ET
import zipfile


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "tools" / "ci"))
from source_parity import source_identity

ENGINE_NAME = "Godot_v4.6.3-stable_linux.x86_64"
MAX_PROOF_ARCHIVE_BYTES = 900_000_000
SOURCE_ROOTS = {"assets", "scripts", "scenes", "shaders", "addons", "tools", "config",
                "translations", "themes", "resources", ".github"}
SOURCE_FILES = {"project.godot", "export_presets.cfg", ".gitignore", ".gitattributes"}
EXPRESSION = re.compile(r"\$\{\{\s*(.*?)\s*\}\}")


def sha256(path: Path) -> str:
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def blob_sha(data: bytes) -> str:
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n")


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def load_manifest() -> dict:
    value = json.loads((HERE / "jobs.json").read_text())
    if value.get("schema_version") != 1 or len(value.get("jobs", [])) != 30:
        raise ValueError("Invalid native port manifest")
    return value


def find_job(manifest: dict, key: str) -> dict:
    jobs = [job for job in manifest["jobs"] if job["key"] == key]
    if len(jobs) != 1:
        raise ValueError(f"Unknown or duplicate native job: {key}")
    return jobs[0]


def verified_current_source(checkout: Path, manifest: dict, environment: dict | None = None) -> dict:
    """Bind this product execution to the fresh same-pipeline GitHub readback.

    The preserved manifest commit identifies the original QA recipe. It must
    never select an older product while the provider reports a newer CI SHA.
    """
    env = os.environ if environment is None else environment
    project_id = str(env.get("CI_PROJECT_ID", ""))
    pipeline_id = str(env.get("CI_PIPELINE_ID", ""))
    commit = str(env.get("CI_COMMIT_SHA", ""))
    expected_url = "https://gitlab.com/" + manifest["gitlab_project_path"] + "/-/pipelines/" + pipeline_id
    if project_id != manifest["gitlab_project_id"] or not pipeline_id.isdigit() or int(pipeline_id) <= 0:
        raise ValueError("Current source requires the registered GitLab project and a real pipeline ID")
    if env.get("CI_PIPELINE_URL") != expected_url or not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("Current source requires the exact CI commit and pipeline URL")
    receipt_path = checkout / "artifacts/source-provenance/gitlab-source.json"
    receipt = json.loads(receipt_path.read_text())
    expected = {"schema_version": 1, "scope": "git_source_metadata", "provider": "gitlab",
                "github_repository": "Ullmann27/lumo-godot", "gitlab_project_id": int(project_id),
                "gitlab_project_path": manifest["gitlab_project_path"], "run_id": pipeline_id,
                "run_url": expected_url, "source_commit": commit}
    if any(receipt.get(key) != value for key, value in expected.items()) or receipt.get("github_checked") is not True:
        raise ValueError("Missing, stale or foreign independent GitHub source receipt")
    identity = source_identity(checkout, commit, receipt.get("source_tree", ""))
    if receipt.get("tree_entries_sha256") != identity["tree_entries_sha256"] or receipt.get("entry_count") != identity["entry_count"]:
        raise ValueError("Source receipt tree inventory differs from the actual checkout")
    return {"source_commit": identity["commit"], "source_tree": identity["tree"],
            "source_receipt_sha256": sha256(receipt_path),
            "recipe_source_commit": manifest["product_commit"],
            "recipe_source_tree": manifest["product_tree"]}


def workflow_definition(path: Path, job: dict) -> dict:
    import yaml
    raw = path.read_bytes()
    if blob_sha(raw) != job["workflow_blob"] or hashlib.sha256(raw).hexdigest() != job["workflow_sha256"]:
        raise ValueError(f"Source workflow changed: {job['workflow']}")
    definition = yaml.safe_load(raw)
    actual = definition["jobs"][job["source_job"]]
    if len(actual["steps"]) != len(job["steps"]):
        raise ValueError("Source step count changed")
    for original, bound in zip(actual["steps"], job["steps"]):
        code = original.get("run")
        digest = hashlib.sha256(code.encode()).hexdigest() if code is not None else None
        if digest != bound["run_sha256"] or original.get("if") != bound["condition"]:
            raise ValueError(f"Source step changed: {bound['index']}")
    return actual


def expand(value: str, context: dict[str, str]) -> str:
    def replacement(match: re.Match) -> str:
        expression = match.group(1).strip()
        if expression not in context:
            raise ValueError(f"Unsupported provider expression: {expression}")
        return context[expression]
    return EXPRESSION.sub(replacement, str(value))


def condition_applies(condition: str | None, matrix: dict, failed: bool) -> bool:
    if condition is None:
        return not failed
    if condition == "always()":
        return True
    match = re.fullmatch(r"matrix\.probe == '(precision|bauwelt)'", condition)
    if match:
        return not failed and matrix.get("probe") == match.group(1)
    raise ValueError(f"Unsupported executable condition: {condition}")


def adapt_script(code: str, context: dict[str, str]) -> tuple[str, list[dict]]:
    """Only known provider paths, venv flags and broken negated-grep gates change."""
    result = expand(code, context)
    changes: list[dict] = []
    engine_paths = [
        f'"$RUNNER_TEMP/godot-audio/{ENGINE_NAME}"',
        '"$RUNNER_TEMP/godot/godot"',
        '"$HOME/godot-bin/godot"',
        '"$RUNNER_TEMP/godot"',
        '"/tmp/godot"',
    ]
    for source in engine_paths:
        count = result.count(source)
        if count:
            result = result.replace(source, '"$LUMO_GODOT"')
            changes.append({"kind": "engine_path", "source": source, "count": count})
    result, count = re.subn(r"(?<![\w/\"'])/tmp/godot(?=[\s;]|$)", '"$LUMO_GODOT"', result)
    if count:
        changes.append({"kind": "engine_path", "source": "/tmp/godot", "count": count})
    source_url = "https://github.com/Ullmann27/lumo-godot.git"
    if source_url in result:
        result = result.replace(source_url, '"$LUMO_QA_SOURCE_ROOT"')
        changes.append({"kind": "baseline_origin", "destination": "exact local GitLab history"})
    if "--user" in result and "pip install" in result:
        lines = []
        for line in result.splitlines():
            if "pip install" in line:
                line = line.replace(" --user", "")
            lines.append(line)
        result = "\n".join(lines) + "\n"
        changes.append({"kind": "pip_venv", "removed": "--user only; package pins preserved"})
    lines = []
    for line in result.splitlines():
        match = re.fullmatch(r"(\s*)! (grep\s+.*)", line)
        if match:
            indent, command = match.groups()
            if any(char in command for char in (";", "&&", "||")):
                raise ValueError("Unsupported compound negated grep")
            pattern = re.search(r"'([^']*)'", command)
            if pattern is None:
                raise ValueError("Negated error grep has no auditable literal pattern")
            complete = pattern.group(1) + "|SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:"
            command = command[:pattern.start(1)] + complete + command[pattern.end(1):]
            # grep 0 means a found error, 1 means a clean readable log, 2 is an I/O failure.
            lines.extend([
                indent + "if " + command + "; then",
                indent + "  exit 1",
                indent + "else",
                indent + "  native_grep_status=$?",
                indent + '  test "$native_grep_status" -eq 1',
                indent + "fi",
            ])
            changes.append({"kind": "negated_grep", "original": line.strip(),
                            "semantics": "original patterns plus complete Godot engine errors and unreadable logs fail explicitly"})
        else:
            lines.append(line)
    result = "\n".join(lines) + "\n"
    if EXPRESSION.search(result) or "$GITHUB_PATH" in result:
        raise ValueError("Unadapted provider-specific execution")
    return result, changes


def run_process(command: list[str], cwd: Path, env: dict, log: Path,
                timeout_seconds: float) -> dict:
    log.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    timed_out = False
    with log.open("wb") as output:
        proc = subprocess.Popen(command, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, start_new_session=True)
        def drain() -> None:
            assert proc.stdout is not None
            while chunk := proc.stdout.read(65536):
                output.write(chunk)
                output.flush()
                sys.stdout.buffer.write(chunk)
                sys.stdout.buffer.flush()
        reader = threading.Thread(target=drain, daemon=True)
        reader.start()
        try:
            code = proc.wait(timeout=max(0.01, timeout_seconds))
        except subprocess.TimeoutExpired:
            timed_out = True
            os.killpg(proc.pid, signal.SIGTERM)
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(proc.pid, signal.SIGKILL)
                proc.wait(timeout=5)
            code = 124
        reader.join(timeout=10)
        if reader.is_alive():
            # A descendant that retained stdout must not hide an unfinished step.
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            reader.join(timeout=5)
            code = code or 125
    return {"exit_code": code, "timed_out": timed_out,
            "seconds": round(time.monotonic() - started, 6), "log_sha256": sha256(log)}


def check_source(root: Path) -> dict:
    changed_data = subprocess.check_output(["git", "-C", str(root), "diff", "HEAD", "--no-renames", "--name-only", "-z"])
    untracked_data = subprocess.check_output(["git", "-C", str(root), "ls-files", "--others", "--exclude-standard", "-z"])
    changed = []
    for status, data in (("tracked_change", changed_data), ("untracked", untracked_data)):
        for field in data.split(b"\0"):
            if not field:
                continue
            path = field.decode("utf-8", errors="strict")
            if Path(path).parts and (Path(path).parts[0] in SOURCE_ROOTS or path in SOURCE_FILES):
                changed.append({"status": status, "path": path})
    return {"passed": not changed, "changes": changed,
            "scope": sorted(SOURCE_ROOTS | SOURCE_FILES)}


def create_worktree(repo: Path, destination: Path, commit: str) -> None:
    if destination.exists():
        raise ValueError(f"Refusing an existing test worktree: {destination}")
    subprocess.run(["git", "-C", str(repo), "worktree", "add", "--detach", str(destination), commit],
                   check=True, stdout=subprocess.DEVNULL)
    if git(destination, "rev-parse", "HEAD") != commit:
        raise ValueError("Detached product worktree has the wrong revision")


def artifact_files(patterns: list[str], workspace: Path, temporary: Path) -> tuple[list[Path], list[str]]:
    allowed = (workspace.resolve(), temporary.resolve(), Path("/tmp"))
    found: set[Path] = set()
    missing = []
    for pattern in patterns:
        if not pattern.strip():
            continue
        if pattern.startswith("!"):
            raise ValueError("Unexpected artifact exclusion")
        full = pattern if Path(pattern).is_absolute() else str(workspace / pattern)
        matches = glob.glob(full, recursive=True)
        selected = []
        for match in matches:
            path = Path(match)
            selected.extend(path.rglob("*") if path.is_dir() else [path])
        files = []
        for path in selected:
            if not path.is_file() or path.is_symlink():
                continue
            resolved = path.resolve()
            if not any(resolved.is_relative_to(base) for base in allowed):
                raise ValueError(f"Artifact escaped its allowed output roots: {path}")
            if ".git" in path.parts or ".godot" in path.parts:
                raise ValueError(f"Git or import cache selected as an artifact: {path}")
            files.append(path)
        if not files:
            missing.append(pattern)
        found.update(files)
    return sorted(found), missing


def write_junit(destination: Path, result: dict) -> None:
    steps = [entry for entry in result.get("steps", []) if entry.get("kind") == "run"]
    suite = ET.Element("testsuite", name=result["job"], tests=str(len(steps)),
                       failures=str(sum(s["status"] == "failed" for s in steps)),
                       skipped=str(sum(s["status"] == "skipped" for s in steps)))
    for step in steps:
        case = ET.SubElement(suite, "testcase", name=step["name"],
                             classname=result["workflow"], time=str(step.get("seconds", 0)))
        if step["status"] == "failed":
            ET.SubElement(case, "failure", message=f"exit {step.get('exit_code')}").text = step.get("reason", "See original step log in proof.zip")
        elif step["status"] == "skipped":
            ET.SubElement(case, "skipped", message=step.get("reason", "Previous required step failed"))
    if result["status"] != "passed" and not any(s["status"] == "failed" for s in steps):
        suite.set("tests", str(len(steps) + 1))
        suite.set("failures", "1")
        case = ET.SubElement(suite, "testcase", name="provider, source or artifact contract")
        ET.SubElement(case, "failure", message=result.get("error", "Required native contract failed"))
    ET.ElementTree(suite).write(destination, encoding="utf-8", xml_declaration=True)


def archive_proof(destination: Path, work: Path, artifact_sets: list[dict],
                  workspace: Path, temporary: Path, result: dict) -> None:
    selected: dict[str, Path] = {}
    manifest = []
    for item in artifact_sets:
        files, missing = artifact_files(item["patterns"], workspace, temporary)
        item["missing"] = missing
        item["files"] = len(files)
        if not files and item["if_no_files_found"] == "error":
            result["status"] = "failed"
            result.setdefault("errors", []).append("Required artifact group is empty: " + item["name"])
        for path in files:
            if path.is_relative_to(temporary):
                relative = Path("original-artifacts/runner-temp") / path.relative_to(temporary)
            elif path.is_relative_to(workspace):
                relative = Path("original-artifacts/workspace") / path.relative_to(workspace)
            else:
                relative = Path("original-artifacts/system-tmp") / path.relative_to("/tmp")
            selected[relative.as_posix()] = path
    for path in sorted((work / "steps").rglob("*")):
        if path.is_file():
            selected["runner/steps/" + path.relative_to(work / "steps").as_posix()] = path
    for name in ("source.json", "source-integrity.json", "workflow.yml", "renderer.log", "exception.log"):
        path = work / name
        if path.is_file():
            selected["runner/" + name] = path
    for name, path in sorted(selected.items()):
        manifest.append({"path": name, "bytes": path.stat().st_size, "sha256": sha256(path)})
    write_json(work / "artifact-manifest.json", manifest)
    result["artifact_groups"] = artifact_sets
    result["artifact_files"] = len(manifest)
    write_json(work / "result.json", result)
    with zipfile.ZipFile(destination, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name, path in sorted(selected.items()):
            archive.write(path, name)
        archive.write(work / "artifact-manifest.json", "artifact-manifest.json")
        archive.write(work / "result.json", "result.json")
    if destination.stat().st_size >= MAX_PROOF_ARCHIVE_BYTES:
        raise ValueError("Native proof archive exceeds the conservative 900 MB upload budget; retain it and use private package transport")
    result["archive"] = {"bytes": destination.stat().st_size, "sha256": sha256(destination)}


def execute(key: str) -> int:
    manifest = load_manifest()
    job = find_job(manifest, key)
    checkout = Path(os.environ["CI_PROJECT_DIR"]).resolve()
    if str(os.environ.get("CI_PROJECT_ID")) != manifest["gitlab_project_id"]:
        raise ValueError("This QA manifest belongs to a different GitLab project")
    identity = verified_current_source(checkout, manifest)
    product_commit = identity["source_commit"]
    product_tree = identity["source_tree"]
    if not re.fullmatch(r"/[A-Za-z0-9_./-]+", str(checkout)):
        raise ValueError("Unsupported checkout path for the preserved shell blocks")
    output = checkout / "native-proof" / key
    output.mkdir(parents=True, exist_ok=True)
    work = checkout / ".native-ci" / key
    work.mkdir(parents=True, exist_ok=False)
    temporary = work / "runner-temp"
    temporary.mkdir()
    workspace = work / "workspace"
    product = workspace / "production" if key == "lumo-nextgen-fleet-review" else workspace
    result = {"schema_version": 1, "provider": "gitlab", "job": key,
              "workflow": job["workflow"], "workflow_blob": job["workflow_blob"],
              "product_commit": product_commit, "product_tree": product_tree,
              "recipe_source_commit": identity["recipe_source_commit"], "recipe_source_tree": identity["recipe_source_tree"],
              "source_receipt_sha256": identity["source_receipt_sha256"],
              "pipeline_id": os.environ.get("CI_PIPELINE_ID"), "job_id": os.environ.get("CI_JOB_ID"),
              "pipeline_url": os.environ.get("CI_PIPELINE_URL"),
              "ci_harness_commit": os.environ.get("CI_COMMIT_SHA"),
              "status": "failed", "steps": [], "scope": "Actual current-source execution of 29 preserved native QA recipes; no Android device performance claim"}
    artifacts = []
    start = time.monotonic()
    deadline = start + job["source_timeout_minutes"] * 60
    try:
        provider = os.environ.get("LUMO_SOURCE_PROVIDER", "gitlab_history")
        if provider == "gitlab_history":
            source_repo = checkout
            source_url = "https://gitlab.com/" + manifest["gitlab_project_path"] + ".git"
        elif provider == "github_public_bootstrap":
            source_repo = work / "public-source"
            source_url = "https://github.com/Ullmann27/lumo-godot.git"
            source_repo.mkdir()
            subprocess.run(["git", "init", "--bare", str(source_repo)], check=True, stdout=subprocess.DEVNULL)
            subprocess.run(["git", "-C", str(source_repo), "remote", "add", "origin", source_url], check=True)
            fetch_log = work / "steps" / "public-source-fetch.log"
            fetched = run_process(["git", "-C", str(source_repo), "fetch", "--no-tags", "--depth=1", "origin", product_commit, *job["baseline_commits"]],
                                  checkout, dict(os.environ), fetch_log, 600)
            if fetched["exit_code"]:
                raise ValueError("Exact public GitHub source fetch failed; GitLab migration is still incomplete")
        else:
            raise ValueError("Unknown source provider; no automatic fallback is allowed")
        result["product_source_provider"] = provider
        result["product_source_url"] = source_url
        if git(source_repo, "rev-parse", product_commit + "^{tree}") != product_tree:
            raise ValueError("Verified current product tree is absent or incorrect")
        for commit in job["baseline_commits"]:
            if git(source_repo, "rev-parse", commit + "^{commit}") != commit:
                raise ValueError("Required historical image baseline is absent")
        if product != workspace:
            workspace.mkdir()
        create_worktree(source_repo, product, product_commit)
        if product != workspace:
            harness = workspace / "harness"
            subprocess.run(["git", "-C", str(source_repo), "worktree", "add", "--detach", "--no-checkout", str(harness), product_commit], check=True)
            subprocess.run(["git", "-C", str(harness), "sparse-checkout", "set", "--no-cone", "/scripts/tests/kart_nextgen_fleet_capture.gd", "/.github/workflows/lumo-nextgen-fleet-review.yml"], check=True)
            subprocess.run(["git", "-C", str(harness), "checkout", "--detach", product_commit], check=True)
        workflow_path = product / job["workflow"]
        source = workflow_definition(workflow_path, job)
        shutil.copyfile(workflow_path, work / "workflow.yml")
        engine = checkout / ".native-tools/bin" / ENGINE_NAME
        if sha256(engine) != manifest["engine"]["binary_sha256"]:
            raise ValueError("Engine binary hash mismatch")
        version = subprocess.check_output([str(engine), "--version"], text=True).strip()
        if version != manifest["engine"]["version"]:
            raise ValueError("Engine version mismatch")
        context = {"github.event.pull_request.head.sha || github.sha": product_commit,
                   "github.sha": product_commit, "github.run_id": str(os.environ["CI_PIPELINE_ID"]),
                   "github.workspace": str(workspace), "runner.temp": str(temporary),
                   "matrix.probe": str(job["matrix"].get("probe", ""))}
        env = dict(os.environ)
        env.update({"RUNNER_TEMP": str(temporary), "GITHUB_WORKSPACE": str(workspace),
                    "GITHUB_SHA": product_commit, "LUMO_GODOT": str(engine),
                    "LUMO_QA_SOURCE_ROOT": str(source_repo), "LIBGL_ALWAYS_SOFTWARE": "1",
                    "PATH": str(checkout / ".native-tools/python/bin") + os.pathsep + str(engine.parent) + os.pathsep + env["PATH"]})
        env.update({k: expand(v, context) for k, v in source.get("env", {}).items()})
        # Register always-artifacts before execution so parser errors and hard timeouts
        # cannot prevent retention of the original workflow's diagnostic paths.
        for original, bound in zip(source["steps"], job["steps"]):
            if bound["kind"] == "artifact" and original.get("if") == "always()":
                spec = original["with"]
                artifacts.append({"name": expand(spec["name"], context),
                                  "patterns": expand(spec["path"], context).splitlines(),
                                  "if_no_files_found": spec.get("if-no-files-found", "warn")})
        write_json(work / "source.json", {**{k: result[k] for k in ("provider", "product_commit", "product_tree", "recipe_source_commit", "recipe_source_tree", "source_receipt_sha256", "product_source_provider", "product_source_url", "workflow", "workflow_blob", "pipeline_id", "job_id", "pipeline_url", "ci_harness_commit")},
                                         "engine_binary_sha256": sha256(engine), "engine_version": version,
                                         "matrix": job["matrix"], "historical_baselines": job["baseline_commits"]})
        if job["requires_real_renderer"]:
            render = run_process(["xvfb-run", "-a", "-s", "-screen 0 1280x1024x24", "glxinfo", "-B"],
                                 product, env, work / "renderer.log", 60)
            text = (work / "renderer.log").read_text(errors="replace")
            if render["exit_code"] or "OpenGL renderer string:" not in text or "OpenGL version string:" not in text:
                raise ValueError("A real Xvfb/Mesa OpenGL context is unavailable")
        # Source transport and renderer discovery have separate setup headroom.
        # Every preserved QA block retains the original complete workflow budget.
        deadline = time.monotonic() + job["source_timeout_minutes"] * 60
        failed = False
        for original, bound in zip(source["steps"], job["steps"]):
            step = {**bound, "status": "provider_adapted"}
            result["steps"].append(step)
            kind = bound["kind"]
            if kind in {"checkout", "engine_cache", "display_setup"}:
                continue
            if kind == "engine_setup":
                # The only non-install side effect in these pinned setup blocks.
                if key == "lumo-meshy-runtime-qa":
                    (workspace / "meshy-proof").mkdir(exist_ok=True)
                continue
            if kind == "publication_to_job_artifact":
                step["status"] = "artifact_publication_only"
                step["reason"] = "Original PNG/JSON paths are archived privately by this job; no GitHub release write"
                continue
            if kind == "artifact":
                if condition_applies(original.get("if"), job["matrix"], failed):
                    spec = original["with"]
                    name = expand(spec["name"], context)
                    if not any(item["name"] == name for item in artifacts):
                        artifacts.append({"name": name,
                                          "patterns": expand(spec["path"], context).splitlines(),
                                          "if_no_files_found": spec.get("if-no-files-found", "warn")})
                else:
                    step["status"] = "skipped"
                continue
            if kind != "run":
                raise ValueError(f"Unsupported step kind: {kind}")
            if not condition_applies(original.get("if"), job["matrix"], failed):
                step["status"] = "skipped"
                step["reason"] = "Matrix branch not selected" if not failed else "A required preceding step failed"
                continue
            if time.monotonic() >= deadline:
                step.update(status="failed", exit_code=124, reason="Original workflow execution budget exhausted")
                failed = True
                continue
            script, changes = adapt_script(original["run"], context)
            step_env = dict(env)
            step_env.update({k: expand(v, context) for k, v in original.get("env", {}).items()})
            prefix = f"{bound['index']:02d}"
            script_path = work / "steps" / (prefix + ".sh")
            script_path.parent.mkdir(exist_ok=True)
            script_path.write_text(script)
            step["adaptations"] = changes
            step["executed_script_sha256"] = sha256(script_path)
            print(f"[NativeGitLab] START {key} / {bound['index']}: {bound['name']}", flush=True)
            duration = min(deadline - time.monotonic(), original.get("timeout-minutes", job["source_timeout_minutes"]) * 60)
            execution = run_process(["bash", "--noprofile", "--norc", "-e", "-o", "pipefail", str(script_path)],
                                    workspace, step_env, work / "steps" / (prefix + ".log"), duration)
            step.update(execution)
            step["status"] = "passed" if execution["exit_code"] == 0 else "failed"
            failed |= step["status"] == "failed"
            print(f"[NativeGitLab] {step['status'].upper()} {key} / {bound['index']}", flush=True)
        integrity = check_source(product)
        write_json(work / "source-integrity.json", integrity)
        result["source_integrity"] = integrity
        failed |= not integrity["passed"]
        result["status"] = "failed" if failed else "passed"
    except Exception as error:
        result["status"] = "failed"
        result["error"] = f"{type(error).__name__}: {error}"
        print("[NativeGitLab] ERROR: " + result["error"], flush=True)
        (work / "exception.log").write_text(traceback.format_exc())
    finally:
        result["seconds"] = round(time.monotonic() - start, 6)
        try:
            archive_proof(output / "proof.zip", work, artifacts, workspace, temporary, result)
        except Exception as error:
            result["status"] = "failed"
            result.setdefault("errors", []).append("Artifact finalization: " + str(error))
        write_json(output / "result.json", result)
        write_junit(output / "junit.xml", result)
        print("[NativeGitLab] RESULT " + json.dumps({k: result.get(k) for k in ("job", "status", "product_commit", "product_tree", "seconds", "error", "errors", "archive")}), flush=True)
    return 0 if result["status"] == "passed" else 1


def finalize(key: str) -> int:
    """Only retain failure diagnostics after an interrupted job; never convert it to success."""
    checkout = Path(os.environ["CI_PROJECT_DIR"])
    output = checkout / "native-proof" / key
    output.mkdir(parents=True, exist_ok=True)
    result_path = output / "result.json"
    if result_path.is_file():
        return 0
    result = {"schema_version": 1, "provider": "gitlab", "job": key, "workflow": "setup-or-interrupted-execution",
              "status": "failed", "error": "Main QA runner did not finish; no passed native result exists", "steps": []}
    write_json(result_path, result)
    write_junit(output / "junit.xml", result)
    work = checkout / ".native-ci" / key
    if work.exists():
        with zipfile.ZipFile(output / "interrupted-logs.zip", "w", compression=zipfile.ZIP_DEFLATED) as archive:
            for path in sorted((work / "steps").glob("*")):
                if path.is_file() and path.suffix in {".log", ".sh"}:
                    archive.write(path, "steps/" + path.name)
    return 0


def check_repository_source() -> int:
    """Cheap full-port preflight, before thirty jobs can download tools or import."""
    manifest = load_manifest()
    checkout = Path(os.environ["CI_PROJECT_DIR"])
    if str(os.environ.get("CI_PROJECT_ID")) != manifest["gitlab_project_id"]:
        raise ValueError("Unexpected GitLab project")
    identity = verified_current_source(checkout, manifest)
    # Validate the current recipe before any product job downloads tools. A
    # changed workflow needs a reviewed rebind, not a fallback to older source.
    for job in manifest["jobs"]:
        workflow_definition(checkout / job["workflow"], job)
    for commit in sorted({sha for job in manifest["jobs"] for sha in job["baseline_commits"]}):
        if git(checkout, "rev-parse", commit + "^{commit}") != commit:
            raise ValueError("The historical image comparison source is absent")
    print("[NativeGitLabSource] PASS: current CI/GitHub identity, unchanged QA recipes and historical baselines; no product acceptance",
          identity["source_commit"], identity["source_tree"])
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("run", "finalize", "check-source"))
    parser.add_argument("--job")
    args = parser.parse_args()
    if args.action == "check-source":
        return check_repository_source()
    if not args.job:
        parser.error("--job is required for execution and finalization")
    return execute(args.job) if args.action == "run" else finalize(args.job)


if __name__ == "__main__":
    raise SystemExit(main())
