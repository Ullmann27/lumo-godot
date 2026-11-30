#!/usr/bin/env python3
"""Run the existing native PCK minimum on any prepared Linux runner.

This creates a test candidate, never GitHub/GitLab acceptance. It provisions no
cloud resources, calls no AI API, and cannot sign or release an Android APK.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import html
import importlib
import importlib.metadata
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
PROVIDERS = ("github", "gitlab")


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, stderr=subprocess.STDOUT).strip()


def read_number(path: Path) -> int | None:
    try:
        value = path.read_text().strip()
        return int(value) if value.isdigit() else None
    except OSError:
        return None


def memory_observation(proc: Path = Path("/proc/meminfo"), cgroup: Path = Path("/sys/fs/cgroup")) -> dict:
    try:
        values = {key: int(value) * 1024 for key, value in re.findall(r"^(MemTotal|MemAvailable):\s+(\d+) kB$", proc.read_text(), re.MULTILINE)}
    except OSError:
        values = {}
    limit = read_number(cgroup / "memory.max")
    current = read_number(cgroup / "memory.current")
    if limit is None:
        limit = read_number(cgroup / "memory/memory.limit_in_bytes")
        current = read_number(cgroup / "memory/memory.usage_in_bytes")
    available = values.get("MemAvailable")
    if limit is not None and current is not None:
        remaining = max(0, limit - current)
        available = min(available, remaining) if available is not None else remaining
    return {"host_total_bytes": values.get("MemTotal"), "host_available_bytes": values.get("MemAvailable"),
            "cgroup_limit_bytes": limit, "cgroup_current_bytes": current, "effective_available_bytes": available}


def environment_name(env: dict[str, str]) -> str:
    if env.get("RENDER") == "true" or env.get("RENDER_SERVICE_ID"):
        return "render"
    if env.get("CLAUDE_CODE_REMOTE") == "true":
        return "claude-code-cloud"
    if env.get("GITHUB_ACTIONS") == "true":
        return "github-candidate"
    if env.get("GITLAB_CI") == "true":
        return "gitlab-candidate"
    return "local-or-other-runner"


def assess_resources(observed: dict, reservation: dict) -> list[dict]:
    blockers = []
    for key in ("disk_free_bytes", "memory_available_bytes"):
        if key not in reservation:
            continue
        minimum = reservation[key]
        value = observed.get(key)
        if type(value) is not int:
            blockers.append({"category": "infrastructure", "code": key + "_unknown", "required_bytes": minimum})
        elif value < minimum:
            blockers.append({"category": "resource", "code": key + "_below_reserved_budget", "observed_bytes": value, "required_bytes": minimum})
    return blockers


def selected_budget(config: dict, disk_mib: int | None = None, memory_mib: int | None = None, reason: str | None = None) -> dict:
    changed = disk_mib is not None or memory_mib is not None
    if changed and (not isinstance(reason, str) or len(reason.strip()) < 16):
        raise ValueError("An explicit resource budget needs a specific recorded reason of at least 16 characters")
    result = dict(config["reservation"])
    for key, value in (("disk_free_bytes", disk_mib), ("memory_available_bytes", memory_mib)):
        if value is not None:
            if type(value) is not int or value <= 0:
                raise ValueError("Resource budgets must be positive integer MiB values")
            result[key] = value * 1024 * 1024
    result["override"] = changed
    result["reason"] = reason.strip() if changed else None
    result["default_disk_free_bytes"] = config["reservation"]["disk_free_bytes"]
    result["default_memory_available_bytes"] = config["reservation"]["memory_available_bytes"]
    return result


def canonical_absolute(path: Path, name: str) -> Path:
    if not path.is_absolute() or path.resolve() != path:
        raise ValueError(name + " must be an absolute canonical path without symlink ancestors")
    return path


def filesystem_observation(path: Path) -> dict:
    requested = path.resolve()
    existing = requested
    while not existing.exists() and existing != existing.parent:
        existing = existing.parent
    stat = existing.stat()
    disk = shutil.disk_usage(existing)
    fs_type, mountpoint = "unknown", None
    try:
        for line in Path("/proc/self/mountinfo").read_text().splitlines():
            before, after = line.split(" - ", 1)
            encoded = before.split()[4]
            mount = Path(re.sub(r"\\([0-7]{3})", lambda match: chr(int(match.group(1), 8)), encoded))
            if requested.is_relative_to(mount) and (mountpoint is None or len(str(mount)) > len(str(mountpoint))):
                fs_type, mountpoint = after.split()[0], mount
    except (OSError, ValueError, IndexError):
        pass
    return {"requested_path": str(path), "resolved_path": str(requested), "observed_existing_path": str(existing),
            "device": str(stat.st_dev), "filesystem_type": fs_type, "mountpoint": str(mountpoint) if mountpoint else None,
            "ram_backed": fs_type in {"tmpfs", "ramfs"}, "total_bytes": disk.total, "used_bytes": disk.used, "free_bytes": disk.free}


def group_filesystems(observations: dict[str, dict], role_budgets: dict[str, int]) -> list[dict]:
    grouped = {}
    for role, observed in observations.items():
        key = observed["device"]
        group = grouped.setdefault(key, {"device": key, "free_bytes": observed["free_bytes"], "filesystem_type": observed["filesystem_type"],
                                        "ram_backed": observed["ram_backed"], "roles": [], "required_growth_bytes": 0})
        group["free_bytes"] = min(group["free_bytes"], observed["free_bytes"])
        group["roles"].append(role)
        group["required_growth_bytes"] += role_budgets[role]
    return list(grouped.values())


def memory_requirement(reservation: dict, filesystems: list[dict]) -> dict:
    if len({item["device"] for item in filesystems}) != len(filesystems):
        raise ValueError("Filesystem devices must be grouped once before reserving RAM")
    ram_growth = sum(item["required_growth_bytes"] for item in filesystems if item["ram_backed"])
    process = reservation["memory_available_bytes"]
    return {"process_reservation_bytes": process, "ram_backed_growth_bytes": ram_growth,
            "total_required_available_bytes": process + ram_growth}


def doctor(root: Path = ROOT, *, work_directory: Path | None = None, tools_directory: Path | None = None,
           output_directory: Path | None = None, disk_budget_mib: int | None = None,
           memory_budget_mib: int | None = None, budget_reason: str | None = None) -> dict:
    config = read_json(root / "ci/cloud/native-candidate.json")
    reservation = selected_budget(config, disk_budget_mib, memory_budget_mib, budget_reason)
    work = canonical_absolute(work_directory, "Work directory") if work_directory is not None else root.resolve() / ".native-ci"
    tool_root = canonical_absolute(tools_directory, "Tools directory") if tools_directory is not None else root.resolve() / ".native-tools"
    output = (output_directory or root / "dist/lumo-native-candidate").resolve()
    locations = {"tools": tool_root, "work": work, "output": output}
    for first, second in (("tools", "work"), ("tools", "output"), ("work", "output")):
        if locations[first].is_relative_to(locations[second]) or locations[second].is_relative_to(locations[first]):
            raise ValueError("Candidate tool, work and output directories must be separate, non-overlapping locations")
    memory = memory_observation()
    storage = {role: filesystem_observation(path) for role, path in locations.items()}
    weights = config["disk_role_weights"]
    total_weight = sum(weights.values())
    role_budgets = {role: reservation["disk_free_bytes"] * weight // total_weight for role, weight in weights.items()}
    tools_present = (tool_root / "bin" / config["engine_binary"]).is_file() and (tool_root / "python/bin/python").is_file()
    if tools_present:
        role_budgets["tools"] = 0  # Already allocated bytes are excluded from free space; no duplicate reservation.
    filesystems = group_filesystems(storage, role_budgets)
    memory_plan = memory_requirement(reservation, filesystems)
    blockers = assess_resources({"memory_available_bytes": memory["effective_available_bytes"]},
                                {"memory_available_bytes": memory_plan["total_required_available_bytes"]})
    for filesystem in filesystems:
        for blocker in assess_resources({"disk_free_bytes": filesystem["free_bytes"]}, {"disk_free_bytes": filesystem["required_growth_bytes"]}):
            blockers.append({**blocker, "device": filesystem["device"], "roles": filesystem["roles"]})
    system, machine = platform.system(), platform.machine()
    if system != "Linux" or machine not in ("x86_64", "AMD64"):
        blockers.append({"category": "infrastructure", "code": "unreviewed_engine_platform", "system": system, "machine": machine})
    tools = {name: shutil.which(name) for name in ("git", "python3", "java", "flutter", "sdkmanager", "apksigner", "claude", "render")}
    if not tools["git"]:
        blockers.append({"category": "infrastructure", "code": "git_missing"})
    if sys.version_info < (3, 11):
        blockers.append({"category": "infrastructure", "code": "python_3_11_required"})
    environment = environment_name(dict(os.environ))
    return {"schema": "game.build-environment/v1", "observed_at": datetime.now(timezone.utc).isoformat(),
            "environment": environment, "system": system, "machine": machine, "cpu_count": os.cpu_count(),
            "storage_locations": storage, "filesystems": filesystems, "memory": memory,
            "memory_requirement": memory_plan,
            "ram_backed_reserved_growth_bytes": memory_plan["ram_backed_growth_bytes"],
            "ram_storage_note": "Additional RAM-backed filesystem growth is added once per device to the process reservation; neither budget is a measured minimum or preallocated space.",
            "tools": tools, "prepared_native_tools_present": tools_present, "role_budgets": role_budgets,
            "reservation": reservation, "blockers": blockers,
            "resource_preflight_passed": not blockers, "cloud_budget_verified": False,
            "cost_scope": "This read-only probe cannot inspect subscriptions, remaining provider quotas or spending limits. No remote build is scheduled.",
            "release_accepted": False}


def classify_failure(message: str, log_text: str = "") -> dict:
    text = message + "\n" + log_text
    rules = (
        ("resource", r"No space left on device|Disk quota exceeded|Cannot allocate memory|Out of memory|oom_kill"),
        ("quota", r"ci_quota_exceeded|pipeline_minutes_exhausted|billing.*(?:blocked|limit|payment)|quota.*exceeded"),
        ("authentication", r"HTTP Error (?:401|403)|Authentication failed|could not read Username|Permission denied \(publickey\)"),
        ("network", r"Could not resolve host|Temporary failure in name resolution|Network is unreachable|Connection timed out|HTTP Error 5\d\d"),
        ("infrastructure", r"error while loading shared libraries|cannot open shared object file|No such file or directory|Operation not permitted|Cannot open display"),
        ("source-integrity", r"Tracked source differs|Untracked source exists|Unmaterialized Git LFS|source.*changed|authored source|wrong revision|existing.*worktree|existing import cache|expected commit"),
        ("product", r"SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|\[NativePckBoot\] FAIL|ObjectDB instances leaked at exit|resources still in use at exit"),
    )
    causes = []
    for category, pattern in rules:
        match = re.search(pattern, text, re.IGNORECASE)
        if match:
            causes.append({"category": category, "matched_evidence": match.group(0)})
    if causes:
        # Preserve mixed causes. An explicit native error or source-integrity
        # violation can never disappear behind a filesystem/network symptom.
        priority = ("product", "source-integrity", "resource", "quota", "authentication", "network", "infrastructure")
        primary = min(causes, key=lambda item: priority.index(item["category"]))
        return {**primary, "message": message, "observed_causes": causes,
                "alternative_environment_may_help": primary["category"] in {"resource", "quota", "authentication", "network", "infrastructure"}}
    return {"category": "unclassified", "message": message, "observed_causes": [], "alternative_environment_may_help": False}


def full_acceptance(policy: dict) -> dict:
    return {"status": "blocked", "release_accepted": False, "required_providers": list(PROVIDERS),
            "reason": "A native test candidate supplies neither completed GitHub acceptance nor independent GitLab acceptance.",
            "checks": [{"id": item["id"], "github": "not_supplied", "gitlab": "not_supplied"} for item in policy["required_checks"]]}


def load_existing_producer():
    sys.path.insert(0, str(ROOT / "ci/dual_native"))
    return importlib.import_module("aggregate")


def capture_dependencies(policy: dict) -> dict:
    packages = sorted({(item.metadata.get("Name", ""), item.version) for item in importlib.metadata.distributions()})
    expected = read_json(ROOT / "ci/cloud/native-candidate.json")["python_packages"]
    for requirement in expected:
        name, version = requirement.split("==")
        if importlib.metadata.version(name) != version:
            raise ValueError("Installed Python dependency differs from reviewed candidate tools: " + name)
    system_packages = None
    if shutil.which("dpkg-query"):
        result = subprocess.run(["dpkg-query", "-W", "-f=${binary:Package} ${Version}\n"], text=True, capture_output=True, check=True, timeout=30)
        system_packages = sorted(result.stdout.splitlines())
    return {"schema": "game.native-candidate-dependencies/v1", "engine": policy["engine"],
            "python": sys.version, "platform": platform.platform(),
            "python_packages": [{"name": name, "version": version} for name, version in packages],
            "system_packages": system_packages, "independent_provider_comparison_performed": False}


def package_candidate(output: Path, record: dict, result: dict) -> None:
    required = {"status": "passed", "executed": True, "return_code": 0, "fresh_checkout": True, "fresh_import": True,
                "source_commit": record["source"]["commit"], "source_tree": record["source"]["tree"]}
    if any(type(result.get(key)) is not type(value) or result[key] != value for key, value in required.items()):
        raise ValueError("Existing PCK producer did not supply a successful exact-source minimum")
    pack = output / "lumo3d.pck"
    if digest(pack) != result["pck_sha256"] or pack.stat().st_size != result["pck_bytes"]:
        raise ValueError("Candidate PCK bytes changed after the boot probe")
    sidecar = {"repository": "https://github.com/Ullmann27/lumo-godot.git", "revision": record["source"]["commit"], "tree": record["source"]["tree"], "engine": "4.6.3",
               "engine_version_full": record["engine"]["version"], "engine_binary_sha256": record["engine"]["binary_sha256"],
               "pck_sha256": result["pck_sha256"], "bytes": result["pck_bytes"],
               "acceptance_status": "test-candidate-full-acceptance-blocked", "release_accepted": False}
    write_json(output / "lumo_game_source.json", sidecar)
    record["source_sidecar"] = {"path": "lumo_game_source.json", "sha256": digest(output / "lumo_game_source.json"),
                                "bytes": (output / "lumo_game_source.json").stat().st_size}
    record["source_manifest"] = {"path": "source-files.json", "sha256": digest(output / "source-files.json"),
                                 "bytes": (output / "source-files.json").stat().st_size}
    record["artifact"] = {"kind": "pck", "path": "lumo3d.pck", "source_commit": record["source"]["commit"],
                          "bytes": result["pck_bytes"], "sha256": result["pck_sha256"]}
    record["status"] = "candidate_available"
    record["minimum_runtime"] = result
    write_json(output / "candidate.json", record)
    with zipfile.ZipFile(output / "runtime-proof.zip", "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in ("candidate.json", "source-files.json", "build-dependencies.json", "environment.json", "lumo_game_source.json"):
            archive.write(output / name, name)
        for file in sorted((output / "checks").rglob("*")):
            if file.is_file() and not file.is_symlink():
                archive.write(file, file.relative_to(output).as_posix())
    (output / "SHA256SUMS").write_text("".join(f"{digest(output / name)}  {name}\n" for name in ("lumo3d.pck", "lumo_game_source.json", "candidate.json", "runtime-proof.zip")), encoding="utf-8")
    title = "LUMO native test candidate — complete acceptance blocked"
    (output / "index.html").write_text("<!doctype html><html lang='en'><meta charset='utf-8'><meta name='viewport' content='width=device-width'>"
        "<title>" + title + "</title><h1>" + title + "</h1><p>This download is a Godot PCK, not an Android APK or a release approval.</p>"
        "<p>Source: <code>" + html.escape(record["source"]["commit"]) + "</code></p><p>The exact pack passed the existing fresh import, export and native boot minimum. "
        "Both complete provider acceptances and Android host/device acceptance remain required.</p><ul>" + "".join("<li><a href='" + name + "'>" + name + "</a></li>" for name in
        ("lumo3d.pck", "lumo_game_source.json", "candidate.json", "SHA256SUMS", "runtime-proof.zip")) + "</ul></html>\n", encoding="utf-8")


def build_pck(expected_commit: str, output: Path, *, work_directory: Path | None = None, tools_directory: Path | None = None,
              disk_budget_mib: int | None = None, memory_budget_mib: int | None = None, budget_reason: str | None = None) -> dict:
    if not re.fullmatch(r"[0-9a-f]{40}", expected_commit):
        raise ValueError("An exact 40-character expected commit is required")
    output = output.resolve()
    if output.exists():
        raise ValueError("Refusing an existing candidate output directory")
    if work_directory is not None and canonical_absolute(work_directory, "Work directory").exists():
        raise ValueError("Refusing an existing candidate work directory")
    observed = doctor(work_directory=work_directory, tools_directory=tools_directory, output_directory=output,
                      disk_budget_mib=disk_budget_mib, memory_budget_mib=memory_budget_mib, budget_reason=budget_reason)
    output.mkdir(parents=True)
    write_json(output / "environment.json", observed)
    policy = read_json(ROOT / "ci/dual-platform-policy.json")
    record = {"schema": "game.native-candidate/v1", "status": "blocked", "release_accepted": False,
              "requested_commit": expected_commit, "environment": observed["environment"], "engine": policy["engine"],
              "resource_reservation": observed.get("reservation"), "storage_locations": observed.get("storage_locations"),
              "memory_requirement": observed.get("memory_requirement"),
              "environment_evidence": {"path": "environment.json", "sha256": digest(output / "environment.json"),
                                       "bytes": (output / "environment.json").stat().st_size},
              "full_acceptance": full_acceptance(policy), "minimum_runtime": {"executed": False, "status": "not_run"},
              "started_at": datetime.now(timezone.utc).isoformat()}
    try:
        if observed["blockers"]:
            record["failure"] = {"category": observed["blockers"][0]["category"], "evidence": observed["blockers"], "alternative_environment_may_help": True}
            return record
        if git(ROOT, "rev-parse", "HEAD") != expected_commit:
            raise ValueError("Checkout differs from the expected commit")
        if policy.get("repository") != "Ullmann27/lumo-godot":
            raise ValueError("This adapter is restricted to the LUMO native repository")
        producer = load_existing_producer()
        source, inventory = producer.provenance.collect_source(ROOT, policy)
        record["source"] = source
        record["policy_sha256"] = producer.provenance.object_sha256(policy)
        write_json(output / "source-files.json", inventory)
        write_json(output / "build-dependencies.json", capture_dependencies(policy))
        record["build_dependencies_sha256"] = digest(output / "build-dependencies.json")
        manifest = {"checkout_root": str(ROOT), "product_commit": source["commit"], "product_tree": source["tree"], "engine": policy["engine"]}
        if work_directory is not None:
            manifest["candidate_work_root"] = str(work_directory)
        if tools_directory is not None:
            manifest["candidate_tools_root"] = str(tools_directory)
        result = producer.export_and_boot(manifest, output)
        unchanged, after = producer.provenance.collect_source(ROOT, policy)
        if unchanged != source or after != inventory:
            raise ValueError("Source changed during candidate production")
        record["finished_at"] = datetime.now(timezone.utc).isoformat()
        package_candidate(output, record, result)
        return record
    except Exception as error:
        logs = "\n".join(path.read_text(errors="replace") for path in sorted((output / "checks").rglob("*.log")))
        record["failure"] = classify_failure(str(error), logs)
        record["status"] = "failed_product" if record["failure"]["category"] == "product" else "blocked"
        return record
    finally:
        record.setdefault("finished_at", datetime.now(timezone.utc).isoformat())
        write_json(output / "candidate.json", record)


def add_location_arguments(parser: argparse.ArgumentParser) -> None:
    parser.add_argument("--work-directory", type=Path, help="New unused absolute directory for the fresh export worktree and profile")
    parser.add_argument("--tools-directory", type=Path, help="Absolute location of the policy-verified engine and Python tools")
    parser.add_argument("--disk-budget-mib", type=int, help="Explicit total additional disk reservation across tool/work/output roles")
    parser.add_argument("--memory-budget-mib", type=int, help="Explicit process memory reservation; additional RAM-backed disk growth is added separately")
    parser.add_argument("--budget-reason", help="Specific recorded reason required when choosing a non-default resource budget")


def location_options(args: argparse.Namespace) -> dict:
    return {key: getattr(args, key) for key in ("work_directory", "tools_directory", "disk_budget_mib", "memory_budget_mib", "budget_reason")}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    probe = sub.add_parser("doctor")
    probe.add_argument("--output", type=Path)
    probe.add_argument("--candidate-output-directory", type=Path)
    add_location_arguments(probe)
    candidate = sub.add_parser("pck")
    candidate.add_argument("--commit", required=True)
    candidate.add_argument("--output", type=Path, required=True)
    add_location_arguments(candidate)
    args = parser.parse_args()
    if args.command == "doctor":
        result = doctor(output_directory=args.candidate_output_directory, **location_options(args))
        if args.output:
            if args.output.exists():
                raise ValueError("Refusing an existing environment observation")
            write_json(args.output, result)
        print(json.dumps(result, indent=2))
        return 0 if result["resource_preflight_passed"] else 2
    result = build_pck(args.commit, args.output, **location_options(args))
    print(json.dumps({key: result.get(key) for key in ("schema", "status", "source", "artifact", "failure", "release_accepted")}, indent=2))
    return 0 if result["status"] == "candidate_available" else 2


if __name__ == "__main__":
    raise SystemExit(main())
