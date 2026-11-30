import copy
import json
from pathlib import Path
import tempfile
import unittest

import repository_rules as rules

POLICY = Path(__file__).resolve().parents[2] / "ci/github-repository-rules.json"


class MemoryAPI:
    def __init__(self, entries):
        self.entries = copy.deepcopy(entries)
        self.writes = []

    def request(self, suffix, payload=None):
        if payload is not None:
            self.writes.append(copy.deepcopy(payload))
            result = {**copy.deepcopy(payload), "id": len(self.entries) + 1}
            self.entries.append(result)
            return result
        if suffix.startswith("rulesets?"):
            return self.entries
        identifier = int(suffix.split("/")[-1])
        return next(item for item in self.entries if item["id"] == identifier)


class RepositoryRulesTests(unittest.TestCase):
    def setUp(self):
        self.policy = rules.validated(POLICY)

    def test_audit_does_not_claim_missing_protection(self):
        api = MemoryAPI([])
        result = rules.reconcile(api, self.policy, False)
        self.assertFalse(result["all_configured"])
        self.assertEqual(api.writes, [])

    def test_apply_adds_only_our_two_and_preserves_other_rules(self):
        unrelated = {"id": 1, "name": "Existing stronger restriction"}
        api = MemoryAPI([unrelated])
        result = rules.reconcile(api, self.policy, True)
        self.assertTrue(result["all_configured"])
        self.assertEqual(api.entries[0], unrelated)
        self.assertEqual(len(api.writes), 2)
        rules.reconcile(api, self.policy, True)
        self.assertEqual(len(api.writes), 2)

    def test_conflict_aborts_before_any_write(self):
        conflict = {**copy.deepcopy(self.policy["rulesets"][1]), "id": 22, "enforcement": "disabled"}
        api = MemoryAPI([conflict])
        with self.assertRaises(rules.RuleError):
            rules.reconcile(api, self.policy, True)
        self.assertEqual(api.writes, [])

    def test_missing_bypass_data_is_not_verified(self):
        observed = copy.deepcopy(self.policy["rulesets"][0])
        del observed["bypass_actors"]
        self.assertFalse(rules.equivalent(observed, self.policy["rulesets"][0]))

    def test_duplicate_name_is_not_overwritten(self):
        one = {**self.policy["rulesets"][0], "id": 1}
        api = MemoryAPI([one, {**one, "id": 2}])
        with self.assertRaises(rules.RuleError):
            rules.reconcile(api, self.policy, True)
        self.assertEqual(api.writes, [])

    def test_candidate_gate_and_other_project_rejected(self):
        for alteration in ("repository", "candidate", "bypass", "force"):
            policy = copy.deepcopy(self.policy)
            if alteration == "repository":
                policy["repository"] = "Ullmann27/other-project"
            elif alteration == "candidate":
                policy["rulesets"][0]["rules"][-1]["parameters"]["required_status_checks"][-1]["context"] = "candidate"
            elif alteration == "bypass":
                policy["rulesets"][0]["bypass_actors"] = [{"actor_type": "RepositoryRole", "actor_id": 5}]
            else:
                policy["rulesets"][1]["rules"] = [{"type": "deletion"}]
            with self.subTest(alteration=alteration), tempfile.TemporaryDirectory() as directory:
                path = Path(directory) / "policy.json"
                path.write_text(json.dumps(policy))
                with self.assertRaises(rules.RuleError):
                    rules.validated(path)


if __name__ == "__main__":
    unittest.main()
