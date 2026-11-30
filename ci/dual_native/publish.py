#!/usr/bin/env python3
"""Create an Android-host PCK handoff from two completed original CI runs."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import shutil
import sys
import tempfile
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import require_native_release as release
import verify_dual_platform_provenance as gate


def publish(policy_path: Path, github_run: str, gitlab_pipeline: str, gitlab_project: str, output: Path) -> dict:
    gate.require(not output.exists(), "Refusing an existing handoff directory")
    policy = gate.read_json(policy_path)
    source, _ = gate.collect_source(ROOT, policy)
    with tempfile.TemporaryDirectory(prefix="lumo-final-native-proof-") as temporary:
        proof = Path(temporary)
        github, gitlab = release.download_original_proofs(policy, github_run, gitlab_pipeline, gitlab_project, proof)
        accepted_path = proof / "acceptance.json"
        code = gate.main(["verify", "--policy", str(policy_path), "--github", str(github), "--gitlab", str(gitlab), "--output", str(accepted_path)])
        gate.require(code == 0, "Both full original provider acceptances are required")
        accepted = gate.read_json(accepted_path)
        gate.require(accepted.get("source") == source, "Publication checkout differs from accepted source, resources or dependencies")
        first = gate.read_json(github)
        packs = [artifact for artifact in first["artifacts"] if artifact["kind"] == "pck"]
        gate.require(len(packs) == 1, "Exactly one tested native PCK is required")
        artifact = packs[0]
        pack = gate.contained_file(github.parent, artifact["path"])
        gate.require(gate.file_sha256(pack) == artifact["sha256"], "Tested PCK changed before handoff")
        output.mkdir(parents=True)
        shutil.copyfile(pack, output / "lumo_game.pck")
        shutil.copyfile(accepted_path, output / "DUAL_PLATFORM_ACCEPTANCE.json")
        shutil.copyfile(policy_path, output / "native-dual-platform-policy.json")
        handoff = {"schema": "game.native-handoff/v1", "source_commit": source["commit"], "github_run_id": str(github_run), "gitlab_project_id": str(gitlab_project), "gitlab_pipeline_id": str(gitlab_pipeline), "pck_sha256": artifact["sha256"]}
        sidecar = {"revision": source["commit"], "tree": source["tree"], "engine": "4.6.3", "engine_version_full": policy["engine"]["version"], "engine_binary_sha256": policy["engine"]["binary_sha256"], "pck_sha256": artifact["sha256"], "bytes": artifact["bytes"], "github_acceptance_run": github_run, "gitlab_acceptance_pipeline": gitlab_pipeline, "acceptance_status": "complete-dual-platform-native-acceptance"}
        (output / "godot-acceptance.json").write_text(json.dumps(handoff, indent=2) + "\n")
        (output / "lumo_game_source.json").write_text(json.dumps(sidecar, indent=2) + "\n")
        (output / "README.txt").write_text("Verified native Godot handoff; no APK or device-performance release.\nEmbed lumo_game.pck and lumo_game_source.json as the two exact host APK assets.\nReview godot-acceptance.json and native-dual-platform-policy.json in the host integration commit.\nThe host rechecks both completed runs and verifies its actual APK, original signer and pack bytes.\n")
        (output / "SHA256SUMS").write_text("".join(f"{gate.file_sha256(path)}  {path.name}\n" for path in sorted(output.iterdir())))
        return handoff


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--policy", type=Path, default=ROOT / "ci/dual-platform-policy.json")
    parser.add_argument("--github-run", required=True)
    parser.add_argument("--gitlab-pipeline", required=True)
    parser.add_argument("--gitlab-project", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        print(json.dumps(publish(args.policy, args.github_run, args.gitlab_pipeline, args.gitlab_project, args.output.resolve()), sort_keys=True))
        return 0
    except Exception as error:
        print("NATIVE HANDOFF BLOCKED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
