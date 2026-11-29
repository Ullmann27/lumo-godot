"""Small exported-file/provenance contracts; no Blender, BVH or runtime claim."""

import copy
import hashlib
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock
import zipfile
import zlib

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_mesh_geometry import StaticGLB
import verify_driver_clearance_export as gate

ROOT = Path(__file__).resolve().parents[3]
SPEC = ROOT / "assets/kart/production/tail_passage/r02_driver_clearance.json"


def write_glb(path, document, binary):
    document = copy.deepcopy(document)
    document["buffers"] = [{"byteLength": len(binary)}]
    metadata = json.dumps(document, separators=(",", ":")).encode()
    metadata += b" " * (-len(metadata) % 4)
    binary += b"\0" * (-len(binary) % 4)
    data = (struct.pack("<4sII", b"glTF", 2, 28 + len(metadata) + len(binary))
            + struct.pack("<II", len(metadata), 0x4E4F534A) + metadata
            + struct.pack("<II", len(binary), 0x004E4942) + binary)
    path.write_bytes(data)
    return StaticGLB(path)


def one_pixel_png():
    def chunk(kind, raw):
        return struct.pack(">I", len(raw)) + kind + raw + struct.pack(">I", zlib.crc32(kind + raw))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes([0, 40, 80, 120, 255]))) + chunk(b"IEND", b""))


def triangle():
    return {"attributes": {
        "POSITION": np.asarray([[0, 0, 0], [1, 0, 0], [0, 1, 0]], dtype="<f4"),
        "NORMAL": np.asarray([[0, 0, 1]] * 3, dtype="<f4"),
        "TEXCOORD_0": np.asarray([[0, 0], [1, 0], [0, 1]], dtype="<f4"),
        "TANGENT": np.asarray([[1, 0, 0, 1]] * 3, dtype="<f4")},
        "indices": [0, 1, 2], "material": 0}


class DriverClearanceExportContracts(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.serial = 0

    def tearDown(self):
        self.temp.cleanup()

    def path(self):
        self.serial += 1
        return self.root / ("%d.glb" % self.serial)

    def original(self, textured=False):
        binary, views, accessors = bytearray(), [], []
        def accessor(array, width, component):
            binary.extend(b"\0" * (-len(binary) % 4))
            views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": array.nbytes})
            binary.extend(array.tobytes())
            accessors.append({"bufferView": len(views) - 1, "componentType": component,
                              "count": len(array), "type": "SCALAR" if width == 1 else "VEC%d" % width})
            return len(accessors) - 1
        part = triangle()
        attrs = {name: accessor(array, array.shape[1], 5126) for name, array in part["attributes"].items()}
        indices = accessor(np.asarray(part["indices"], dtype="<u4"), 1, 5125)
        primitive = {"attributes": attrs, "indices": indices, "mode": 4}
        document = {"asset": {"version": "2.0"}, "nodes": [{"name": "Hull", "mesh": 0}],
                    "scene": 0, "scenes": [{"nodes": [0]}],
                    "meshes": [{"primitives": [primitive]}], "bufferViews": views,
                    "accessors": accessors, "materials": []}
        if textured:
            image = one_pixel_png()
            binary.extend(b"\0" * (-len(binary) % 4))
            views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(image)})
            binary.extend(image)
            document["images"] = [{"bufferView": len(views) - 1, "mimeType": "image/png"}]
            document["samplers"] = [{"wrapS": 10497, "wrapT": 10497}]
            document["textures"] = [{"source": 0, "sampler": 0}]
            document["materials"] = [{"name": "Original", "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0}, "roughnessFactor": 0.7}}]
            primitive["material"] = 0
        return write_glb(self.path(), document, bytes(binary))

    def candidate(self, original, part=None, level=1):
        extras = [gate.INNER_MATERIAL] if original.document["materials"] else [gate.EXTERIOR_MATERIAL, gate.INNER_MATERIAL]
        return original.write(self.path(), {0: [part or triangle()]}, extras,
                              {"source_sha256": original.sha256, "spec_sha256": gate.SPEC_SHA256, "level": level})

    def rewrite(self, asset, change):
        document = copy.deepcopy(asset.document)
        change(document)
        return write_glb(self.path(), document, asset.binary)

    def test_real_reviewed_inputs_form_1026_distinct_cases(self):
        spec, sources = gate.reference_inputs(SPEC, ROOT)
        self.assertEqual(len(spec["designs"]), 24)
        self.assertEqual(len(sources), 14)
        keys = gate.matrix_keys(spec["designs"], sources)
        self.assertEqual(len(keys), 1026)
        self.assertIn("comet_meshy_celebrate_lod2", keys)
        self.assertIn("werkmeister_authored_hit_lod1", keys)

    def test_both_exact_reviewed_specs_keep_separate_source_pins(self):
        current = ROOT / "assets/kart/production/tail_passage/r03_driver_clearance.json"
        legacy, old_sources = gate.reference_inputs(SPEC, ROOT)
        modern, new_sources = gate.reference_inputs(current, ROOT)
        self.assertEqual(gate.spec_sha256(legacy), gate.SPEC_SHA256)
        self.assertEqual(gate.spec_sha256(modern), gate.R03_SPEC_SHA256)
        self.assertNotEqual(legacy["source_archive_sha256"], modern["source_archive_sha256"])
        self.assertEqual(old_sources, new_sources)
        self.assertEqual(modern["frame_contract"], gate.R03_FRAME_CONTRACT)
        changed = self.root / "changed-r03.json"
        changed.write_bytes(current.read_bytes() + b" ")
        with self.assertRaisesRegex(ValueError, "specification differs"):
            gate.reference_inputs(changed, ROOT)
        with self.assertRaisesRegex(ValueError, "Unknown reviewed"):
            gate.spec_sha256({"revision": "candidate-self-approved"})

    def test_r03_export_metadata_cannot_be_accepted_as_r02(self):
        original = self.original()
        candidate = original.write(self.path(), {0: [triangle()]},
            [gate.EXTERIOR_MATERIAL, gate.INNER_MATERIAL],
            {"source_sha256": original.sha256, "spec_sha256": gate.R03_SPEC_SHA256, "level": 1})
        gate.source_contract(candidate, original, original.sha256, 1, gate.R03_SPEC_SHA256)
        with self.assertRaisesRegex(ValueError, "source/spec/level"):
            gate.source_contract(candidate, original, original.sha256, 1)
        with self.assertRaisesRegex(ValueError, "Unknown candidate"):
            gate.source_contract(candidate, original, original.sha256, 1, "0" * 64)

    def test_measured_frame_uses_column_basis_and_inverse_translation(self):
        # A +90 degree Z turn with translation. These known point pairs catch
        # the opposite transform direction and a row/column transposition.
        sample = {"sprung_transform": [0, 1, 0, -1, 0, 0, 0, 0, 1, .25, 1, -.5]}
        kart_points = np.array([[-1.75, 2, 2.5], [-.15, .8, -.4]])
        expected = np.array([[1, 2, 3], [-.2, .4, .1]])
        np.testing.assert_allclose(gate.resting_skin_points(kart_points, sample), expected, atol=1e-12)
        self.assertNotIn("pieces", sample, "The new actual Meshy capture needs no visible /LOD1")

    def test_measured_frame_rejects_missing_nonfinite_scaled_reflected_or_singular_basis(self):
        identity = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]
        cases = [{}, {"sprung_transform": identity[:-1]}]
        for index, value in ((0, 2), (0, -1), (0, 0), (10, float("nan")), (1, True)):
            changed = list(identity)
            changed[index] = value
            cases.append({"sprung_transform": changed})
        for sample in cases:
            with self.subTest(sample=sample), self.assertRaises(ValueError):
                gate.sprung_frame(sample)

    def test_r03_capture_requires_full_skin_explicit_frames_and_unchanged_lod_poses(self):
        spec = gate.reviewed_spec(ROOT / "assets/kart/production/tail_passage/r03_driver_clearance.json")
        identity = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]
        # Synthetic format fixture; the real original ZIP is independently
        # SHA-pinned and checked before capture_contract is called at runtime.
        capture = {"status": "PASS", "failures": [], "designs": spec["designs"],
            "phases": list(gate.PHASES), "code_sha256": spec["source_code_sha256"],
            "asset_sha256": spec["asset_sha256"],
            "topology": [{"vertex_count": 24027, "full_faces": [[0, 1, 2]] * 34320, "weights": [{}] * 24027}],
            "samples": []}
        for design in spec["designs"]:
            for phase in gate.PHASES:
                for level in range(3):
                    key = "%s_%s_lod%d" % (design, phase, level)
                    capture["samples"].append({"key": key, "design": design, "phase": phase, "lod": level,
                        "skin": key + "_skin.bin", "sprung_transform": list(identity)})
        self.assertEqual(len(gate.capture_contract(capture, spec)), 648)
        changes = [lambda data: data["topology"][0]["full_faces"].pop(),
                   lambda data: data["topology"][0].update(vertex_count=23561),
                   lambda data: data["topology"][0]["weights"].pop(),
                   lambda data: data["samples"][0].pop("sprung_transform"),
                   lambda data: data["samples"][0].update(design="another"),
                   lambda data: data["samples"][1]["sprung_transform"].__setitem__(9, .01),
                   lambda data: data["code_sha256"].update({next(iter(data["code_sha256"])): "0" * 64}),
                   lambda data: data["asset_sha256"].update({next(iter(data["asset_sha256"])): "0" * 64})]
        for change in changes:
            damaged = copy.deepcopy(capture)
            change(damaged)
            with self.subTest(change=change), self.assertRaises(ValueError):
                gate.capture_contract(damaged, spec)

    def test_open_art_alternative_cannot_escape_r03_meshy_near_scope(self):
        self.assertTrue(gate.uses_measured_surface_contract("meshy", 0, gate.R03_SPEC_SHA256, True))
        for family, level, spec in (("authored", 0, gate.R03_SPEC_SHA256),
                                   ("authored", 1, gate.R03_SPEC_SHA256),
                                   ("meshy", 1, gate.R03_SPEC_SHA256),
                                   ("meshy", 2, gate.R03_SPEC_SHA256),
                                   ("meshy", 0, gate.SPEC_SHA256),
                                   ("meshy", 0, "candidate-self-approved")):
            with self.subTest(family=family, level=level, spec=spec):
                with self.assertRaisesRegex(ValueError, "restricted to R03 Meshy near"):
                    gate.uses_measured_surface_contract(family, level, spec, True)
                self.assertFalse(gate.uses_measured_surface_contract(family, level, spec, False))

    def test_level_diagnostics_never_reduce_the_independent_full_matrix(self):
        spec, sources = gate.reference_inputs(SPEC, ROOT)
        full = gate.matrix_keys(spec["designs"], sources)
        selected = gate.matrix_keys(["comet"], sources, levels=gate.parse_levels("0"))
        self.assertEqual(len(full), 1026)
        self.assertEqual(len(selected), 18)
        result = gate.matrix_result([{"key": key} for key in selected], selected, full, [])
        self.assertEqual(result["status"], "PARTIAL")
        self.assertEqual(result["expected_complete_samples"], 1026)
        self.assertEqual(gate.exit_code(result), 2)
        self.assertEqual(gate.parse_levels("2, 0"), (0, 2))
        self.assertEqual(gate.parse_levels("0,1,2"), (0, 1, 2))
        for invalid in ("", " ", "0,", ",0", "0,0", "0,1,1", "3", "-1", "00", "true"):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                gate.parse_levels(invalid)

    def test_changed_spec_or_lod_manifest_cannot_redefine_provenance(self):
        changed_spec = self.root / "spec.json"
        changed_spec.write_bytes(SPEC.read_bytes() + b" ")
        with self.assertRaisesRegex(ValueError, "specification differs"):
            gate.reference_inputs(changed_spec, ROOT)
        relative = Path("assets/kart/production/meshy_lods/manifest.json")
        changed = self.root / relative
        changed.parent.mkdir(parents=True)
        changed.write_bytes((ROOT / relative).read_bytes() + b" ")
        with self.assertRaisesRegex(ValueError, "LOD manifest differs"):
            gate.reference_inputs(SPEC, self.root)

    def test_mutated_skin_and_self_signed_index_do_not_replace_pinned_archive(self):
        original = self.root / "original.zip"
        replacement = self.root / "replacement.zip"
        for path, skin in [(original, b"original skin"), (replacement, b"changed skin")]:
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr("tail/captures.json", '{"status":"PASS"}')
                archive.writestr("skin.bin", skin)
                archive.writestr("skin_index.json", json.dumps([{
                    "key": "comet_seated_lod0", "file": "skin.bin",
                    "sha256": hashlib.sha256(skin).hexdigest()}]))
        spec = {"source_archive_sha256": gate.digest(original)}
        gate.verify_capture_archive(original, spec)
        with self.assertRaisesRegex(ValueError, "pinned original capture"):
            gate.verify_capture_archive(replacement, spec)

    def test_capture_matrix_rejects_duplicate_missing_and_omitted_pose(self):
        spec, _ = gate.reference_inputs(SPEC, ROOT)
        capture = {"status": "PASS", "failures": [], "designs": spec["designs"],
                   "phases": list(gate.PHASES), "topology": [{"vertex_count": 3}],
                   "samples": [{"key": "%s_%s_lod%d" % (design, phase, level)}
                               for design in spec["designs"] for phase in gate.PHASES for level in range(3)]}
        self.assertEqual(len(gate.capture_contract(capture, spec)), 648)
        variants = [
            lambda data: data["samples"].pop(),
            lambda data: data["samples"].__setitem__(1, data["samples"][0]),
            lambda data: data["phases"].pop()]
        for change in variants:
            damaged = copy.deepcopy(capture)
            change(damaged)
            with self.subTest(change=change), self.assertRaises(ValueError):
                gate.capture_contract(damaged, spec)

    def test_subset_and_fleet_only_are_partial_and_nonzero(self):
        spec, sources = gate.reference_inputs(SPEC, ROOT)
        full = gate.matrix_keys(spec["designs"], sources)
        subsets = [gate.matrix_keys(["comet"], sources),
                   gate.matrix_keys(spec["designs"], sources, fleet_only=True)]
        for selected in subsets:
            result = gate.matrix_result([{"key": key} for key in selected], selected, full, [])
            self.assertEqual(result["status"], "PARTIAL")
            self.assertFalse(result["complete_matrix"])
            self.assertEqual(gate.exit_code(result), 2)
        result = gate.matrix_result([{"key": key} for key in full], full, full, [])
        self.assertEqual(result["status"], gate.PASS)
        self.assertEqual(gate.exit_code(result), 0)

    def test_matrix_count_cannot_hide_duplicate_keys_or_failure(self):
        selected = gate.matrix_keys(["comet"], {"comet"})
        rows = [{"key": key} for key in sorted(selected)]
        rows[1] = rows[0]
        with self.assertRaises(ValueError):
            gate.matrix_result(rows, selected, selected, [])
        rows = [{"key": key} for key in sorted(selected)]
        with self.assertRaises(ValueError):
            gate.matrix_result(rows[:-1], selected, selected, [])
        result = gate.matrix_result(rows, selected, selected, [{"crossings": 1}])
        self.assertEqual(result["status"], "FAIL")
        self.assertEqual(gate.exit_code(result), 1)

    def test_real_material_free_glb_passes_but_self_reported_source_cannot(self):
        original = self.original()
        candidate = self.candidate(original)
        gate.source_contract(candidate, original, original.sha256, 1)
        self.assertEqual(gate.geometry_contract(candidate, 0, 3000, True)["triangles"], 1)
        with self.assertRaisesRegex(ValueError, "independently pinned"):
            gate.source_contract(candidate, original, "0" * 64, 1)
        with self.assertRaisesRegex(ValueError, "source/spec/level"):
            gate.source_contract(candidate, original, original.sha256, 2)

    def test_actual_export_mutations_to_render_bindings_are_rejected(self):
        original = self.original(textured=True)
        candidate = self.candidate(original)
        gate.source_contract(candidate, original, original.sha256, 1)
        changes = {
            "texture": lambda data: data["textures"][0].__setitem__("source", 1),
            "sampler": lambda data: data["samplers"][0].__setitem__("wrapS", 33071),
            "scene": lambda data: data["scenes"][0].__setitem__("nodes", []),
            "image declaration": lambda data: data["images"][0].__setitem__("mimeType", "image/jpeg"),
            "material": lambda data: data["materials"][0]["pbrMetallicRoughness"].__setitem__("roughnessFactor", 0.1)}
        for name, change in changes.items():
            with self.subTest(name=name), self.assertRaises(ValueError):
                gate.source_contract(self.rewrite(candidate, change), original, original.sha256, 1)
        binary = bytearray(candidate.binary)
        view = candidate.document["bufferViews"][candidate.document["images"][0]["bufferView"]]
        binary[view["byteOffset"] + 15] ^= 1
        damaged = write_glb(self.path(), candidate.document, bytes(binary))
        with self.assertRaisesRegex(ValueError, "embedded images"):
            gate.source_contract(damaged, original, original.sha256, 1)

    def test_triangle_budget_uses_exported_index_count(self):
        original = self.original()
        part = triangle()
        part["indices"] *= 3000
        candidate = self.candidate(original, part)
        self.assertEqual(gate.geometry_contract(candidate, 0, 3000)["triangles"], 3000)
        part["indices"].extend([0, 1, 2])
        with self.assertRaisesRegex(ValueError, "triangle budget"):
            gate.geometry_contract(self.candidate(original, part), 0, 3000)

    def test_authored_counts_do_not_inherit_meshy_only_limits(self):
        original = self.original()
        part = triangle()
        part["indices"] *= 3998
        candidate = self.candidate(original, part)
        facts = gate.hull_contract(candidate, 0, "authored", 2)
        self.assertEqual(facts["triangles"], 3998)
        self.assertIsNone(facts["triangle_budget"])
        self.assertEqual(facts["budget_scope"], "authored_count_observation_only")
        with self.assertRaisesRegex(ValueError, "triangle budget"):
            gate.hull_contract(candidate, 0, "meshy", 2, 8000)
        smaller = self.candidate(original)
        with self.assertRaisesRegex(ValueError, "strictly decreasing"):
            gate.hull_contract(smaller, 0, "meshy", 1, 1)
        self.assertEqual(gate.hull_contract(smaller, 0, "meshy", 1, 2)["triangles"], 1)

    def test_actual_export_attribute_and_index_failures_are_rejected(self):
        original = self.original()
        changes = {
            "normal": lambda part: part["attributes"]["NORMAL"].__setitem__((0, 2), 0),
            "uv": lambda part: part["attributes"]["TEXCOORD_0"].__setitem__((0, 0), np.nan),
            "tangent": lambda part: part["attributes"]["TANGENT"].__setitem__((0, 3), 0),
            "missing tangent": lambda part: part["attributes"].pop("TANGENT"),
            "index": lambda part: part["indices"].__setitem__(2, 99),
            "degenerate": lambda part: part.__setitem__("indices", [0, 0, 0]),
            "material": lambda part: part.__setitem__("material", 99),
            "interior only": lambda part: part.__setitem__("material", 1)}
        for name, change in changes.items():
            part = triangle()
            change(part)
            with self.subTest(name=name), self.assertRaises(ValueError):
                gate.geometry_contract(self.candidate(original, part), 0, 3000, require_exterior=True)

    def test_skin_byte_count_and_finite_coordinates(self):
        raw = struct.pack("<I9f", 3, 0, 0, 0, 1, 0, 0, 0, 1, 0)
        self.assertEqual(gate.skin_points(raw, 3).shape, (3, 3))
        for damaged, count in [(raw[:-1], 3), (raw, 4), (b"", 3),
                               (struct.pack("<I3f", 1, float("nan"), 0, 0), 1)]:
            with self.subTest(count=count, size=len(damaged)), self.assertRaises(ValueError):
                gate.skin_points(damaged, count)

    def test_cli_error_replaces_old_pass_report(self):
        output = self.root / "result.json"
        output.write_text('{"status":"EXPORTED_DRIVER_HULL_PASS"}')
        arguments = ["probe", "--capture", "x", "--spec", "x", "--candidate-root", "x",
                     "--original-root", "x", "--output", str(output)]
        with mock.patch.object(sys, "argv", arguments), mock.patch.object(gate, "run", side_effect=ValueError("bad source")):
            self.assertEqual(gate.main(), 1)
        self.assertEqual(json.loads(output.read_text())["status"], "FAIL")


if __name__ == "__main__":
    unittest.main()
