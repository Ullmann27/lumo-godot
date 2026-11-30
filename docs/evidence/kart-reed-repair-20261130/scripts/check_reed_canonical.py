"""Inspect actual Float32 GLB buffers with the unchanged canonical component checker."""
from pathlib import Path
import hashlib, importlib.util, json, math, struct
from mathutils import Vector

ROOT=Path("/workspace/scratch/a419059a55eb/lumo-profile-candidate-20261130/evidence")
VERIFIER=Path("/workspace/scratch/a419059a55eb/lumo-native-current/tools/lumo_kart_art/review/verify_tail_fleet.py")
assert hashlib.sha256(VERIFIER.read_bytes()).hexdigest()=="2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c"
spec=importlib.util.spec_from_file_location("unchanged_tail_verifier",VERIFIER)
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)

def glb(path):
    data=path.read_bytes()
    magic,version,length=struct.unpack_from("<III",data)
    if magic!=0x46546c67 or version!=2 or length!=len(data):
        raise ValueError("Invalid GLB header")
    chunks={};offset=12
    while offset<len(data):
        count,kind=struct.unpack_from("<II",data,offset)
        if offset+8+count>len(data) or kind in chunks:
            raise ValueError("Invalid GLB chunk")
        chunks[kind]=data[offset+8:offset+8+count];offset+=8+count
    document=json.loads(chunks[0x4e4f534a]);binary=chunks[0x004e4942]
    if len(document["buffers"])!=1 or "uri" in document["buffers"][0]:
        raise ValueError("Unexpected external GLB buffer")
    if "KHR_draco_mesh_compression" in document.get("extensionsUsed",[]):
        raise ValueError("Unexpected Draco compression")
    def accessor(index):
        a=document["accessors"][index]
        if a.get("normalized") or "sparse" in a:
            raise ValueError("Unexpected normalized or sparse data")
        widths={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
        formats={5121:"B",5123:"H",5125:"I",5126:"f"}
        size=widths[a["type"]];fmt="<"+formats[a["componentType"]]*size
        width=struct.calcsize(fmt);v=document["bufferViews"][a["bufferView"]]
        if v["buffer"]!=0:raise ValueError("Unknown buffer")
        stride=v.get("byteStride",width);start=v.get("byteOffset",0)+a.get("byteOffset",0)
        end=start+(a["count"]-1)*stride+width if a["count"] else start
        if stride<width or end>v.get("byteOffset",0)+v["byteLength"] or end>len(binary):
            raise ValueError("Invalid accessor bounds")
        values=[struct.unpack_from(fmt,binary,start+i*stride) for i in range(a["count"])]
        if any(any(not math.isfinite(x) for x in value) for value in values):
            raise ValueError("Non-finite accessor")
        packed=b"".join(struct.pack(fmt,*value) for value in values)
        return values,hashlib.sha256(packed).hexdigest()
    results={};attributes={}
    for node in document["nodes"]:
        if "mesh" not in node:continue
        mesh=document["meshes"][node["mesh"]];points=[];faces=[];primitives=[]
        for primitive in mesh["primitives"]:
            if primitive.get("mode",4)!=4:raise ValueError("Only actual TRIANGLES are supported")
            positions,ph=accessor(primitive["attributes"]["POSITION"])
            indices,ih=accessor(primitive["indices"]);index=[i[0] for i in indices]
            if len(index)%3 or any(type(i)is not int or not 0<=i<len(positions) for i in index):
                raise ValueError("Invalid original triangle indices")
            start=len(points);points.extend(Vector(p) for p in positions)
            faces.extend([start+index[i],start+index[i+1],start+index[i+2]] for i in range(0,len(index),3))
            material=document["materials"][primitive["material"]]["name"]
            attrs={name:accessor(a)[1] for name,a in primitive["attributes"].items()}
            primitives.append({"material":material,"triangles":len(index)//3,"vertices":len(positions),
                               "attribute_sha256":attrs,"index_sha256":ih})
        groups=module.components(points,faces)
        name=node["name"];results[name]={"triangles":len(faces),"vertices":len(points),
              "components":len(groups),"closed_components":sum(g["closed"] for g in groups),
              "open_components":sum(not g["closed"] for g in groups),"surfaces":primitives,
              "node_transform":{k:node[k] for k in ("translation","rotation","scale","matrix") if k in node}}
    return {"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data),
            "materials":document.get("materials",[]),"images":document.get("images",[]),
            "extensionsUsed":document.get("extensionsUsed",[]),"meshes":results}


ORIGINAL = ROOT / "original-kupferpfeil.glb"
CANDIDATE = Path("/run/lumo-kupferpfeil-reed-transfer-guarded-20261130/kupferpfeil-reed-lod2-candidate.glb")
OUT = CANDIDATE.parent
all_models = {"original": glb(ORIGINAL), "candidate": glb(CANDIDATE)}
a, b = all_models["original"], all_models["candidate"]
checks=[]
def check(value, message):
    checks.append({"condition":message,"passed":bool(value)})
check(a["meshes"]["LOD2"]["open_components"]==7, "Original RED has exactly seven open LOD2 components")
check(all(v["open_components"]==0 for v in b["meshes"].values()), "Candidate GREEN has zero open components in all original meshes")
check(a["materials"]==b["materials"] and a["images"]==b["images"], "All material and image definitions unchanged")
for name in a["meshes"]:
    check(a["meshes"][name]["node_transform"]==b["meshes"][name]["node_transform"], name+" node transform unchanged")
    if name!="LOD2":
        check(a["meshes"][name]["surfaces"]==b["meshes"][name]["surfaces"], name+" all original vertex and index attributes unchanged")
    else:
        before={p["material"]:p for p in a["meshes"][name]["surfaces"]}
        after={p["material"]:p for p in b["meshes"][name]["surfaces"]}
        check(before.keys()==after.keys(), "All original LOD2 material surfaces retained")
        check(all(before[k]==after[k] for k in before if k!="BrushedAluminium"), "Seven untouched LOD2 material surfaces byte-exact")
        check(b["meshes"][name]["triangles"]==2624, "Only the explicit +70 triangle repair budget delta")
report={"status":"PASS" if all(x["passed"] for x in checks) else "FAIL", "scope":"Canonical raw GLB component and preservation test only; no full skin BVH or engine import acceptance",
        "verifier_sha256":hashlib.sha256(VERIFIER.read_bytes()).hexdigest(),"models":all_models,"checks":checks,
        "script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),"godot_import_executed":False,"complete_skin_bvh_executed":False,"production_registered":False}
(OUT/"canonical-raw-check.json").write_text(json.dumps(report,indent=2)+"\n")
print("[ReedCanonical]",report["status"],len(checks),json.dumps({name:{lod:{k:m[k] for k in ["triangles","components","open_components"]} for lod,m in data["meshes"].items()} for name,data in all_models.items()}),flush=True)
if report["status"]!="PASS":raise RuntimeError("Canonical raw repair gate failed")
