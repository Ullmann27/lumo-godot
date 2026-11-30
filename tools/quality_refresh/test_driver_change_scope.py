#!/usr/bin/env python3
"""Scheduling regression: unrelated scenery cannot re-accept or rerun the fleet."""
from __future__ import annotations
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest import mock

MODULE = Path(__file__).with_name("driver_change_scope.py")
spec = importlib.util.spec_from_file_location("driver_change_scope", MODULE)
scope = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scope)


class DriverScopeTests(unittest.TestCase):
    def test_environment_changes_leave_the_exact_fixture_unchanged(self):
        for path in (
            "assets/shaders/kart_reference_stone.gdshader",
            "assets/shaders/kart_winter_ice.gdshader",
            "assets/shaders/kart_water_window_streams.gdshader",
            "assets/kart/production/tracks/sonnenhafen/coastal_wall.glb",
            "scripts/games/kart_reference_environment.gd",
            "scripts/games/kart_catalog_landforms.gd",
            "docs/quality_refresh/CURRENT_ACCEPTANCE.md",
        ):
            with self.subTest(path=path):
                self.assertFalse(scope.is_driver_input(path, set()))

    def test_dynamic_original_hulls_skins_and_lods_still_schedule(self):
        for path in (
            "assets/characters/lumo_facial/Lumo-Facial-Mobile.glb",
            "assets/kart/production/fleet/comet.glb",
            "assets/kart/production/meshy/comet.glb",
            "assets/kart/production/meshy_lods/comet_lod1.glb",
            "assets/kart/production/tail_passage/lods/comet_lod1.glb",
            "assets/kart/production/tail_passage/lod_families.json",
            "assets/kart/production/parts/kart_parts.glb",
            "scripts/games/kart_vehicle.gd",
            "scripts/games/kart_production_lumo_seat.gd",
            "scripts/characters/lumo/lumo_kart_animation_adapter.gd",
            "tools/lumo_kart_art/review/verify_tail_fleet.py",
            "project.godot",
            "tools/quality_refresh/setup_ci.sh",
        ):
            with self.subTest(path=path):
                self.assertTrue(scope.is_driver_input(path, set()))

    def test_actual_recursive_resources_override_folder_assumptions(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            files = {
                "scripts/tests/kart_tail_fleet_capture.gd":
                    'extends SceneTree\nconst K = preload("res://scripts/games/kart_vehicle.gd")\n',
                "scripts/tests/helpers/kart_driver_skin_probe.gd":
                    'extends RefCounted\n',
                "scripts/games/kart_vehicle.gd":
                    'const M = preload("res://assets/shaders/kart_tyre_sparks.gdshader")\n'
                    'const T = preload("res://assets/kart/production/tracks/shared_fixture.tres")\n',
                "assets/shaders/kart_tyre_sparks.gdshader": "shader_type spatial;\n",
                "assets/kart/production/tracks/shared_fixture.tres":
                    '[gd_resource type="Resource" format=3]\n'
                    '[ext_resource type="Texture2D" path="res://assets/shared_driver.png" id="1"]\n',
            }
            for relative, content in files.items():
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            with mock.patch.object(scope, "ROOT", root):
                dependencies = scope.source_dependencies()
            self.assertIn("assets/shared_driver.png", dependencies)
            self.assertTrue(scope.is_driver_input(
                "assets/kart/production/tracks/shared_fixture.tres", dependencies))
            self.assertTrue(scope.is_driver_input(
                "assets/shaders/kart_tyre_sparks.gdshader", dependencies))
            self.assertTrue(scope.is_driver_input("assets/shared_driver.png", dependencies))
            self.assertFalse(scope.is_driver_input(
                "assets/shaders/kart_reference_stone.gdshader", dependencies))

    def test_driver_workflow_changes_are_separate_from_mechanics(self):
        base = ("name: fixture\nenv:\n  GODOT: exact\njobs:\n"
                "  mechanics:\n    steps: [old]\n"
                "  driver:\n    needs: driver-scope\n"
                "    if: needs.driver-scope.outputs.run == 'true'\n"
                "    runs-on: ubuntu-24.04\n    steps: [capture, bvh]\n"
                "  legacy:\n    steps: [race]\n")
        mechanics_only = base.replace("steps: [old]", "steps: [new-world-contract]")
        self.assertEqual(scope.driver_workflow_inputs(base),
                         scope.driver_workflow_inputs(mechanics_only))
        changed_bvh = base.replace("[capture, bvh]", "[capture, changed-bvh]")
        self.assertNotEqual(scope.driver_workflow_inputs(base),
                            scope.driver_workflow_inputs(changed_bvh))


if __name__ == "__main__":
    unittest.main()
