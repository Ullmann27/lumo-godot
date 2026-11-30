#!/usr/bin/env python3
"""Read actual original GLB Root/Pelvis animation channels without an engine."""
import hashlib,json,struct
from pathlib import Path

ROOT=Path("/workspace/scratch/a419059a55eb/lumo-native-current")
GLB=ROOT/"assets/characters/lumo_facial/Lumo-Facial-Mobile.glb"
CAPTURE=Path("/workspace/scratch/a419059a55eb/lumo-profile-candidate-20261130/evidence/original27-renderarrays/captures.json")
OUT=Path("/run/lumo-kupferpfeil-seat-binding-20261130/root-channel-inspection.json")
raw=GLB.read_bytes()
if hashlib.sha256(raw).hexdigest()!="e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524":raise ValueError("Original facial GLB changed")
if raw[:4]!=b"glTF" or struct.unpack_from("<II",raw,4)!=(2,len(raw)):raise ValueError("Invalid GLB")
offset=12;gltf=None;binary=None
while offset<len(raw):
 length,kind=struct.unpack_from("<II",raw,offset);chunk=raw[offset+8:offset+8+length];offset+=8+length
 if kind==0x4e4f534a:gltf=json.loads(chunk)
 elif kind==0x004e4942:binary=chunk
if gltf is None or binary is None:raise ValueError("Missing original GLB chunk")
def values(index):
 a=gltf["accessors"][index]
 if "sparse" in a or a["componentType"]!=5126:raise ValueError("Unsupported source accessor")
 widths={"SCALAR":1,"VEC3":3,"VEC4":4};width=widths[a["type"]]
 view=gltf["bufferViews"][a["bufferView"]]
 start=view.get("byteOffset",0)+a.get("byteOffset",0);stride=view.get("byteStride",width*4)
 return [list(struct.unpack_from("<"+"f"*width,binary,start+i*stride)) for i in range(a["count"])]
doc=json.loads(CAPTURE.read_bytes())
if hashlib.sha256(CAPTURE.read_bytes()).hexdigest()!="955fbe1687a05b5e091f7355bf39ab1829acfbfa68364b29226a459fa4dc1aa7":raise ValueError("Original capture changed")
samples=[{k:v for k,v in row.items() if k in ("key","phase","lod","clip","clip_seconds","driver_airborne","sprung_transform")} for row in doc["samples"] if row["lod"]==0]
times={r["phase"]:r["clip_seconds"] for r in samples}
tracks=[]
for animation in gltf["animations"]:
 if animation["name"] not in ("kart_seated","celebrate","greeting_wave","agree_nod"):continue
 for channel in animation["channels"]:
  node=gltf["nodes"][channel["target"]["node"]]
  if node.get("name") not in ("Root","Pelvis"):continue
  sampler=animation["samplers"][channel["sampler"]]
  row={"animation":animation["name"],"node":node["name"],"node_index":channel["target"]["node"],"target":channel["target"]["path"],"interpolation":sampler.get("interpolation","LINEAR"),"times":[v[0] for v in values(sampler["input"])],"values":values(sampler["output"])}
  tracks.append(row)
nodes=[{"index":i,**n} for i,n in enumerate(gltf["nodes"]) if n.get("name") in ("Root","Pelvis","SmartRigArmature")]
parents={child:i for i,n in enumerate(gltf["nodes"]) for child in n.get("children",[])}
for node in nodes:
 chain=[];parent=parents.get(node["index"])
 while parent is not None:chain.append({"index":parent,**gltf["nodes"][parent]});parent=parents.get(parent)
 node["parent_chain"]=chain
result={"status":"READ_ONLY_ORIGINAL_GLB_CHANNEL_INSPECTION","source_glb_sha256":hashlib.sha256(raw).hexdigest(),"source_glb_bytes":len(raw),"source_capture_sha256":hashlib.sha256(CAPTURE.read_bytes()).hexdigest(),"captured_phase_metadata":samples,"original_node_transforms":nodes,"tracks":tracks,"animation_names":[a["name"] for a in gltf["animations"]],"new_engine_run":False,"models_or_poses_changed":False}
OUT.parent.mkdir(parents=True,exist_ok=True)
with OUT.open("x") as f:json.dump(result,f,indent=2);f.write("\n")
print(json.dumps({"output":str(OUT),"phase_times":times,"nodes":nodes,"tracks":[{"animation":t["animation"],"node":t["node"],"target":t["target"],"keys":len(t["times"]),"time_range":[min(t["times"]),max(t["times"])],"first":t["values"][0],"min":[min(v[i] for v in t["values"]) for i in range(len(t["values"][0]))],"max":[max(v[i] for v in t["values"]) for i in range(len(t["values"][0]))]} for t in tracks]},indent=2))

