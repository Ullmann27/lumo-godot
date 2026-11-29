"""Combine a hash-bound measured original specification with fresh driver skin.

The existing original-operand measurement remains historical source evidence.
This operation measures the current corrected skin on all three mechanical
platforms, retains every original keep-out volume and adds the current one.
It does not certify any generated hull or replace final engine clearance.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path, PurePosixPath
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_driver_clearance_spec as operands


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build(base_path, expected_sha, current_capture, root):
    if len(expected_sha) != 64 or digest(base_path) != expected_sha:
        raise ValueError("The original measured specification is not the explicitly selected source")
    original = json.loads(base_path.read_text())
    if original.get("revision") != "driver_passage_r02" or "current_body_provenance" in original:
        raise ValueError("Expected the independent original r02 operand specification")
    platforms = {"comet", "glider", "turbo"}
    if set(original["platform_volumes"]) != platforms or len(original["designs"]) != 24 \
            or set(original["platform_of"]) != set(original["designs"]):
        raise ValueError("The original mechanical platform catalogue is incomplete")
    if set(original["platform_of"].values()) != platforms:
        raise ValueError("The original mechanical platform mapping changed")
    for resource, expected in original["asset_sha256"].items():
        if not resource.startswith("res://assets/"):
            raise ValueError("The original capture references an unsupported source")
        relative = PurePosixPath(resource.removeprefix("res://"))
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError("The original source path escaped its project")
        path = root / relative
        if not path.is_file() or digest(path) != expected:
            raise ValueError("Original measured asset bytes changed: " + resource)
    current, provenance = operands.current_pose_operands(current_capture, root)
    result = copy.deepcopy(original)
    result["platform_volumes"] = {}
    for platform in sorted(platforms):
        previous = original["platform_volumes"][platform]
        actual = current[platform]
        if len(previous) != len(actual):
            raise ValueError("Current and original body-region counts differ")
        result["platform_volumes"][platform] = [
            operands.operand_union_envelope(old, new) for old, new in zip(previous, actual)
        ]
    result["revision"] = "driver_passage_r03_current_controls"
    result["body_operand_source"] = "historical_original_and_current_corrected_engine_skin"
    result["current_body_provenance"] = provenance
    result["original_measured_spec_sha256"] = expected_sha
    result["original_operand_generator_sha256"] = original["generator_sha256"]
    result["generator_sha256"] = digest(Path(__file__).resolve())
    result["current_operand_module_sha256"] = digest(Path(operands.__file__).resolve())
    result["method"] = (
        "The exact previously measured r02 original operand bounds are retained as historical source data. "
        "They are unioned with nine freshly captured corrected visible-skin poses on each original mechanical "
        "platform, including the real heel surface, hand controls and attachment faces. Each hull keeps its "
        "own original transform and material geometry. No Comet-only seated pose is copied to Glider or Turbo."
    )
    result["limits"] = (
        "This is current acquisition and deterministic authoring input, not hull acceptance. The historical "
        "base was verified by digest and all of its original asset hashes, not remeasured in this operation. "
        "Every newly generated design must independently pass exported and imported closed-surface checks, "
        "current body/tail and seat/pedal contact, all three explicit LODs, images and race integration. "
        "Continuous animation, equipped parts and target-device measurement remain separate."
    )
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-spec", type=Path, required=True)
    parser.add_argument("--expected-base-sha256", required=True)
    parser.add_argument("--current-capture", type=Path, required=True)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    result = build(args.base_spec, args.expected_base_sha256, args.current_capture, args.source_root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print("[DriverCurrentOperands] MEASURED_ORIGINAL_AND_CURRENT_UNION",
          len(result["designs"]), "designs", flush=True)
