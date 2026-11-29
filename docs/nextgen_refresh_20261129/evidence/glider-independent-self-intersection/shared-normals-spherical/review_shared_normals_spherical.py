#!/usr/bin/env python3
"""Independent bounded review of the final spherical normal-fan adjustment."""
from __future__ import annotations
from pathlib import Path
import hashlib, importlib.util, json, math
from collections import defaultdict
import numpy as np

BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
OUT=BASE/"independent-geometry-review"
HELPER=BASE/"shared_final_normals.py"
READER=Path("/workspace/scratch/9cef84347a83/lumo-fleet-integration/lumo-godot/tools/art/validate_meshy_lods.py")
BEFORE=BASE/"glider-original-atlas-spatial-prototype/glider_original_atlas_e0.002_w0.01_8814.glb"
AFTER=Path("/tmp/lumo-original-atlas-stop-table-syfr2jbs/glider_8814_shared_normals.glb")
SOURCE=Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project/assets/kart/production/meshy/glider.glb")
EXPECTED={"helper_blob":"ecf60f0b5bbcaf93eac76c53ba888e97763dfef9",
          "before":"b050b38fbee5f30ac790a14d136fc780012ddeaefeb309202e2024c6fb412f64",
          "after":"2372a8194e521e31309b59e11cfb471957e636d701d579cb57ea65ff2c6777a7",
          "source":"7bfd4d5358f84d9648dd920c3ff30bbdb2655814f91b67ce9f70fe5aff888000"}

def load(path,name):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module

def identity(path):
    raw=path.read_bytes()
    return {"path":str(path),"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
            "git_blob":hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()}

assert identity(HELPER)["git_blob"]==EXPECTED["helper_blob"]
helper=load(HELPER,"reviewed_normal_helper")
reader=load(READER,"independent_binary_geometry_reader")

def arrays(g):
    return (np.asarray(g.positions,dtype=np.float32),np.asarray(g.normals,dtype=np.float32),
            np.asarray(g.uvs,dtype=np.float32),np.asarray(g.indices,dtype=np.uint32))

def metrics(positions,normals,indices):
    ids=indices.reshape(-1,3)
    corners=positions[ids].astype(np.float64)
    cross=np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    lengths=np.linalg.norm(cross,axis=1)
    assert np.all(np.isfinite(lengths)) and np.all(lengths>0)
    faces=cross/lengths[:,None]
    normal_lengths=np.linalg.norm(normals.astype(np.float64),axis=1)
    assert np.all(np.isfinite(normal_lengths)) and np.all(normal_lengths>0)
    unit_error=float(np.max(np.abs(normal_lengths-1.0)))
    assert unit_error<=1e-6
    raw_dot=np.sum(faces[:,None,:]*normals[ids].astype(np.float64),axis=2)
    unit_dot=raw_dot/normal_lengths[ids]
    assert np.all(raw_dot>=math.cos(math.pi/4)-1e-6)
    return {"triangles":len(ids),"vertices":len(positions),"maximum_normal_length_error":unit_error,
            "minimum_face_corner_normal_dot":float(raw_dot.min()),
            "maximum_face_corner_angle_degrees":float(np.rad2deg(np.arccos(np.clip(unit_dot,-1,1))).max())}

fixture_results=[]
def fixture(name,positions,uvs,indices,check):
    positions=np.asarray(positions,dtype=np.float32)
    uvs=np.asarray(uvs,dtype=np.float32)
    indices=np.asarray(indices,dtype=np.uint32)
    result=helper.geometry_normals(positions,uvs,indices)
    p,n,u,i,m=result
    assert p[i].tobytes()==positions[indices].tobytes()
    assert u[i].tobytes()==uvs[indices].tobytes()
    observed=metrics(p,n,i)
    check(result)
    fixture_results.append({"name":name,"result":"PASS","metrics":observed})
    return result

def require(condition):
    if not condition:raise AssertionError("Independent fixture expectation failed")

positions=[[0,0,0],[1,0,0],[1,1,0],[0,0,0],[1,1,0],[0,1,0]]
uvs=[[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]
fixture("remove redundant old-normal vertex splits on planar connected quad",
        positions,uvs,[0,1,2,3,4,5],
        lambda r:require(len(r[0])==4 and r[3][0]==r[3][3] and r[3][2]==r[3][4]))
seam_uvs=np.asarray(uvs,dtype=np.float32);seam_uvs[3:]+=[2,0]
fixture("preserve distinct UV coordinates across a geometric seam",
        positions,seam_uvs,[0,1,2,3,4,5],
        lambda r:require(len(r[0])==6 and r[3][0]!=r[3][3] and r[3][2]!=r[3][4]))
fixture("preserve ninety-degree hard edge",
        [[0,0,0],[1,0,0],[0,1,0],[0,0,1]],[[0,0],[1,0],[0,1],[0,2]],[0,1,2,1,0,3],
        lambda r:require(len(r[0])==6 and r[3][0]!=r[3][4] and r[3][1]!=r[3][3]))
angles=np.deg2rad([-20.0,0.0,20.0])
p=[[0,0,0],[1,0,0]]+[[0.5,float(np.cos(a)),float(np.sin(a))] for a in angles]
u=[[0,0],[1,0]]+[[0.5,float(j+1)] for j in range(3)]
result=fixture("do not average across an edge shared by three faces",
        p,u,[0,1,2,0,1,3,0,1,4],
        lambda r:require(len(r[0])==9 and len(set(int(r[3][j]) for j in [0,3,6]))==3))
for face,a in enumerate(angles):
    expected=np.asarray([0,-np.sin(a),np.cos(a)])
    assert np.max(np.abs(result[1][result[3].reshape(-1,3)[face]]-expected))<1e-6
angle=math.radians(30)
fixture("do not average disconnected fans touching only at a vertex",
        [[0,0,0],[1,0,0],[0,1,0],[-1,0,0],[0,-math.cos(angle),-math.sin(angle)]],
        [[0,0],[1,0],[0,1],[-1,0],[0,-1]],[0,1,2,0,3,4],
        lambda r:require(len(r[0])==6 and r[3][0]!=r[3][3]))
segments=12
ring=[[math.cos(2*math.pi*j/segments),math.sin(2*math.pi*j/segments),0] for j in range(segments)]
p=[[0,0,1.5]]+ring
u=[[0.5,0.5]]+[[0.5+x*.5,0.5+y*.5] for x,y,z in ring]
ids=[v for j in range(segments) for v in [0,j+1,(j+1)%segments+1]]
fixture("subdivide connected cone when a single normal exceeds the face bound",
        p,u,ids,
        lambda r:require(r[4]["components_requiring_bounded_subdivision"]>0
                         and len(set(int(x) for x in r[3][::3]))>1))
for name,p in [
    ("reject zero-area triangle",[[0,0,0],[1,0,0],[2,0,0]]),
    ("reject nonfinite triangle",[[0,0,0],[1,0,0],[0,float("nan"),0]])
]:
    try:helper.geometry_normals(np.asarray(p,np.float32),np.asarray([[0,0],[1,0],[0,1]],np.float32),np.asarray([0,1,2],np.uint32))
    except ValueError:fixture_results.append({"name":name,"result":"PASS"})
    else:raise AssertionError("Invalid geometry was accepted: "+name)


# A 70-degree pair can share the 35-degree bisector even when the
# corner-angle-weighted average is biased outside the unchanged 45-degree cone.
angle=math.radians(70)
radius=0.5*math.tan(math.radians(2))
fixture("share a feasible seventy-degree pair with strongly unequal corner weights",
        [[0,0,0],[1,0,0],[0,1,0],[0.5,-radius*math.cos(angle),radius*math.sin(angle)]],
        [[0,0],[1,0],[0,1],[0.5,-0.02]],[0,1,2,1,0,3],
        lambda r:require(len(r[0])==4 and r[3][0]==r[3][4] and r[3][1]==r[3][3]
                         and r[4]["feasible_spherical_cap_fallbacks"]>=2))

for path,key in [(BEFORE,"before"),(AFTER,"after"),(SOURCE,"source")]:
    assert identity(path)["sha256"]==EXPECTED[key]
before=reader.Geometry(BEFORE);after=reader.Geometry(AFTER);source=reader.Geometry(SOURCE)
bp,bn,bu,bi=arrays(before);ap,an,au,ai=arrays(after)
assert bp[bi].tobytes()==ap[ai].tobytes()
assert bu[bi].tobytes()==au[ai].tobytes()
assert len(bi)==len(ai)==8814*3
assert len(ap)==10542<len(source.positions)==13973<len(bp)==14470
rp,rn,ru,ri,rm=helper.geometry_normals(bp,bu,bi)
for actual,expected in [(rp,ap),(rn,an),(ru,au),(ri,ai)]:
    assert actual.tobytes()==expected.tobytes()
report={
    "schema_version":1,"result":"PASS",
    "scope":"Independent source review, the same eight synthetic behavior fixtures plus one unequal-weight seventy-degree shared-normal fixture, exact binary geometry/UV invariance and independent final normal/vertex checks for one Glider8814 candidate. Not a full fleet, renderer, Godot import, APK or performance acceptance.",
    "inputs":{key:identity(path) for key,path in [("helper",HELPER),("reader",READER),("before",BEFORE),("after",AFTER),("source",SOURCE)]},
    "synthetic_behavior_checks":fixture_results,
    "raw_vertex_counts":{"original":len(source.positions),"previous_candidate":len(bp),"shared_normal_candidate":len(ap)},
    "actual_candidate_metrics":metrics(ap,an,ai),
    "ordered_triangle_position_corners_byte_identical":True,
    "ordered_triangle_uv_corners_byte_identical":True,
    "helper_reproduction_arrays_byte_identical":True,
    "geometric_evidence_transfer":{
        "prior_8814_probe_manifest_blob":"992d6e79c6867ddd8bbda36dcbd331318136601b",
        "prior_8814_probe_result_blob":"5de610acfbd31fb92b137029f4d5b7bdcea9a757",
        "reason":"Both ordered position and UV triangle corners are byte-identical. The previous 578 rays, 569 eligible references, and 512 area samples per direction therefore bind unchanged geometry; this review does not falsely claim those probes were rerun.",
        "shading_acceptance":"The shading normals changed. A new actual rendered observation remains a separate acceptance item."
    },
    "review_findings":[
        "Normal values are derived from final geometry rather than retained old corner normals.",
        "Reviewed change from helper48599dff to ecf60f0b: acute adjacency, explicitly feasible spherical cap fallback, and deterministic connected path/cycle partitioning by UV vertex cost.",
        "Fans are disjoint and connected through exactly-two-face edges strictly below90degrees. Right/obtuse, nonmanifold and point-only contacts remain separated; the final face-normal cone stays45degrees.",
        "Connected fan subdivision rechecks every included face against an actual feasible common normal. The angle-weighted normal is preferred; one/two/three-face support candidates are evaluated when necessary.",
        "Output keys retain exact POSITION and UV values, deduplicating only an identical final normal as well.",
        "All actual candidate face-corner dot products meet the unchanged cos45 minus1e-6 float32 final-write guard; exact reported angles and unit-length error are retained below.",
        "Raw shell vertex count now decreases relative to the original. Actual imported ArrayMesh counts and the strict LOD0-to-LOD1-to-LOD2 tests remain required."
    ],
    "script":identity(Path(__file__))
}
output=OUT/"shared-normal-spherical-independent-review.json"
output.write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps({k:report[k] for k in ["result","raw_vertex_counts","actual_candidate_metrics","ordered_triangle_position_corners_byte_identical","ordered_triangle_uv_corners_byte_identical","helper_reproduction_arrays_byte_identical"]},indent=2))
print("Nine behavior fixtures: PASS. Report: "+str(output))

