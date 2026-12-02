#!/usr/bin/env python3
"""Install only the already reviewed PCK engine and Python adapter dependency.

No system packages, renderer, Android SDK, paid service or imported assets are
installed here. Existing valid immutable tools may be reused; Godot imports may not.
"""
from __future__ import annotations
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile
from lumo_candidate import ROOT, add_location_arguments, digest, doctor, location_options, read_json


def install(*, output_directory: Path | None = None, **options) -> None:
    observed = doctor(output_directory=output_directory, **options)
    if observed["blockers"]:
        raise RuntimeError("Candidate resource preflight failed; run tools/cloud/lumo_candidate.py doctor for evidence")
    config = read_json(ROOT / "ci/cloud/native-candidate.json")
    policy = read_json(ROOT / "ci/dual-platform-policy.json")
    if config["repository"] != policy["repository"] or policy["repository"] != "Ullmann27/lumo-godot":
        raise ValueError("Only the reviewed LUMO repository is supported")
    tools = options.get("tools_directory") or ROOT / ".native-tools"
    binary = tools / "bin" / config["engine_binary"]
    if binary.exists() and (binary.is_symlink() or digest(binary) != policy["engine"]["binary_sha256"]):
        raise ValueError("Existing engine differs from the committed policy; it was not overwritten")
    if not binary.exists():
        cache = tools / "cache/cloud-native"
        cache.mkdir(parents=True, exist_ok=True)
        archive = cache / (config["engine_binary"] + ".zip")
        if archive.exists() and digest(archive) != config["engine_archive_sha256"]:
            raise ValueError("Existing archive differs from the reviewed checksum; it was not overwritten")
        if not archive.exists():
            url = config["engine_archive_url"]
            if not url.startswith("https://github.com/godotengine/godot/releases/download/"):
                raise ValueError("Engine download is not the reviewed official release origin")
            temporary = None
            try:
                with tempfile.NamedTemporaryFile(dir=cache, suffix=".download", delete=False) as target:
                    temporary = Path(target.name)
                    with urllib.request.urlopen(url, timeout=60) as source:
                        copied = 0
                        while chunk := source.read(1024 * 1024):
                            copied += len(chunk)
                            if copied > 256 * 1024 * 1024:
                                raise ValueError("Engine archive exceeds the bounded download size")
                            target.write(chunk)
                if digest(temporary) != config["engine_archive_sha256"]:
                    raise ValueError("Downloaded engine archive checksum mismatch")
                temporary.replace(archive)
            finally:
                if temporary is not None and temporary.exists():
                    temporary.unlink()
        with zipfile.ZipFile(archive) as bundle:
            if bundle.namelist() != [config["engine_binary"]]:
                raise ValueError("Unexpected members in the pinned engine archive")
            binary.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(config["engine_binary"]) as source, binary.open("xb") as target:
                shutil.copyfileobj(source, target)
        binary.chmod(0o755)
    if digest(binary) != policy["engine"]["binary_sha256"]:
        raise ValueError("Extracted engine binary checksum mismatch")
    if subprocess.check_output([str(binary), "--version"], text=True).strip() != policy["engine"]["version"]:
        raise ValueError("Engine version does not match the committed policy")
    python = tools / "python/bin/python"
    if not python.exists():
        subprocess.run(["python3", "-m", "venv", str(tools / "python")], check=True)
    subprocess.run([str(python), "-m", "pip", "install", "--disable-pip-version-check", *config["python_packages"]], check=True)
    print("[LumoCandidateTools] PASS reviewed engine archive, binary, version and Python packages; no imported cache")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    add_location_arguments(parser)
    parser.add_argument("--candidate-output-directory", type=Path)
    arguments = parser.parse_args()
    install(output_directory=arguments.candidate_output_directory, **location_options(arguments))
