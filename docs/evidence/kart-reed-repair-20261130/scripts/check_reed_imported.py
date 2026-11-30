"""Check actual ResourceLoader render arrays using the unchanged component gate."""
from pathlib import Path
import hashlib, importlib.util, json, struct
from mathutils import Vector

ROOT=Path("/run/lumo-kupferpfeil-reed-engine-20261130")
VERIFIER=Path("/workspace/scratch/a419059a55eb/lumo-native-current/tools/lumo_kart_art/review/verify_tail_fleet.py")
EXPECTED="2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c"
if hashlib.sha256(VERIFIER.read_bytes()).hexdigest()!=EXPECTED:raise RuntimeError("Canonical verifier hash differs")
spec=importlib.util.spec_from_file_location("unchanged_tail_verifier",VERIFIER)
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
captures={};components={};checks=[]
def check(value,message):checks.append({"condition":message,"passed":bool(value)})
for label in ["original","candidate"]:
    base=ROOT/label
    capture=json.loads((base/"evidence/resource-loader-capture.json").read_text())
    captures[label]=capture
    check(capture["status"]=="CAPTURE_PASS",label+" actual ResourceLoader capture succeeded")
    check(capture["original_import_profile_sha256"]=="68751bf27a0afc2f792648b45af199a4747168e19cd18a8ad9b1db6ccc4684a8",label+" original import profile byte-exact after fresh import")
    check(capture["helper_sha256"]=="48d1ac5b9a33beb6254f893912dab971497621666204ec13700f182de219307b",label+" unchanged full-surface acquisition helper")
    result={}
    for mesh in capture["meshes"]:
        path=base/mesh["faces_file"].removeprefix("res://")
        raw=path.read_bytes()
        if len(raw)!=mesh["triangle_count"]*36 or hashlib.sha256(raw).hexdigest()!=mesh["faces_sha256"]:
            raise RuntimeError("Captured triangle bytes differ")
        points=[Vector(row) for row in struct.iter_unpack("<fff",raw)]
        faces=[(i,i+1,i+2) for i in range(0,len(points),3)]
        groups=module.components(points,faces)
        result[mesh["name"]]={"triangles":len(faces),"components":len(groups),
                             "open_components":sum(not g["closed"] for g in groups),
                             "faces_sha256":mesh["faces_sha256"]}
    components[label]=result
original,candidate=captures["original"],captures["candidate"]
check(original["nodes"]==candidate["nodes"],"All original runtime node paths, types and transforms unchanged")
check(original["engine"]==candidate["engine"],"Identical exact Godot engine metadata")
check(original["project_sha256"]==candidate["project_sha256"],"Identical minimal import conditions")
check(components["original"]["LOD2"]["open_components"]==7,"Original RED reproduces seven open radiator components after actual import")
check(all(m["open_components"]==0 for m in components["candidate"].values()),"Candidate GREEN all original imported meshes closed")
before={m["name"]:m for m in original["meshes"]};after={m["name"]:m for m in candidate["meshes"]}
for name in before:
    check(len(before[name]["surfaces"])==len(after[name]["surfaces"]),name+" surface count unchanged")
    for a,b in zip(before[name]["surfaces"],after[name]["surfaces"]):
        material=a["material"]["name"]
        check(a["material"]==b["material"],name+"/"+material+" actual material properties unchanged")
        if not (name=="LOD2" and material=="BrushedAluminium"):
            check(a["attributes"]==b["attributes"],name+"/"+material+" all actual array attributes byte-exact")
    if name!="LOD2":check(before[name]["faces_sha256"]==after[name]["faces_sha256"],name+" all actual triangle bytes unchanged")
check(components["candidate"]["LOD2"]["triangles"]==2624,"Actual imported LOD2 has only the explicit +70 triangle delta")
report={"status":"PASS" if all(c["passed"] for c in checks) else "FAIL",
        "scope":"Seven original LOD2 radiator reed closure and unchanged-source preservation after fresh native import. Full driver/seat/BVH and fleet acceptance remain open.",
        "verifier_sha256":EXPECTED,"script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "models":components,"checks":checks,"check_count":len(checks),
        "full_skin_bvh_executed":False,"production_registered":False}
(ROOT/"canonical-import-check.json").write_text(json.dumps(report,indent=2)+"\n")
print("[ReedImportedCanonical]",report["status"],len(checks),json.dumps(components),flush=True)
if report["status"]!="PASS":
    print(json.dumps([c for c in checks if not c["passed"]]),flush=True)
    raise RuntimeError("Imported geometry or preservation gate failed")

