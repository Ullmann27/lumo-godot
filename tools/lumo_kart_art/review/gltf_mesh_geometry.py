"""Patch static GLB geometry without re-encoding images or changing materials.

The original JSON material/texture declarations and embedded image bytes are
retained. Only selected mesh primitives, geometry accessors and buffer offsets
change. This deliberately avoids a material-changing importer/exporter roundtrip.
"""

import copy
import hashlib
import json
import struct
from pathlib import Path

import numpy as np

DIMENSIONS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
COMPONENTS = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}


class StaticGLB:
    def __init__(self, path):
        self.path = Path(path)
        self.raw = self.path.read_bytes()
        magic, version, length = struct.unpack_from("<4sII", self.raw)
        if magic != b"glTF" or version != 2 or length != len(self.raw):
            raise ValueError("Invalid GLB: " + str(path))
        self.document = None
        self.binary = b""
        offset = 12
        while offset < length:
            size, kind = struct.unpack_from("<II", self.raw, offset)
            payload = self.raw[offset + 8:offset + 8 + size]
            if kind == 0x4E4F534A:
                self.document = json.loads(payload)
            elif kind == 0x004E4942:
                self.binary = payload
            else:
                raise ValueError("Unsupported additional GLB chunk")
            offset += size + 8
        if self.document is None or self.document.get("skins") or self.document.get("animations"):
            raise ValueError("Tail-passage authoring accepts static vehicle assets only")
        if len(self.document.get("buffers", [])) != 1:
            raise ValueError("Expected one embedded GLB buffer")

    @property
    def sha256(self):
        return hashlib.sha256(self.raw).hexdigest()

    def array(self, index, normalized=False):
        accessor = self.document["accessors"][index]
        if "sparse" in accessor:
            raise ValueError("Sparse geometry requires an explicit authoring implementation")
        view = self.document["bufferViews"][accessor["bufferView"]]
        if view.get("buffer", 0) != 0:
            raise ValueError("External geometry buffer is unsupported")
        dtype = np.dtype(COMPONENTS[accessor["componentType"]])
        width = DIMENSIONS[accessor["type"]]
        values = np.ndarray((accessor["count"], width), dtype=dtype, buffer=self.binary,
                            offset=view.get("byteOffset", 0) + accessor.get("byteOffset", 0),
                            strides=(view.get("byteStride", dtype.itemsize * width), dtype.itemsize)).copy()
        if normalized and accessor.get("normalized"):
            info = np.iinfo(dtype)
            values = np.maximum(values.astype(float) / info.max, -1.0)
        return values

    def image_hashes(self):
        result = []
        for image in self.document.get("images", []):
            if "bufferView" not in image:
                raise ValueError("Expected embedded production texture images")
            view = self.document["bufferViews"][image["bufferView"]]
            start = view.get("byteOffset", 0)
            result.append(hashlib.sha256(self.binary[start:start + view["byteLength"]]).hexdigest())
        return result

    def write(self, path, replacements, additional_material, revision):
        document = copy.deepcopy(self.document)
        binary = bytearray()
        views, accessors = [], []
        copied = {}

        def blob(data, target=None):
            binary.extend(b"\0" * (-len(binary) % 4))
            view = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)}
            if target is not None:
                view["target"] = target
            index = len(views)
            views.append(view)
            binary.extend(data)
            return index

        def copy_accessor(index):
            if index in copied:
                return copied[index]
            metadata = copy.deepcopy(self.document["accessors"][index])
            metadata.pop("byteOffset", None)
            metadata["bufferView"] = blob(self.array(index).tobytes())
            result = len(accessors)
            accessors.append(metadata)
            copied[index] = result
            return result

        def new_accessor(values, kind, position=False):
            values = np.asarray(values)
            if kind == "SCALAR":
                values = values.astype("<u4")
                component = 5125
                target = 34963
            else:
                values = values.astype("<f4")
                component = 5126
                target = 34962
            metadata = {"bufferView": blob(values.tobytes(), target), "componentType": component,
                        "count": len(values), "type": kind}
            if position:
                metadata["min"] = values.min(axis=0).tolist()
                metadata["max"] = values.max(axis=0).tolist()
            index = len(accessors)
            accessors.append(metadata)
            return index

        for index, mesh in enumerate(document["meshes"]):
            if index not in replacements:
                for primitive in mesh["primitives"]:
                    if primitive.get("targets") or primitive.get("extensions"):
                        raise ValueError("Unrecognised static primitive extension")
                    primitive["attributes"] = {key: copy_accessor(value)
                                               for key, value in primitive["attributes"].items()}
                    if "indices" in primitive:
                        primitive["indices"] = copy_accessor(primitive["indices"])
                continue
            primitives = []
            for primitive in replacements[index]:
                attributes = {}
                for key, values in primitive["attributes"].items():
                    width = np.asarray(values).shape[1]
                    attributes[key] = new_accessor(values, "VEC" + str(width), key == "POSITION")
                exported = {"attributes": attributes, "indices": new_accessor(primitive["indices"], "SCALAR"),
                            "mode": 4, "material": primitive["material"]}
                if "extras" in primitive:
                    # Source-face/edge provenance is part of the delivered
                    # candidate, so an independent reader can verify the
                    # actual export rather than a separate author's report.
                    exported["extras"] = copy.deepcopy(primitive["extras"])
                primitives.append(exported)
            if not primitives:
                raise ValueError("A whole selected vehicle mesh disappeared during authoring")
            mesh["primitives"] = primitives

        for image, original in zip(document.get("images", []), self.document.get("images", [])):
            view = self.document["bufferViews"][original["bufferView"]]
            start = view.get("byteOffset", 0)
            image["bufferView"] = blob(self.binary[start:start + view["byteLength"]])
        extra_materials = additional_material if isinstance(additional_material, list) else [additional_material]
        if not extra_materials or any(not isinstance(material, dict) for material in extra_materials):
            raise ValueError("Additional materials must be a nonempty list of material definitions")
        document.setdefault("materials", []).extend(copy.deepcopy(extra_materials))
        document.setdefault("asset", {}).setdefault("extras", {})["lumo_tail_passage"] = revision
        document["bufferViews"] = views
        document["accessors"] = accessors
        document["buffers"] = [{"byteLength": len(binary)}]
        encoded = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode()
        encoded += b" " * (-len(encoded) % 4)
        binary.extend(b"\0" * (-len(binary) % 4))
        output = (struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(encoded) + 8 + len(binary))
                  + struct.pack("<II", len(encoded), 0x4E4F534A) + encoded
                  + struct.pack("<II", len(binary), 0x004E4942) + binary)
        path = Path(path)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(output)
        check = StaticGLB(path)
        if check.image_hashes() != self.image_hashes():
            raise ValueError("Embedded production images changed during geometry export")
        original_materials = self.document.get("materials", [])
        if check.document["materials"][:len(original_materials)] != original_materials:
            raise ValueError("An original production material changed during geometry export")
        if check.document["materials"][len(original_materials):] != extra_materials:
            raise ValueError("Additional physical material definitions changed during geometry export")
        return check
