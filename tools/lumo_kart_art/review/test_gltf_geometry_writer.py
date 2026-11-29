"""Small actual GLB roundtrips for clearance material and image contracts."""

import copy
import json
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

from gltf_mesh_geometry import StaticGLB


def png():
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(b"\x00\x17\x2b\x44\xff"))
            + chunk(b"IEND", b""))


def source_glb(path, textured):
    positions = struct.pack("<9f", 0, 0, 0, 1, 0, 0, 0, 1, 0)
    indices = struct.pack("<3H", 0, 1, 2)
    data = positions + indices + b"\x00\x00"
    views = [{"buffer": 0, "byteOffset": 0, "byteLength": len(positions)},
             {"buffer": 0, "byteOffset": len(positions), "byteLength": len(indices)}]
    primitive = {"attributes": {"POSITION": 0}, "indices": 1, "mode": 4}
    document = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
                "nodes": [{"name": "OriginalHull", "mesh": 0}],
                "meshes": [{"primitives": [primitive]}],
                "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3",
                               "min": [0, 0, 0], "max": [1, 1, 0]},
                              {"bufferView": 1, "componentType": 5123, "count": 3, "type": "SCALAR"}],
                "bufferViews": views}
    if textured:
        image = png()
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": len(image)})
        data += image
        document["images"] = [{"bufferView": 2, "mimeType": "image/png", "name": "OriginalPixels"}]
        document["textures"] = [{"source": 0}]
        document["materials"] = [{"name": "OriginalPaint", "pbrMetallicRoughness": {
            "baseColorFactor": [0.2, 0.3, 0.4, 1], "baseColorTexture": {"index": 0},
            "metallicFactor": 0.1, "roughnessFactor": 0.7}}]
        primitive["material"] = 0
    document["buffers"] = [{"byteLength": len(data)}]
    encoded = json.dumps(document, separators=(",", ":")).encode()
    encoded += b" " * (-len(encoded) % 4)
    data += b"\x00" * (-len(data) % 4)
    output = (struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(data))
              + struct.pack("<II", len(encoded), 0x4e4f534a) + encoded
              + struct.pack("<II", len(data), 0x004e4942) + data)
    path.write_bytes(output)
    return StaticGLB(path)


class GeometryWriterTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name)

    def tearDown(self):
        self.directory.cleanup()

    def test_material_free_lod_accepts_two_named_physical_materials(self):
        source = source_glb(self.root / "source.glb", False)
        extras = [{"name": "DriverExterior"}, {"name": "TailPassageInterior"}]
        result = source.write(self.root / "derived.glb", {}, extras, {"revision": "fixture"})
        self.assertEqual(result.document["materials"], extras)
        self.assertEqual(result.array(0).tolist(), source.array(0).tolist())
        self.assertEqual(result.document["nodes"], source.document["nodes"])
        self.assertNotIn("materials", source.document)

    def test_original_material_and_embedded_png_are_exact_with_two_additions(self):
        source = source_glb(self.root / "source.glb", True)
        original = copy.deepcopy(source.document)
        extra = [{"name": "ExtraExterior"}, {"name": "TailPassageInterior"}]
        result = source.write(self.root / "derived.glb", {}, extra, {"revision": "fixture"})
        self.assertEqual(result.document["materials"], original["materials"] + extra)
        self.assertEqual(result.image_hashes(), source.image_hashes())
        self.assertEqual(result.document["textures"], original["textures"])
        self.assertEqual(source.document, original)

    def test_existing_single_material_call_remains_supported(self):
        source = source_glb(self.root / "source.glb", True)
        liner = {"name": "TailPassageInterior"}
        result = source.write(self.root / "derived.glb", {}, liner, {"revision": "fixture"})
        self.assertEqual(result.document["materials"], source.document["materials"] + [liner])
        self.assertEqual(result.image_hashes(), source.image_hashes())

    def test_nested_or_empty_material_lists_are_rejected(self):
        source = source_glb(self.root / "source.glb", False)
        for extra in ([], [[{"name": "Nested"}]], [None]):
            with self.subTest(extra=extra), self.assertRaisesRegex(ValueError, "material definitions"):
                source.write(self.root / "invalid.glb", {}, extra, {"revision": "fixture"})

    def test_replacement_face_provenance_survives_real_export(self):
        source = source_glb(self.root / "source.glb", True)
        metadata = {"lumo_surface_clearance": {"role": "source_exterior", "source_triangles": [0]}}
        replacement = {"attributes": {"POSITION": source.array(0)}, "indices": [0, 1, 2],
                       "material": 0, "extras": metadata}
        result = source.write(self.root / "derived.glb", {0: [replacement]},
                              {"name": "TailPassageInterior"}, {"revision": "fixture"})
        self.assertEqual(result.document["meshes"][0]["primitives"][0]["extras"], metadata)
        self.assertNotIn("extras", source.document["meshes"][0]["primitives"][0])


if __name__ == "__main__":
    unittest.main()
