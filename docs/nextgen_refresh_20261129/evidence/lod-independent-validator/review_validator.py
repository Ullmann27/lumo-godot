#!/usr/bin/env python3
"""Bounded independent contract probes; never changes product inputs."""
from __future__ import annotations
import argparse, hashlib, importlib.util, json, math, shutil, struct, tempfile
from collections import Counter
from pathlib import Path
from types import SimpleNamespace

REPO=Path("/workspace/scratch/9cef84347a83/lumo-fleet-integration/lumo-godot")
SOURCE=Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project/assets/kart/production/meshy/glider.glb")
CANDIDATE=Path("/tmp/lumo-original-atlas-stop-table-syfr2jbs/glider_8814_shared_normals.glb")
EXPECTED_SOURCE="7bfd4d5358f84d9648dd920c3ff30bbdb2655814f91b67ce9f70fe5aff888000"
EXPECTED_CANDIDATE="2372a8194e521e31309b59e11cfb471957e636d701d579cb57ea65ff2c6777a7"

def binding(path):
    raw=path.read_bytes()
    return {"path":str(path),"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
            "git_blob":hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()}

def load(path,name):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module

def write_glb(path,positions,normals,uvs,indices):
    chunks=[];views=[];accessors=[];offset=0
    for values,width,code,kind,component in [
        (positions,3,"f","VEC3",5126),(normals,3,"f","VEC3",5126),
        (uvs,2,"f","VEC2",5126),([(i,) for i in indices],1,"I","SCALAR",5125)]:
        raw=b"".join(struct.pack("<"+code*width,*v) for v in values)
        views.append({"buffer":0,"byteOffset":offset,"byteLength":len(raw)})
        accessor={"bufferView":len(views)-1,"componentType":component,"count":len(values),"type":kind}
        if not accessors:
            accessor.update(min=[min(p[a] for p in positions) for a in range(3)],
                            max=[max(p[a] for p in positions) for a in range(3)])
        accessors.append(accessor);chunks.append(raw);offset+=len(raw)
    binary=b"".join(chunks)
    document={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],
        "nodes":[{"mesh":0}],"meshes":[{"primitives":[{
        "attributes":{"POSITION":0,"NORMAL":1,"TEXCOORD_0":2},"indices":3,"mode":4}]}],
        "buffers":[{"byteLength":len(binary)}],"bufferViews":views,"accessors":accessors}
    data=json.dumps(document,separators=(",",":")).encode()
    data+=b" "*(-len(data)%4)
    raw=struct.pack("<4sII",b"glTF",2,28+len(data)+len(binary))
    raw+=struct.pack("<I4s",len(data),b"JSON")+data+struct.pack("<I4s",len(binary),b"BIN\0")+binary
    path.write_bytes(raw)
    path.with_suffix(".glb.import").write_text("[params]\nmeshes/generate_lods=false\nanimation/import=false\n")

def vector_normal(a,b,c):
    ab=tuple(y-x for x,y in zip(a,b));ac=tuple(y-x for x,y in zip(a,c))
    cross=(ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0])
    length=math.sqrt(sum(v*v for v in cross))
    return tuple(v/length for v in cross)

parser=argparse.ArgumentParser()
parser.add_argument("--expected-validator",required=True)
parser.add_argument("--expected-quality",required=True)
parser.add_argument("--report",type=Path,required=True)
args=parser.parse_args()
inputs={}
for name,expected in [("validate_meshy_lods.py",args.expected_validator),
                      ("meshy_lod_quality.py",args.expected_quality)]:
    path=REPO/"tools/art"/name
    inputs[name]=binding(path)
    assert inputs[name]["git_blob"]==expected,(name,inputs[name]["git_blob"],expected)
assert binding(SOURCE)["sha256"]==EXPECTED_SOURCE
assert binding(CANDIDATE)["sha256"]==EXPECTED_CANDIDATE
results=[]
counterexample={}
with tempfile.TemporaryDirectory(prefix="lumo-validator-probes-",dir="/tmp") as temp:
    work=Path(temp)
    # Freeze the two exact reviewed files independently of any later coordinated edit.
    for name in inputs:
        shutil.copyfile(REPO/"tools/art"/name,work/name)
        assert binding(work/name)["git_blob"]==inputs[name]["git_blob"]
    validator=load(work/"validate_meshy_lods.py","independent_validator_under_review")
    quality=load(work/"meshy_lod_quality.py","independent_quality_under_review")
    source=validator.Geometry(SOURCE);candidate=validator.Geometry(CANDIDATE)
    source_topology=validator.topology(source)
    source_charts=validator.OriginalCharts(source)

    def case(name,function,expected_error=None):
        try:
            observed=function()
        except Exception as error:
            good=expected_error is not None and isinstance(error,ValueError) and expected_error in str(error)
            results.append({"name":name,"result":"PASS" if good else "FAIL",
                "expected_error_contains":expected_error,"observed_error":str(error),
                "error_type":type(error).__name__})
        else:
            good=expected_error is None
            results.append({"name":name,"result":"PASS" if good else "FAIL",
                "expected_error_contains":expected_error,"unexpectedly_accepted":not good,
                "observed":observed})

    def probe_binary(name,normals=None,indices=None):
        path=work/(name+".glb")
        write_glb(path,candidate.positions,normals or candidate.normals,candidate.uvs,
                  indices or candidate.indices)
        geometry=validator.Geometry(path)
        entry={"path":path.name,"sha256":hashlib.sha256(geometry.raw).hexdigest(),
               "bytes":len(geometry.raw),"triangles":geometry.triangles,
               "vertices":len(geometry.positions),"triangle_budget_proposal":12500}
        result=validator.validate_derivative(source,path,entry,12500,source_topology,source_charts)
        return {"triangles":result["triangles"],"vertices":result["vertices"],
                "final_geometry_normals":result["final_geometry_normals"],
                "topology":result["topology"],
                "outside_uv_area":result["original_chart_coverage"]["outside_uv_area_roundoff_sum"]}

    case("known Glider8814 geometry passes independent binary contracts",
         lambda:probe_binary("valid_glider"))
    flipped=list(candidate.indices);flipped[:3]=[flipped[0],flipped[2],flipped[1]]
    case("reject clockwise-to-counterclockwise UV triangle flip",
         lambda:probe_binary("uv_flip",indices=flipped),"Derived UV triangle inverted")
    counts=Counter(candidate.indices)
    removable=next(i for i in range(0,len(candidate.indices),3)
                   if all(counts[v]>1 for v in candidate.indices[i:i+3]))
    hole=candidate.indices[:removable]+candidate.indices[removable+3:]
    case("reject a new hole with all vertices still referenced",
         lambda:probe_binary("new_hole",indices=hole),"Source boundary set changed")
    edge_count=Counter()
    for i in range(0,len(candidate.indices),3):
        tri=[candidate.positions[v] for v in candidate.indices[i:i+3]]
        edge_count.update(tuple(sorted((tri[c],tri[(c+1)%3]))) for c in range(3))
    interior=next(i for i in range(0,len(candidate.indices),3)
        if all(edge_count[tuple(sorted((candidate.positions[candidate.indices[i+c]],
                candidate.positions[candidate.indices[i+(c+1)%3]])))]==2 for c in range(3)))
    duplicate=candidate.indices+candidate.indices[interior:interior+3]
    case("reject an added duplicate face and its new nonmanifold edges",
         lambda:probe_binary("duplicate_face",indices=duplicate),"Source nonmanifold set changed")
    face_offset,corner=next((i,v) for i in range(0,len(candidate.indices),3)
        for v in candidate.indices[i:i+3] if counts[v]==1)
    face=vector_normal(*(candidate.positions[v] for v in candidate.indices[face_offset:face_offset+3]))
    wrong_normals=list(candidate.normals);wrong_normals[corner]=tuple(-v for v in face)
    case("reject opposite final normal on an actual singleton corner",
         lambda:probe_binary("opposed_normal",normals=wrong_normals),"Final corner normal exceeds")
    axis=min(range(3),key=lambda j:abs(face[j]))
    basis=tuple(1. if j==axis else 0. for j in range(3))
    tangent=(face[1]*basis[2]-face[2]*basis[1],face[2]*basis[0]-face[0]*basis[2],face[0]*basis[1]-face[1]*basis[0])
    length=math.sqrt(sum(x*x for x in tangent));tangent=tuple(x/length for x in tangent)
    angle=math.radians(45.04)
    inflated=list(candidate.normals)
    inflated[corner]=tuple(1.0009*(math.cos(angle)*a+math.sin(angle)*b) for a,b in zip(face,tangent))
    counterexample={"candidate_face":face_offset//3,"singleton_vertex":corner,
        "requested_angle_degrees":45.04,"requested_normal_length":1.0009,
        "stored_float32_normal":struct.unpack("<3f",struct.pack("<3f",*inflated[corner])),
        "existing_outer_length_error_limit":.001,
        "unchanged_required_normalized_dot":math.cos(math.pi/4)-1e-6}
    case("reject over-cone normal despite allowed small length error",
         lambda:probe_binary("inflated_normal",normals=inflated),"Final corner normal exceeds")

    uv=[(0.,0.),(0.,2.),(1.,2.),(1.,1.),(2.,1.),(2.,0.)]
    positions=[(u,v,0.) for u,v in uv]
    original=SimpleNamespace(positions=positions,uvs=uv,indices=[0,1,3,1,2,3,0,3,5,3,4,5])
    charts=quality.OriginalCharts(original)
    def subset(ids):
        return SimpleNamespace(positions=[positions[v] for v in ids],
            uvs=[uv[v] for v in ids],indices=[0,1,2])
    case("accept an original clockwise triangle in a concave L-shaped chart",
         lambda:charts.validate(subset([0,1,3])))
    case("reject new concave-chart coverage outside original triangles",
         lambda:charts.validate(subset([1,2,4])),"extends its original chart")
    altered=subset([0,1,3]);altered.uvs[0]=(.01,0.)
    case("reject an inexact original POSITION plus UV pair",
         lambda:charts.validate(altered),"not an exact original corner")

    manifest_root=work/"manifest_contract"
    original_manifest=(REPO/validator.SOURCE_MANIFEST).read_bytes()
    target=manifest_root/validator.SOURCE_MANIFEST;target.parent.mkdir(parents=True);target.write_bytes(original_manifest)
    lods=manifest_root/validator.LOD_DIRECTORY;lods.mkdir(parents=True)
    def manifest_probe(data):
        (lods/"manifest.json").write_text(json.dumps(data))
        return validator.validate(manifest_root)
    case("reject historical8000/3000 manifest caps",
         lambda:manifest_probe({"contract":{"lod_triangle_budget_proposals":{"1":8000,"2":3000}}}),
         "fixed approved 14000/12500 caps")
    sources=json.loads(original_manifest)["vehicles"]
    case("reject an incomplete thirteen-family manifest before asset traversal",
         lambda:manifest_probe({"contract":{"lod_triangle_budget_proposals":{"1":14000,"2":12500}},
             "status":"geometry_validated_renderer_comparison_pending",
             "vehicles":[{"id":v["id"]} for v in sources[:13]]}),
         "Expected fourteen vehicle families")

report={"schema_version":1,"result":"PASS" if all(x["result"]=="PASS" for x in results) else "FAIL",
    "scope":"Eleven bounded independent cases for known binary geometry/UV/topology/normal/budget risks; no complete fleet, renderer, Godot or Flutter acceptance and no product mutations.",
    "source_files":inputs,"source":binding(SOURCE),"candidate":binding(CANDIDATE),
    "checks":results,"normal_length_counterexample":counterexample,"script":binding(Path(__file__)),
    "static_review":{"stdlib_only":True,"no_simplifier_or_normal_generator_imported":True,
        "hard_caps_not_from_manifest":True,"exact_14_families_and_28_files_required":True,
        "strict_triangle_and_vertex_order_required":True,
        "source_overlap_limit":"Existing certified Phantom overlap is documented separately; clipped-area sums do not constitute a general UV polygon-union proof.",
        "spatial_scope":"This validator does not certify global self-intersection absence or maximum surface distance. The independent source-bound spatial evidence remains separate."}}
args.report.parent.mkdir(parents=True,exist_ok=True)
args.report.write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps({"result":report["result"],"checks":[{"name":x["name"],"result":x["result"],
    "error":x.get("observed_error"),"unexpectedly_accepted":x.get("unexpectedly_accepted")} for x in results],
    "counterexample":counterexample,"report":str(args.report)},indent=2))
raise SystemExit(0 if report["result"]=="PASS" else 1)
