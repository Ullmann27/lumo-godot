#!/usr/bin/env python3
"""Fetch the already-successful canonical source into a new GitLab directory."""
from __future__ import annotations
import base64
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.request


def main() -> None:
    if os.environ.get("GITLAB_CI") != "true" or os.environ.get("CI_PROJECT_ID") not in {"88341388", "89650561"}:
        raise SystemExit("Configured independent GitLab project required")
    commit = os.environ.get("LUMO_PRODUCT_COMMIT", "")
    run = os.environ.get("LUMO_GITHUB_ACCEPTANCE_RUN", "")
    if not re.fullmatch(r"[0-9a-f]{40}", commit) or not run.isdigit():
        raise SystemExit("Exact canonical product commit and completed GitHub run required")
    repository = "Ullmann27/lumo-godot"
    token = os.environ.get("LUMO_GITHUB_READ_TOKEN") or os.environ.get("GITHUB_TOKEN")
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "lumo-independent-native-ci"}
    if token: headers["Authorization"] = "Bearer " + token
    with urllib.request.urlopen(urllib.request.Request(f"https://api.github.com/repos/{repository}/actions/runs/{run}", headers=headers), timeout=60) as response:
        first = json.load(response)
    if first.get("head_sha") != commit or first.get("status") != "completed" or first.get("conclusion") != "success" or first.get("path", "").split("@", 1)[0] != ".github/workflows/dual-platform-acceptance.yml":
        raise SystemExit("Complete first GitHub acceptance has not succeeded on this exact commit")
    destination = Path("/tmp/lumo-canonical")
    if destination.exists(): raise SystemExit("Refusing an existing independent source checkout")
    askpass = Path("/tmp/lumo-github-askpass")
    askpass.write_text("#!/usr/bin/env bash\ncase \"$1\" in\n  *Username*) printf '%s' x-access-token;;\n  *Password*) printf '%s' \"${LUMO_GITHUB_READ_TOKEN:-${GITHUB_TOKEN:-}}\";;\n  *) exit 1;;\nesac\n")
    askpass.chmod(0o700)
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_ASKPASS=str(askpass))
    if token:
        encoded = base64.b64encode(("x-access-token:" + token).encode()).decode()
        env.update(GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="http.https://github.com/.extraheader", GIT_CONFIG_VALUE_0="AUTHORIZATION: basic " + encoded)
    subprocess.run(["git", "clone", "--filter=blob:none", "--no-checkout", f"https://github.com/{repository}.git", str(destination)], env=env, check=True)
    subprocess.run(["git", "-C", str(destination), "fetch", "--no-tags", "origin", commit], env=env, check=True)
    subprocess.run(["git", "-C", str(destination), "checkout", "--detach", commit], env=env, check=True)
    subprocess.run(["git", "-C", str(destination), "lfs", "pull"], env=env, check=True)
    actual = subprocess.check_output(["git", "-C", str(destination), "rev-parse", "HEAD"], text=True).strip()
    if actual != commit or (destination / ".godot").exists(): raise SystemExit("Fresh canonical source identity failed")
    print(json.dumps({"source_commit": actual, "execution_commit": os.environ["CI_COMMIT_SHA"], "first_github_run": run, "source_transport": "fresh-canonical-checkout", "repository_mirror_claim": False}))


if __name__ == "__main__":
    main()
