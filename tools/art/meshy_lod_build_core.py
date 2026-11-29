"""Offline Meshy LOD binary/build helpers; no Blender, network or runtime dependency."""
from __future__ import annotations
from collections import Counter
import ctypes as C
import hashlib
import json
import math
from pathlib import Path
import struct
import numpy as np
NORMAL_TOLERANCE = 0.001
DTYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
UP=C.POINTER(C.c_uint)
FP=C.POINTER(C.c_float)
BP=C.POINTER(C.c_ubyte)

def sha256(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()

def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)

class GlbGeometry:
    """Independently decode the exported GLB; do not trust Blender counters."""

    def __init__(self, path: Path):
        self.path = path
        self.raw = path.read_bytes()
        require(len(self.raw) >= 20, f"Truncated GLB: {path}")
        magic, version, length = struct.unpack_from("<4sII", self.raw)
        require(magic == b"glTF" and version == 2 and length == len(self.raw),
                f"Wrong GLB header/length: {path}")
        self.document = None
        self.binary = None
        offset = 12
        while offset < length:
            require(offset + 8 <= length, "Truncated GLB chunk header")
            size, kind = struct.unpack_from("<II", self.raw, offset)
            offset += 8
            require(size % 4 == 0 and offset + size <= length, "Invalid GLB chunk bounds")
            chunk = self.raw[offset:offset + size]
            if kind == 0x4E4F534A:
                require(self.document is None and offset == 20, "Invalid JSON chunk order")
                self.document = json.loads(chunk.rstrip(b" \0"))
            elif kind == 0x004E4942:
                require(self.binary is None, "Duplicate binary chunk")
                self.binary = chunk
            else:
                raise ValueError("Unexpected GLB chunk")
            offset += size
        require(offset == length and self.document is not None and self.binary is not None,
                "Incomplete GLB")
        doc = self.document
        require(doc.get("asset", {}).get("version") == "2.0", "Expected glTF 2.0")
        require(len(doc.get("buffers", [])) == 1 and "uri" not in doc["buffers"][0],
                "Only one embedded buffer is supported")
        byte_length = doc["buffers"][0]["byteLength"]
        require(byte_length <= len(self.binary) <= byte_length + 3, "Invalid buffer padding")
        require(not doc.get("extensionsRequired"), "Unexpected required extension")
        require(len(doc.get("meshes", [])) == 1, "One mesh resource is required")
        require(len(doc["meshes"][0].get("primitives", [])) == 1,
                "One source-compatible surface is required")
        require(len(doc.get("nodes", [])) == 1 and doc["nodes"][0].get("mesh") == 0,
                "Exactly one mesh node is required")
        require(len(doc.get("scenes", [])) == 1 and doc["scenes"][0].get("nodes") == [0],
                "Exactly one root scene node is required")
        node = doc["nodes"][0]
        identity = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
        require(np.allclose(node.get("matrix", identity), identity, atol=1e-7, rtol=0),
                "Node matrix changes source coordinates")
        for key, default in (("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]),
                             ("scale", [1, 1, 1])):
            require(np.allclose(node.get(key, default), default, atol=1e-7, rtol=0),
                    f"Node {key} changes source coordinates")
        self.primitive = doc["meshes"][0]["primitives"][0]
        require(self.primitive.get("mode", 4) == 4, "Expected indexed triangles")
        require(not self.primitive.get("extensions") and not self.primitive.get("targets"),
                "Unexpected primitive extension or morph target")
        attributes = self.primitive.get("attributes", {})
        require(set(attributes) == {"POSITION", "NORMAL", "TEXCOORD_0"},
                "Expected POSITION/NORMAL/UV0 only")
        self.positions = self.array(attributes["POSITION"], "VEC3", (5126,)).astype(float)
        self.normals = self.array(attributes["NORMAL"], "VEC3", (5126,)).astype(float)
        self.uvs = self.array(attributes["TEXCOORD_0"], "VEC2", (5126,)).astype(float)
        require(len(self.positions) == len(self.normals) == len(self.uvs) and len(self.positions) > 0,
                "Attribute cardinality mismatch")
        self.indices = self.array(self.primitive["indices"], "SCALAR", (5121, 5123, 5125)).reshape(-1)
        require(len(self.indices) > 0 and len(self.indices) % 3 == 0, "Invalid triangle cardinality")
        require(int(self.indices.min()) >= 0 and int(self.indices.max()) < len(self.positions),
                "Index outside vertex buffer")
        self.used_vertices = np.unique(self.indices)
        self.bounds_min = self.positions.min(axis=0)
        self.bounds_max = self.positions.max(axis=0)
        self.max_extent = float(np.max(self.bounds_max - self.bounds_min))
        self.normal_lengths = np.linalg.norm(self.normals, axis=1)

    def array(self, index: int, expected_type: str, expected_components: tuple) -> np.ndarray:
        access = self.document["accessors"][index]
        require("sparse" not in access and not access.get("normalized", False),
                "Sparse/normalized accessors need explicit separate handling")
        require(access["type"] == expected_type and access["componentType"] in expected_components,
                "Unexpected accessor component layout")
        view = self.document["bufferViews"][access["bufferView"]]
        require(view.get("buffer", 0) == 0, "Unexpected buffer reference")
        dtype = np.dtype(DTYPES[access["componentType"]])
        width = WIDTHS[expected_type]
        count = access["count"]
        start = view.get("byteOffset", 0) + access.get("byteOffset", 0)
        stride = view.get("byteStride", width * dtype.itemsize)
        require(stride >= width * dtype.itemsize, "Invalid byte stride")
        end = start + max(0, count - 1) * stride + (width * dtype.itemsize if count else 0)
        require(end <= view.get("byteOffset", 0) + view["byteLength"] and end <= len(self.binary),
                "Accessor exceeds binary buffer")
        values = np.ndarray((count, width), dtype=dtype, buffer=self.binary,
                            offset=start, strides=(stride, dtype.itemsize))
        require(bool(np.isfinite(values).all()), "Nonfinite attribute or index data")
        return values

    def facts(self, area_epsilon: float) -> dict:
        faces = self.positions[self.indices.reshape((-1, 3))]
        areas = np.linalg.norm(np.cross(faces[:, 1] - faces[:, 0],
                                       faces[:, 2] - faces[:, 0]), axis=1) / 2
        referenced_normals = self.normal_lengths[self.used_vertices]
        zero = int(np.count_nonzero(referenced_normals <= 1e-12))
        nonunit = int(np.count_nonzero(np.abs(referenced_normals - 1) > NORMAL_TOLERANCE))
        return {
            "sha256": sha256(self.raw), "bytes": len(self.raw),
            "gltf_asset": self.document.get("asset", {}),
            "triangles": len(self.indices) // 3, "vertices": len(self.positions),
            "mesh_count": 1, "primitive_count": 1, "node_count": 1,
            "node_transform_identity": True,
            "bbox_min": self.bounds_min.tolist(), "bbox_max": self.bounds_max.tolist(),
            "bbox_size": (self.bounds_max - self.bounds_min).tolist(),
            "uv0_present": True, "uv0_min": self.uvs.min(axis=0).tolist(),
            "uv0_max": self.uvs.max(axis=0).tolist(), "attributes_finite": True,
            "normal_length_min": float(referenced_normals.min()),
            "normal_length_max": float(referenced_normals.max()),
            "referenced_zero_normal_vertices": zero,
            "referenced_nonunit_normal_vertices": nonunit, "normals_valid": nonunit == 0,
            "normal_tolerance": NORMAL_TOLERANCE,
            "degenerate_triangles": int(np.count_nonzero(areas <= area_epsilon)),
            "degenerate_area_epsilon": area_epsilon,
            "minimum_triangle_area": float(areas.min()),
            "unreferenced_vertices": len(self.positions) - len(self.used_vertices),
            "material_count": len(self.document.get("materials", [])),
            "texture_count": len(self.document.get("textures", [])),
            "image_count": len(self.document.get("images", [])),
        }



def read_source(path):
    source=GlbGeometry(path)
    source.triangles=len(source.indices)//3
    source.extent=source.max_extent
    combined=np.column_stack((source.positions,source.uvs)).astype(np.float32)
    # Preserve source order. Only exact POSITION+UV duplicates share an index.
    unique={}
    rows=[]
    remap=[]
    for row in combined:
        key=tuple(float(v) for v in row)
        if key not in unique:
            unique[key]=len(rows)
            rows.append(row)
        remap.append(unique[key])
    values=np.asarray(rows,dtype=np.float32)
    indices=np.asarray(remap,dtype=np.uint32)[np.asarray(source.indices,dtype=np.uint32)]
    positions=np.ascontiguousarray(values[:,:3])
    uvs=np.ascontiguousarray(values[:,3:])
    locks=np.zeros(len(positions),dtype=np.uint8)
    for axis in range(3):
        # An explicit exact-source anchor retains each bounding extreme.
        locks[int(np.argmin(positions[:,axis]))]=1
        locks[int(np.argmax(positions[:,axis]))]=1
    # Preserve exact locations of pre-existing source defects. Simplification
    # must neither introduce defects nor slide a known nonmanifold edge.
    geometric_ids={}
    geometric_vertices=[]
    for position in positions:
        geometric_vertices.append(geometric_ids.setdefault(tuple(float(v) for v in position),len(geometric_ids)))
    geometric_triangles=np.asarray(geometric_vertices)[indices.reshape(-1,3)]
    edge_counts=Counter(tuple(sorted((int(t[i]),int(t[(i+1)%3])))) for t in geometric_triangles for i in range(3))
    face_counts=Counter(tuple(sorted(int(v) for v in t)) for t in geometric_triangles)
    protected={v for edge,count in edge_counts.items() if count>2 for v in edge}
    protected.update(v for face,count in face_counts.items() if count>1 for v in face)
    for vertex,geometric_vertex in enumerate(geometric_vertices):
        if geometric_vertex in protected:
            locks[vertex]=1
    return source,positions,uvs,indices,locks

def simplify(positions,uvs,indices,locks,budget,weight,library,max_error=.1):
    lib=C.CDLL(str(library))
    func=lib.meshopt_simplifyWithAttributes
    func.restype=C.c_size_t
    func.argtypes=[UP,UP,C.c_size_t,FP,C.c_size_t,C.c_size_t,FP,C.c_size_t,FP,C.c_size_t,BP,C.c_size_t,C.c_float,C.c_uint,FP]
    out=np.empty(len(indices),dtype=np.uint32)
    weights=np.asarray([weight,weight],dtype=np.float32)
    error=C.c_float()
    count=func(out.ctypes.data_as(UP),indices.ctypes.data_as(UP),len(indices),
        positions.ctypes.data_as(FP),len(positions),positions.strides[0],
        uvs.ctypes.data_as(FP),uvs.strides[0],weights.ctypes.data_as(FP),2,
        locks.ctypes.data_as(BP),budget*3,max_error,1,C.byref(error))
    require(0<count<=len(indices) and count%3==0, "Invalid simplifier triangle count")
    require(math.isfinite(error.value) and error.value<=max_error, "Simplifier error exceeds the fixed level policy")
    return out[:count].copy(),float(error.value)

def uv_measure(uvs,indices):
    uv=uvs[indices.reshape(-1,3)].astype(np.float64)
    ab=uv[:,1]-uv[:,0]
    ac=uv[:,2]-uv[:,0]
    areas=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
    return {"positive":int(np.sum(areas>0)),"negative":int(np.sum(areas<0)),
        "zero":int(np.sum(areas==0)),"min_abs_double_area":float(np.min(np.abs(areas)))}


def write_glb(path,positions,normals,uvs,indices):
    indices=indices.astype("<u2" if len(positions)<=65535 else "<u4")
    arrays=[positions.astype("<f4"),normals.astype("<f4"),uvs.astype("<f4"),indices]
    binary=bytearray()
    views=[]
    accessors=[]
    for i,arr in enumerate(arrays):
        raw=arr.tobytes()
        offset=len(binary)
        binary.extend(raw)
        binary.extend(b"\0"*((-len(binary))%4))
        views.append({"buffer":0,"byteOffset":offset,"byteLength":len(raw),"target":34963 if i==3 else 34962})
        accessor={"bufferView":i,"byteOffset":0,"componentType":5126 if i<3 else (5123 if indices.dtype.itemsize==2 else 5125),
            "count":len(arr),"type":("VEC3","VEC3","VEC2","SCALAR")[i]}
        if i==0:
            accessor["min"]=positions.min(axis=0).tolist()
            accessor["max"]=positions.max(axis=0).tolist()
        accessors.append(accessor)
    document={"asset":{"version":"2.0","generator":"Lumo offline meshoptimizer 0.25 guarded fleet LOD"},
        "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"geometry_0","mesh":0}],
        "meshes":[{"name":"geometry_0","primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"indices":3,"mode":4}]}],
        "buffers":[{"byteLength":len(binary)}],"bufferViews":views,"accessors":accessors}
    encoded=json.dumps(document,separators=(",",":")).encode()
    encoded+=b" "*((-len(encoded))%4)
    raw=struct.pack("<4sII",b"glTF",2,28+len(encoded)+len(binary))+struct.pack("<II",len(encoded),0x4e4f534a)+encoded+struct.pack("<II",len(binary),0x004e4942)+binary
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(raw)
    return {"sha256":hashlib.sha256(raw).hexdigest(),"bytes":len(raw),"triangles":len(indices)//3,"vertices":len(positions)}

