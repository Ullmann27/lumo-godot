"""Negative handoff checks against one actual completed fleet-platform artifact.

The real candidate is read only. A temporary byte-corrupted copy is selected
only inside one mocked file-resolution call; no artifact bytes are modified.
"""
from __future__ import annotations
import argparse
import copy
from pathlib import Path
import shutil
import tempfile
from unittest.mock import patch

import assemble_driver_fleet as assembly


def rejected(operation, expected):
    try:
        operation()
    except ValueError as error:
        if expected not in str(error):
            raise AssertionError("The handoff failed for a different reason: " + str(error)) from error
    else:
        raise AssertionError("The invalid artifact handoff was accepted")


def run(folder):
    original = assembly.validate_group(folder)
    relative = min(
        (path for path in original["installed"] if path.endswith(".glb")),
        key=lambda path: (original["candidate"] / path).stat().st_size)
    real = original["candidate"] / relative
    original_digest = assembly.digest(real)
    with tempfile.TemporaryDirectory(prefix="lumo-fleet-handoff-") as temporary:
        temporary = Path(temporary)
        corrupted = temporary / "modified.glb"
        shutil.copyfile(real, corrupted)
        with corrupted.open("r+b") as stream:
            first = stream.read(1)
            if not first:
                raise AssertionError("The actual candidate GLB is empty")
            stream.seek(0)
            stream.write(bytes([first[0] ^ 1]))
        select = assembly.selected_path

        def select_changed(root, name):
            return corrupted if root == original["candidate"] and name == relative else select(root, name)

        with patch.object(assembly, "selected_path", side_effect=select_changed):
            rejected(lambda: assembly.validate_group(folder),
                     "Generated candidate changed after its recorded engine review")

        original_read = assembly.read
        visual_path = folder / "current_engine_views/visual_index.json"

        def read_incomplete(path):
            value = original_read(path)
            if Path(path) == visual_path:
                value = copy.deepcopy(value)
                value["samples"].pop()
            return value

        with patch.object(assembly, "read", side_effect=read_incomplete):
            rejected(lambda: assembly.validate_group(folder), "Incomplete actual review image matrix")

        rejected(lambda: assembly.assemble([folder, folder, folder], temporary / "invalid-output"),
                 "Exactly three distinct platform result folders are required")
    if assembly.digest(real) != original_digest:
        raise AssertionError("The real candidate was changed by a handoff test")
    print("[DriverFleetHandoff] PASS 4", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--group", type=Path, required=True,
                        help="One completed actual 11/7/6-design driver-authoring result")
    arguments = parser.parse_args()
    run(arguments.group)
