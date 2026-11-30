import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import geometry_budget as budget

class GeometryBudgetTests(unittest.TestCase):
    def values(self, **updates):
        result = dict(mem_available=4 * budget.GIB, disk_free=budget.GIB,
                      process_cap=2 * budget.GIB, output_cap=512 * budget.MIB,
                      global_floor=budget.GIB)
        result.update(updates)
        return result

    def test_complete_capture_admission_needs_three_and_half_gib(self):
        result = budget.evaluate(**self.values(mem_available=3 * budget.GIB))
        self.assertFalse(result["allowed"])
        self.assertEqual(result["required_memory_bytes"], 7 * budget.GIB // 2)

    def test_exact_fixed_admission_is_accepted(self):
        self.assertTrue(budget.evaluate(**self.values(mem_available=7 * budget.GIB // 2))["allowed"])

    def test_authorized_stricter_process_cap_retains_output_and_global_floor(self):
        value = budget.evaluate(**self.values(process_cap=1536 * budget.MIB,
                                             mem_available=3 * budget.GIB))
        self.assertTrue(value["allowed"])
        self.assertEqual(value["required_memory_bytes"], 3 * budget.GIB)
        self.assertFalse(budget.evaluate(**self.values(process_cap=1536 * budget.MIB,
                                                      mem_available=3 * budget.GIB - 1))["allowed"])

    def test_no_rss_credit_argument_exists(self):
        with self.assertRaises(TypeError):
            budget.evaluate(**self.values(), rss_credit=2 * budget.GIB)

    def test_only_verified_private_bytes_reduce_remaining_process(self):
        value = budget.evaluate(**self.values(memory_credit=300 * budget.MIB))
        self.assertEqual(value["remaining_process_bytes"], 2 * budget.GIB - 300 * budget.MIB)

    def test_unknown_live_pss_blocks(self):
        value = budget.evaluate(**self.values(missing_live_pss=True))
        self.assertIn("live_process_pss_unavailable", value["failures"])

    def test_zombie_is_not_a_live_missing_pss_observation(self):
        fields = ["Z"] + ["0"] * 18 + ["12345"]
        with patch.object(Path, "read_text", return_value="991 (fixture) " + " ".join(fields)):
            self.assertFalse(budget.live_identity(991, 12345))

    def test_running_identity_still_requires_pss(self):
        fields = ["R"] + ["0"] * 18 + ["12345"]
        with patch.object(Path, "read_text", return_value="991 (fixture) " + " ".join(fields)):
            self.assertTrue(budget.live_identity(991, 12345))
            self.assertFalse(budget.live_identity(991, 99999))

    def test_process_cap_has_no_output_trade(self):
        value = budget.evaluate(**self.values(pss=2 * budget.GIB + 1, output_used=0))
        self.assertIn("process_pss_cap_exceeded", value["failures"])

    def test_output_cap_has_no_process_trade(self):
        value = budget.evaluate(**self.values(output_used=512 * budget.MIB + 1, pss=0))
        self.assertIn("new_output_cap_exceeded", value["failures"])

    def test_remaining_output_is_reserved_with_process(self):
        value = budget.evaluate(**self.values(output_used=100 * budget.MIB,
                                             memory_credit=400 * budget.MIB))
        self.assertEqual(value["required_memory_bytes"],
                         3 * budget.GIB + 512 * budget.MIB - 500 * budget.MIB)

    def test_output_filesystem_has_an_independent_floor(self):
        value = budget.evaluate(**self.values(disk_free=512 * budget.MIB))
        self.assertIn("insufficient_output_filesystem_reserve", value["failures"])

    def test_during_live_capture_global_floor_cannot_be_consumed(self):
        value = budget.evaluate(**self.values(
            mem_available=budget.GIB - 1, memory_credit=2 * budget.GIB,
            output_used=512 * budget.MIB))
        self.assertFalse(value["allowed"])

    def test_hardlinks_count_once(self):
        import os
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory)
            (p / "one").write_bytes(b"x" * 7000)
            os.link(p / "one", p / "two")
            self.assertEqual(budget.allocated_bytes(p), (p / "one").stat().st_blocks * 512)

    def test_output_symlink_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory)
            (p / "outside").symlink_to("/tmp")
            with self.assertRaises(RuntimeError):
                budget.allocated_bytes(p)

    def test_blocked_admission_never_starts_probe(self):
        with tempfile.TemporaryDirectory() as directory:
            p = Path(directory)
            with patch.object(budget, "memory_available", return_value=budget.GIB), \
                 patch.object(budget.subprocess, "Popen") as start:
                value = budget.run(["must-not-start"], directory=p, record_dir=p/"record",
                                   output_root=p/"outputs", output_cap=512*budget.MIB,
                                   timeout=10)
            self.assertEqual(value["status"], "BLOCKED_RESOURCES")
            start.assert_not_called()
            self.assertTrue((p/"record/execution.json").is_file())

    def test_final_resource_failure_cannot_become_zero(self):
        self.assertEqual(budget.watch.monitored_exit_code(0, {"kind": "resource_budget"}), 2)

if __name__ == "__main__":
    unittest.main(verbosity=2)

