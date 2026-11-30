#!/usr/bin/env python3
"""Audit or add LUMO's repository rules without replacing existing protections.

The default operation is read-only. --apply uses an already authorized
LUMO_GITHUB_ADMIN_TOKEN from the environment; the token is never serialized.
An existing same-name ruleset with different settings is a conflict, not an
invitation to overwrite it. This program does not create tokens or change plans.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import urllib.error
import urllib.request

REPOSITORY = "Ullmann27/lumo-godot"
FIELDS = ("name", "target", "enforcement", "bypass_actors", "conditions", "rules")


class RuleError(ValueError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise RuleError(message)


def validated(path: Path) -> dict:
    data = json.loads(path.read_text())
    require(data.get("schema") == "lumo.repository-rules/v1", "Unknown policy schema")
    require(data.get("repository") == REPOSITORY, "Only this LUMO native repository is authorized")
    items = data.get("rulesets", [])
    require(len(items) == 2, "Both main acceptance and integration history rules are required")
    for item in items:
        require(set(item) == set(FIELDS), "Unexpected rule fields")
        require(item["target"] == "branch" and item["enforcement"] == "active", "Inactive protection")
        require(item["bypass_actors"] == [], "Bypass actors are not authorized by this policy")
        require(item["conditions"]["ref_name"]["exclude"] == [], "Unexpected protection exclusions")
        rules = {rule["type"]: rule for rule in item["rules"]}
        require(len(rules) == len(item["rules"]), "Duplicate rules")
        require({"deletion", "non_fast_forward"} <= rules.keys(), "History protection is incomplete")
    main, integration = items
    require(main["name"] == "LUMO native main acceptance", "Unexpected main rule name")
    require(main["conditions"]["ref_name"]["include"] == ["refs/heads/main"], "Unexpected main target")
    main_rules = {rule["type"]: rule for rule in main["rules"]}
    require(set(main_rules) == {"deletion", "non_fast_forward", "pull_request", "required_status_checks"},
            "Main requires pull requests and actual acceptance checks")
    required = main_rules["required_status_checks"]["parameters"]
    require(required["strict_required_status_checks_policy"] is True and
            required["do_not_enforce_on_create"] is False, "Loose required-check policy")
    require(required["required_status_checks"] == [{"context": "contract"}, {"context": "acceptance-gate"}],
            "Candidate or skippable jobs cannot replace the acceptance gate")
    require(main_rules["pull_request"]["parameters"]["required_review_thread_resolution"] is True,
            "Review threads must be resolved")
    require(integration["name"] == "LUMO native integration history" and
            integration["conditions"]["ref_name"]["include"] == ["refs/heads/integration/lumo-*"],
            "Unexpected integration target")
    require({rule["type"] for rule in integration["rules"]} == {"deletion", "non_fast_forward"},
            "Unexpected integration mutation policy")
    return data


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class GitHub:
    def __init__(self, token: str):
        self.token = token
        self.opener = urllib.request.build_opener(NoRedirect())

    def request(self, suffix: str, payload: dict | None = None):
        require(suffix.startswith("rulesets") and ".." not in suffix, "Unexpected API path")
        headers = {"Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28",
                   "User-Agent": "lumo-repository-rules/1"}
        if self.token:
            headers["Authorization"] = "Bearer " + self.token
        raw = None if payload is None else json.dumps(payload).encode()
        if raw is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(f"https://api.github.com/repos/{REPOSITORY}/{suffix}",
                                         data=raw, headers=headers, method="GET" if raw is None else "POST")
        try:
            with self.opener.open(request, timeout=30) as response:
                body = response.read(2_000_001)
                require(len(body) <= 2_000_000, "Unexpected response size")
                return json.loads(body)
        except urllib.error.HTTPError as error:
            classification = "authentication_or_permission" if error.code in (401, 403) else "provider_api"
            raise RuleError(f"{classification}: GitHub HTTP {error.code}") from None
        except (OSError, urllib.error.URLError) as error:
            raise RuleError("network: GitHub rules API unavailable (" + type(error).__name__ + ")") from None


def equivalent(observed: dict, expected: dict) -> bool:
    # Missing bypass/conditions/rules data cannot establish protection.
    if any(field not in observed for field in FIELDS):
        return False
    for field in FIELDS:
        if field == "rules":
            left = sorted(observed[field], key=lambda row: row["type"])
            right = sorted(expected[field], key=lambda row: row["type"])
            if left != right:
                return False
        elif observed[field] != expected[field]:
            return False
    return True


def reconcile(api: GitHub, policy: dict, apply: bool) -> dict:
    existing = []
    for page in range(1, 101):
        rows = api.request(f"rulesets?includes_parents=true&per_page=100&page={page}")
        require(isinstance(rows, list), "Ruleset collection is not a list")
        existing.extend(rows)
        if len(rows) < 100:
            break
    else:
        raise RuleError("Ruleset pagination limit reached")
    planned = []
    for desired in policy["rulesets"]:
        found = [item for item in existing if item.get("name") == desired["name"]]
        require(len(found) <= 1, "Ambiguous same-name rulesets; no changes made")
        if found:
            current = api.request("rulesets/" + str(int(found[0]["id"])))
            require(equivalent(current, desired), "Existing same-name protection differs; no overwrite allowed")
            planned.append((desired, current))
        else:
            planned.append((desired, None))
    records = []
    for desired, current in planned:
        created = False
        if current is None and apply:
            created_reply = api.request("rulesets", desired)
            current = api.request("rulesets/" + str(int(created_reply["id"])))
            require(equivalent(current, desired), "Created ruleset did not read back exactly; inspect provider state")
            created = True
        records.append({"name": desired["name"], "id": current.get("id") if current else None,
                        "verified": current is not None, "created": created})
    return {"schema": "lumo.repository-rules-result/v1", "repository": REPOSITORY,
            "operation": "apply" if apply else "audit", "rulesets": records,
            "all_configured": all(item["verified"] for item in records),
            "unrelated_rulesets_preserved": True, "release_accepted": False}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--policy", type=Path, default=Path("ci/github-repository-rules.json"))
    parser.add_argument("--validate-only", action="store_true")
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    try:
        require(not (args.validate_only and args.apply), "Choose validation or application")
        policy = validated(args.policy)
        if args.validate_only:
            result = {"configuration_valid": True, "provider_checked": False, "applied": False}
        else:
            token = os.environ.get("LUMO_GITHUB_ADMIN_TOKEN", "")
            require(not args.apply or bool(token), "authentication_or_permission: LUMO_GITHUB_ADMIN_TOKEN is absent")
            result = reconcile(GitHub(token), policy, args.apply)
        if args.report:
            with args.report.open("x") as stream:
                stream.write(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, sort_keys=True))
        return 0 if args.validate_only or result["all_configured"] else 2
    except (RuleError, KeyError, TypeError, json.JSONDecodeError) as error:
        print(json.dumps({"status": "BLOCKED", "detail": str(error), "release_accepted": False}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
