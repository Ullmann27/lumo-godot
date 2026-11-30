#!/usr/bin/env python3
"""Gate native publication on original two-provider proof and the actual PCK/APK."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

import verify_dual_platform_provenance as gate


def extract_proof(archive: Path, member: str, destination: Path) -> Path:
    """Extract only declared evidence, refusing traversal, links and duplicates."""
    destination.mkdir(parents=True, exist_ok=False)
    with zipfile.ZipFile(archive) as source:
        names = source.namelist()
        gate.require(len(names) == len(set(names)) and member in names, "Invalid original proof archive")
        gate.require(source.getinfo(member).file_size <= 16_000_000, "Provenance record is unexpectedly large")
        record_bytes = source.read(member)
        record = json.loads(record_bytes)
        prefix = PurePosixPath(member).parent
        references = [record["source_manifest"]] + [entry["evidence"] for entry in record["validation"]["checks"]] + [entry["path"] for entry in record["artifacts"]]
        if record.get("environment", {}).get("dependency_manifest"):
            references.append(record["environment"]["dependency_manifest"])
        output_record = destination / "provenance.json"
        output_record.write_bytes(record_bytes)
        total = 0
        for relative in sorted(set(references)):
            path = PurePosixPath(relative)
            gate.require(not path.is_absolute() and ".." not in path.parts and "\\" not in relative and relative != "provenance.json",
                         "Unsafe original proof member")
            info = source.getinfo((prefix / path).as_posix())
            gate.require((info.external_attr >> 16) & 0o170000 != 0o120000, "Symlink proof member is forbidden")
            total += info.file_size
            gate.require(total <= 4_000_000_000, "Required proof exceeds the reviewed extraction limit")
            output = destination / path
            output.parent.mkdir(parents=True, exist_ok=True)
            with source.open(info) as incoming, output.open("xb") as outgoing:
                shutil.copyfileobj(incoming, outgoing, 1024 * 1024)
    return output_record


def download_original_proofs(policy: dict, github_run: str, gitlab_pipeline: str, gitlab_project: str,
                             directory: Path) -> tuple[Path, Path]:
    for value in (github_run, gitlab_pipeline, gitlab_project):
        gate.require(value.isdigit(), "Both actual completed acceptance run IDs and the GitLab project ID are required")
    allowed = {str(project["id"]) for project in policy["gitlab_projects"]}
    gate.require(gitlab_project in allowed, "Unknown independent GitLab project")
    artifacts = []
    for page in range(1, 101):
        batch = gate.api_get(f"https://api.github.com/repos/{policy['repository']}/actions/runs/{github_run}/artifacts?per_page=100&page={page}", "github").get("artifacts", [])
        artifacts.extend(batch)
        if len(batch) < 100:
            break
    else:
        raise gate.GateError("GitHub artifact pagination did not terminate")
    matches = [item for item in artifacts if item.get("name") == policy.get("github_proof_artifact", "dual-platform-proof") and item.get("expired") is False]
    gate.require(len(matches) == 1, "The GitHub acceptance proof is missing or ambiguous")
    artifact = matches[0]
    digest = str(artifact.get("digest", ""))
    gate.require(digest.startswith("sha256:") and gate.HEX64.fullmatch(digest[7:]) is not None, "GitHub proof archive digest is absent")
    github_zip = directory / "github-original.zip"
    gate.download_archive(f"https://api.github.com/repos/{policy['repository']}/actions/artifacts/{artifact['id']}/zip", "github", github_zip)
    gate.require(gate.file_sha256(github_zip) == digest[7:], "Downloaded GitHub original digest differs")
    jobs = []
    for page in range(1, 101):
        batch = gate.api_get(f"https://gitlab.com/api/v4/projects/{gitlab_project}/pipelines/{gitlab_pipeline}/jobs?include_retried=false&per_page=100&page={page}", "gitlab")
        gate.require(isinstance(batch, list), "Invalid GitLab jobs response")
        jobs.extend(batch)
        if len(batch) < 100:
            break
    else:
        raise gate.GateError("GitLab job pagination did not terminate")
    matches = [job for job in jobs if job.get("name") == policy.get("gitlab_proof_job", "native:acceptance-proof")]
    gate.require(len(matches) == 1 and matches[0].get("status") == "success", "The independent GitLab proof job is absent or unsuccessful")
    gitlab_zip = directory / "gitlab-original.zip"
    gate.download_archive(f"https://gitlab.com/api/v4/projects/{gitlab_project}/jobs/{matches[0]['id']}/artifacts", "gitlab", gitlab_zip)
    return (extract_proof(github_zip, policy.get("github_proof_record", "provenance.json"), directory / "github"),
            extract_proof(gitlab_zip, policy.get("gitlab_proof_record", "dual-proof/provenance.json"), directory / "gitlab"))


def verify_release_payload(acceptance: dict, source_commit: str, pck: Path, apk: Path,
                           certificate_sha256: str, signature_verifier=gate.verify_apk_signature) -> dict:
    gate.require(acceptance.get("status") == "passed" and acceptance.get("provider_status_verified") is True,
                 "There is no completed independently verified native acceptance")
    gate.require(acceptance.get("source", {}).get("commit") == source_commit, "Native acceptance uses an old source pin")
    digest = gate.file_sha256(pck)
    accepted = acceptance.get("artifacts", []) + acceptance.get("github_artifacts", [])
    gate.require(any(item.get("kind") == "pck" and item.get("sha256") == digest and item.get("bytes") == pck.stat().st_size
                     and item.get("source_commit") == source_commit for item in accepted), "The PCK being published was not one of the actually tested artifacts")
    with zipfile.ZipFile(apk) as package:
        names = package.namelist()
        gate.require(len(names) == len(set(names)) and "assets/lumo3d.pck" in names, "Actual APK does not contain exactly the expected native PCK")
        with package.open("assets/lumo3d.pck") as embedded:
            actual = hashlib.file_digest(embedded, "sha256").hexdigest()
        gate.require(actual == digest, "Actual APK embeds a different PCK")
    gate.require(gate.HEX64.fullmatch(certificate_sha256) is not None, "The established signing certificate is missing")
    gate.require(signature_verifier(apk, certificate_sha256) == certificate_sha256, "Actual APK signing identity differs")
    return {"schema": "game.native-release-payload/v1", "source_commit": source_commit,
            "pck_sha256": digest, "apk_sha256": gate.file_sha256(apk), "apk_bytes": apk.stat().st_size,
            "signing_certificate_sha256": certificate_sha256, "status": "passed"}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--policy", type=Path, default=Path("ci/dual-platform-policy.json"))
    parser.add_argument("--github-run", required=True)
    parser.add_argument("--gitlab-pipeline", required=True)
    parser.add_argument("--gitlab-project", required=True)
    parser.add_argument("--pck", type=Path, required=True)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--certificate-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        policy = gate.read_json(args.policy)
        gate.validate_policy(policy)
        gate.require(args.certificate_sha256.lower() == policy.get("standalone_signing_certificate_sha256"), "Requested APK signer differs from the original policy-pinned standalone identity")
        gate.require(policy.get("standalone_apk_member") == "assets/lumo3d.pck", "This guard only releases the standalone native APK; host APKs use the host policy")
        source_commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
        with tempfile.TemporaryDirectory(prefix="lumo-release-proof-") as temporary:
            root = Path(temporary)
            github_path, gitlab_path = download_original_proofs(policy, args.github_run, args.gitlab_pipeline, args.gitlab_project, root)
            acceptance_path = root / "acceptance.json"
            gate.require(gate.main(["verify", "--policy", str(args.policy), "--github", str(github_path), "--gitlab", str(gitlab_path), "--output", str(acceptance_path)]) == 0,
                         "Complete dual-platform acceptance is not available")
            acceptance = gate.read_json(acceptance_path)
            payload = verify_release_payload(acceptance, source_commit, args.pck, args.apk, args.certificate_sha256.lower())
            acceptance["published_payload"] = payload
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(acceptance, indent=2) + "\n", encoding="utf-8")
        print("Native publication is bound to both completed runs and the actual signed APK/PCK.")
        return 0
    except (gate.GateError, OSError, subprocess.SubprocessError, json.JSONDecodeError, zipfile.BadZipFile, KeyError, TypeError) as error:
        print("NATIVE PUBLICATION BLOCKED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
