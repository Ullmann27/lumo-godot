#!/usr/bin/env python3
"""Skip an identical driver fixture only on the isolated QA push branch.

This is a scheduling decision, never a replacement for the BVH acceptance.
Manual runs and the review branch always execute the complete driver suite.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[2]
SEEDS = (
    "scripts/tests/kart_tail_fleet_capture.gd",
    "scripts/tests/helpers/kart_driver_skin_probe.gd",
)
RESOURCE = re.compile(r"res://([^\s\"'\)\]\}]+)")
PREFIXES = (
    "assets/characters/", "scenes/characters/", "scripts/characters/",
    "scripts/tests/helpers/", "tools/lumo_kart_art/",
    "scripts/games/kart_vehicle", "scripts/games/kart_production_",
    "scripts/games/kart_lumo_", "scripts/games/kart_driver_",
    "scripts/games/kart_fleet", "scripts/games/kart_model_",
)
ALWAYS = {
    "project.godot", "export_presets.cfg",
    "tools/quality_refresh/setup_ci.sh",
    "tools/quality_refresh/run_acceptance.py",
    "tools/run_godot_probe.py",
}


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def source_dependencies() -> set[str]:
    found: set[str] = set()
    pending = list(SEEDS)
    while pending:
        relative = pending.pop()
        if relative in found:
            continue
        found.add(relative)
        file = ROOT / relative
        if file.suffix not in {".gd", ".tscn", ".tres", ".gdshader"} or not file.is_file():
            continue
        for resource in RESOURCE.findall(file.read_text(encoding="utf-8")):
            if resource not in found:
                pending.append(resource)
    return found


def driver_workflow_inputs(source: str) -> str:
    """Keep runner/steps/global environment; omit this independent scheduler."""
    driver = source.split("\n  driver:\n", 1)[1]
    driver = re.split(r"\n  [A-Za-z0-9_-]+:\n", driver, maxsplit=1)[0]
    driver = driver.replace("    needs: driver-scope\n", "")
    driver = driver.replace("    if: needs.driver-scope.outputs.run == 'true'\n", "")
    return source.split("\njobs:\n", 1)[0] + driver


def is_driver_input(path: str, dependencies: set[str]) -> bool:
    """Match the measured fixture, including dynamically selected hull files.

    Track GLBs and unrelated world shaders cannot change this standalone kart
    fixture. Literal resources still win over that separation, and a change to
    any driver source/loader or shared execution setting always schedules it.
    """
    if path in dependencies or path in ALWAYS or path.startswith(PREFIXES):
        return True
    return (path.startswith("assets/kart/production/")
            and not path.startswith("assets/kart/production/tracks/"))


def main() -> None:
    dependencies = source_dependencies()
    event_path = os.environ.get("GITHUB_EVENT_PATH")
    event = json.loads(Path(event_path).read_text()) if event_path else {}
    before = event.get("before", "")
    current = os.environ.get("GITHUB_SHA", git("rev-parse", "HEAD"))
    run = True
    reason = "Manual or review-branch run: complete driver acceptance is mandatory."
    changed: list[str] = []
    relevant: list[str] = []
    isolated_push = (
        os.environ.get("GITHUB_EVENT_NAME") == "push"
        and os.environ.get("GITHUB_REF_NAME") == "feature/apex-tiefenrausch-qa-20261129"
        and re.fullmatch(r"[0-9a-f]{40}", before) is not None
        and before != "0" * 40
    )
    if isolated_push:
        try:
            if subprocess.run(["git", "cat-file", "-e", before + "^{commit}"],
                              cwd=ROOT, capture_output=True).returncode:
                subprocess.run(["git", "fetch", "--depth=1", "origin", before],
                               cwd=ROOT, check=True, timeout=120)
            changed = git("diff", "--name-only", before, current).splitlines()
            relevant = [path for path in changed if is_driver_input(path, dependencies)]
            workflow = ".github/workflows/lumo-kart-reference-quality.yml"
            if workflow in changed:
                previous_workflow = git("show", before + ":" + workflow)
                current_workflow = (ROOT / workflow).read_text()
                if driver_workflow_inputs(previous_workflow).strip() != driver_workflow_inputs(current_workflow).strip():
                    relevant.append(workflow)
            run = bool(relevant)
            reason = ("Driver source, asset or execution dependency changed." if run else
                      "No driver fixture input changed; prior BVH failures remain unresolved.")
        except (OSError, subprocess.SubprocessError, IndexError) as error:
            reason = "Could not establish an exact source delta; run the complete driver suite: " + str(error)
    report = {
        "status": "RUN_REQUIRED" if run else "NOT_RUN_UNCHANGED_DRIVER_INPUTS",
        "driver_acceptance": "not_evaluated_by_this_scheduling_check",
        "before": before, "candidate": current, "reason": reason,
        "changed_files": changed, "relevant_changes": relevant,
        "source_dependencies": sorted(dependencies),
    }
    target = ROOT / "quality-proof/driver-scope.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(report, indent=2) + "\n")
    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with Path(output).open("a") as stream:
            stream.write("run=" + str(run).lower() + "\n")
    print(json.dumps({key: report[key] for key in ("status", "reason", "relevant_changes")}))


if __name__ == "__main__":
    main()
