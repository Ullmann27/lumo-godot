from pathlib import Path
import subprocess
import tempfile
import unittest

import git_transport as transport


class RealGitTransportTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.source = self.root / "source"
        self.target = self.root / "target.git"
        self.git(None, "init", str(self.source))
        self.git(self.source, "config", "user.email", "test@invalid.example")
        self.git(self.source, "config", "user.name", "LUMO test fixture")
        self.git(self.source, "checkout", "-b", "main")
        (self.source / "project.godot").write_text("fixture=1\n")
        self.git(self.source, "add", "project.godot")
        self.git(self.source, "commit", "-m", "initial fixture")
        self.initial = self.git(self.source, "rev-parse", "HEAD")
        self.git(None, "clone", "--bare", str(self.source), str(self.target))
        self.branch = "integration/lumo-transport-fixture"
        self.ref = transport.branch_ref(self.branch)
        self.git(self.source, "checkout", "-b", self.branch)

    def tearDown(self):
        self.temporary.cleanup()

    def git(self, repo, *args):
        command = ["git"] + (["-C", str(repo)] if repo else []) + list(args)
        return subprocess.check_output(command, stderr=subprocess.DEVNULL, text=True).strip()

    def commit(self, content="fixture=2\n"):
        (self.source / "project.godot").write_text(content)
        self.git(self.source, "add", "project.godot")
        self.git(self.source, "commit", "-m", "source fixture change")
        return self.git(self.source, "rev-parse", "HEAD")

    def sync(self, sha, directory="backup"):
        return transport.synchronize(str(self.source), str(self.target), self.ref, sha, self.root / directory)

    def test_actual_new_branch_preserves_identity_and_main_with_bundle(self):
        sha = self.commit()
        result = self.sync(sha)
        self.assertEqual(self.git(self.target, "rev-parse", self.ref), sha)
        self.assertEqual(self.git(self.target, "rev-parse", "main"), self.initial)
        self.assertTrue(result["backup"]["self_contained_git_bundle"])
        self.assertEqual(result["other_ref_changes_observed"], {})
        self.assertFalse(result["release_accepted"])

    def test_actual_fast_forward_and_idempotent_equal_ref(self):
        first = self.commit()
        self.sync(first)
        second = self.commit("fixture=3\n")
        self.sync(second, "second")
        self.sync(second, "third")
        self.assertEqual(self.git(self.target, "rev-parse", self.ref), second)

    def test_divergent_target_survives_rejected_sync(self):
        first = self.commit()
        self.sync(first)
        self.git(self.source, "checkout", "-b", "fixture-conflict", self.initial)
        other = self.commit("conflicting=1\n")
        self.git(self.target, "fetch", str(self.source), other)
        self.git(self.target, "update-ref", self.ref, other)
        self.git(self.source, "checkout", self.branch)
        with self.assertRaises(transport.TransportError):
            self.sync(first, "rejected")
        self.assertEqual(self.git(self.target, "rev-parse", self.ref), other)
        self.assertTrue((self.root / "rejected/target-before.bundle").is_file())

    def test_stale_source_rejected_before_backup_or_write(self):
        self.commit()
        with self.assertRaises(transport.TransportError):
            self.sync(self.initial)
        self.assertFalse((self.root / "backup").exists())

    def test_unmaterialized_lfs_prevents_push(self):
        sha = self.commit("version https://git-lfs.github.com/spec/v1\noid sha256:" + "0" * 64 + "\nsize 123\n")
        with self.assertRaisesRegex(transport.TransportError, "LFS"):
            self.sync(sha)
        self.assertNotIn(self.ref, transport.refs(str(self.target)))

    def test_main_other_project_and_ref_injection_are_rejected(self):
        for value in ("main", "other/project", "integration/lumo-x:refs/heads/main", "integration/lumo-x..y"):
            with self.subTest(value=value), self.assertRaises(transport.TransportError):
                transport.branch_ref(value)


if __name__ == "__main__":
    unittest.main()
