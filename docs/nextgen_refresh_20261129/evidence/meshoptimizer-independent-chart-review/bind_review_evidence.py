#!/usr/bin/env python3
"""Bind the independent observed review to exact inputs; no product writes."""
import datetime, hashlib, json, subprocess, sys
from pathlib import Path
from fractions import Fraction
import numpy as np
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
OUT=BASE/"independent-review"
sys.path.insert(0,str(BASE))
import strict_probe as p

def gitsha(raw):return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
def identity(path):
 raw=path.read_bytes()
 return {"path":str(path),"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),"git_blob":gitsha(raw)}
data=json.loads((OUT/"source-uv-overlap.json").read_text())
assetroot=Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project")
manifest=assetroot/"assets/kart/production/meshy/manifest.json"
manifest_id=identity(manifest)
assert manifest_id["sha256"]=="763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31"
entries={e["id"]:e for e in json.loads(manifest.read_text())["vehicles"]}
assert set(entries)=={r["model"] for r in data["results"]} and len(entries)==14
for result in data["results"]:
 entry=entries[result["model"]]
 actual=identity(assetroot/entry["path"])
 assert actual["sha256"]==entry["sha256"]==result["source_sha256"] and actual["bytes"]==entry["bytes"]
 result["source_bytes"]=actual["bytes"]
 result["manifest_sha256_match"]=True

# Confirm the only nonzero observed source overlap with exact rational arithmetic.
phantom=next(r for r in data["results"] if r["model"]=="phantom")
assert phantom["positive_area_overlap_pairs"]==1
source,positions,uv,indices,locks=p.read_source(assetroot/entries["phantom"]["path"])
parents=list(range(len(positions)))
def root(vertex):
 vertex=int(vertex)
 while parents[vertex]!=vertex:
  parents[vertex]=parents[parents[vertex]];vertex=parents[vertex]
 return vertex
for a,b,c in indices.reshape(-1,3):
 ra,rb,rc=root(a),root(b),root(c);parents[rb]=ra;parents[rc]=ra
charts={}
for t in indices.reshape(-1,3):
 poly=uv[t].astype(np.float64)
 key=tuple(sorted(tuple(v) for v in poly))
 charts.setdefault(root(t[0]),{})[key]=poly
issue=phantom["examples"][0]
polygons=list(charts[issue["chart"]].values())
a,b=(polygons[i] for i in issue["chart_face_indices"])
poly=[tuple(Fraction(float(v)) for v in pt) for pt in a]
clip=[tuple(Fraction(float(v)) for v in pt) for pt in b]
for i in range(3):
 ca,cb=clip[i],clip[(i+1)%3]
 ex,ey=cb[0]-ca[0],cb[1]-ca[1]
 result=[]
 prev=poly[-1]
 dp=ex*(prev[1]-ca[1])-ey*(prev[0]-ca[0])
 for cur in poly:
  dc=ex*(cur[1]-ca[1])-ey*(cur[0]-ca[0])
  if (dp<=0)!=(dc<=0):
   t=dp/(dp-dc)
   result.append((prev[0]+t*(cur[0]-prev[0]),prev[1]+t*(cur[1]-prev[1])))
  if dc<=0:result.append(cur)
  prev=cur;dp=dc
 poly=result
 assert poly
exact=abs(sum(poly[i][0]*poly[(i+1)%len(poly)][1]-poly[(i+1)%len(poly)][0]*poly[i][1] for i in range(len(poly))))/2
assert exact>0
phantom["exact_rational_overlap_confirmation"]={"fraction":str(exact),"uv_area":float(exact),
 "source_triangles_uv":[a.tolist(),b.tolist()],
 "scope":"A tiny existing Phantom source overlap is real, not floating-point clipping noise. The other 13 sources had no overlap above the declared threshold; not a universal exact-zero proof."}
data["schema_version"]=1
data["observed_at_utc"]=datetime.datetime.now(datetime.timezone.utc).isoformat()
data["source_manifest"]=manifest_id
data["summary"]={"models":len(entries),"source_triangles":sum(r["source_triangles"] for r in data["results"]),
 "tested_broad_phase_pairs":sum(r["broad_phase_triangle_pairs"] for r in data["results"]),
 "sources_with_no_overlap_above_threshold":sum(r["positive_area_overlap_pairs"]==0 for r in data["results"]),
 "sources_with_existing_overlap":["phantom"],"not_a_lod_acceptance":True}
data["review_dependencies"]=[identity(f) for f in [BASE/"strict_probe.py",BASE/"chart_coverage_probe.py",OUT/"source_uv_overlap.py"]]
(OUT/"source-uv-overlap-bound.json").write_text(json.dumps(data,indent=2)+"\n")

sourcefile=BASE/"meshopt/simplifier.chart.cpp"
assert identity(sourcefile)["git_blob"]=="a998181212f12711f1ef6100ea6bbfe2ab02b6ab"
cmd=["g++","-std=c++11","-O2","-I",str(BASE/"meshopt"),str(OUT/"chart_boundary_fixture.cpp"),str(BASE/"meshopt/allocator.cpp"),"-o",str(OUT/"chart_boundary_fixture")]
compiled=subprocess.run(cmd,capture_output=True,text=True)
assert compiled.returncode==0,compiled.stderr
ran=subprocess.run([str(OUT/"chart_boundary_fixture")],capture_output=True,text=True)
assert ran.returncode==0 and "PASS checks=9" in ran.stdout,ran.stdout+ran.stderr
helper={"observed_at_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"scope":"Actual compiled helper behavior on nine synthetic fixtures; no LOD or renderer acceptance",
 "compile":{"argv":cmd,"returncode":compiled.returncode,"stdout":compiled.stdout,"stderr":compiled.stderr},
 "run":{"returncode":ran.returncode,"stdout":ran.stdout,"stderr":ran.stderr},
 "inputs":[identity(f) for f in [sourcefile,BASE/"meshopt/meshoptimizer.h",BASE/"meshopt/allocator.cpp",OUT/"chart_boundary_fixture.cpp"]],
 "output_executable":identity(OUT/"chart_boundary_fixture")}
(OUT/"chart-boundary-fixtures.json").write_text(json.dumps(helper,indent=2)+"\n")
print(json.dumps({"overlap_summary":data["summary"],"phantom_exact":phantom["exact_rational_overlap_confirmation"],"helper_returncode":ran.returncode,"helper_stdout":ran.stdout},indent=2))

