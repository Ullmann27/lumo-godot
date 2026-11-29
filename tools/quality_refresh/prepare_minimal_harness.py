#!/usr/bin/env python3
"""Prepare an isolated, dependency-scoped Godot project for a concrete test.

It preserves each existing res:// path and source byte. It follows literal
resource references without rewriting scripts and supplies no mock resources.
By default it omits application autoloads; --project-settings preserves the exact
application settings and real autoloads. The manifest makes either scope explicit.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil


REFERENCES = re.compile(r'["\']res://([^"\'\n]+)["\']')
PRELOADS = re.compile(r'preload\s*\(\s*["\']res://([^"\'\n]+)["\']\s*\)')
TEXT_TYPES = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".json"}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--entry", action="append", required=True)
    parser.add_argument("--asset-prefix", action="append", default=[])
    parser.add_argument("--asset", action="append", default=[])
    parser.add_argument("--project-settings", action="store_true",
                        help="Use the exact source project.godot, including real autoloads; no substitute singletons")
    args = parser.parse_args()
    root = args.root.resolve()
    output = args.output.resolve()
    if output == root or root in output.parents:
        parser.error("Harness must be outside the application checkout")
    if (output / "project.godot").exists():
        parser.error("Choose a fresh harness directory; existing evidence is preserved")
    output.mkdir(parents=True, exist_ok=True)
    pending = list(args.entry) + list(args.asset)
    project_text = (root / "project.godot").read_text() if args.project_settings else ""
    if project_text:
        pending.extend(re.findall(r'["\']\*?res://([^"\'\n]+)["\']', project_text))
    for prefix in args.asset_prefix:
        directory = (root / prefix).resolve()
        if root not in directory.parents or not directory.is_dir():
            raise ValueError("Invalid asset prefix: " + prefix)
        pending.extend(str(path.relative_to(root)) for path in directory.rglob("*") if path.is_file())
    visited: set[str] = set()
    files: list[dict] = []
    missing: list[str] = []
    while pending:
        relative = pending.pop()
        if relative in visited:
            continue
        visited.add(relative)
        source = (root / relative).resolve()
        if root not in source.parents or not source.is_file():
            # Directory constants and templated paths are recorded, never
            # invented. Concrete unavailable preload paths must fail in Godot.
            missing.append(relative)
            continue
        data = source.read_bytes()
        destination = output / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        if source.suffix in TEXT_TYPES:
            destination.symlink_to(source)
            text = data.decode("utf-8")
            if source.suffix in (".tscn", ".tres", ".gdshader", ".gdshaderinc"):
                pending.extend(REFERENCES.findall(text))
            elif source.suffix == ".gd":
                pending.extend(PRELOADS.findall(text))
                pending.extend(path for path in REFERENCES.findall(text) if path.endswith(".gd"))
        else:
            # Never share mutable importer configuration with the source tree.
            if source.suffix == ".import":
                shutil.copyfile(source, destination)
            else:
                destination.symlink_to(source)
        sidecar = root / (relative + ".import")
        if sidecar.is_file():
            pending.append(relative + ".import")
        files.append({"path": relative, "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)})
    if project_text:
        (output / "project.godot").write_text(project_text)
    else:
        (output / "project.godot").write_text(
            'config_version=5\n\n[application]\nconfig/name="LUMO isolated source test"\n'
            '\n[editor]\nimport/use_multiple_threads=false\n'
            '\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
        )
    manifest = {
        "scope": ("Dependency-scoped test project with exact application settings and real autoloads; no replaced game code"
                  if project_text else "Dependency-scoped test project; no application autoloads or replaced game code"),
        "source_project_settings_sha256": hashlib.sha256(project_text.encode()).hexdigest() if project_text else None,
        "source": str(root), "entries": args.entry, "files": sorted(files, key=lambda item: item["path"]),
        "unresolved_literals": sorted(missing),
    }
    (output / "harness-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps({"harness": str(output), "files": len(files), "unresolved_literals": len(missing)}))


if __name__ == "__main__":
    main()
