#!/usr/bin/env python3
"""Bounded comparison of four Glider geometries; no renderer or product writes."""
from pathlib import Path
import hashlib, json, time, types
import numpy as np
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
helper=HERE/"glider_geometry_probe.py"
raw=helper.read_bytes()
assert hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()=="6090e88f9ed47c9cd59b6c0e8404943570ff2554"
ns={"__name__":"independent_geometry_functions","__file__":str(helper)}
exec(compile(raw.decode().split('source=data(SOURCE,EXPECTED_SOURCE);')[0],str(helper),"exec"),ns)
data=ns["data"];proper=ns["proper_intersection"];rational=ns["rational_certificate"];trace=ns["trace"]
models=[
 ("original",ns["SOURCE"],ns["EXPECTED_SOURCE"]),
 ("rejected_3k",ns["CANDIDATE"],ns["EXPECTED_CANDIDATE"]),
 ("spatial_error_0.001",BASE/"glider-spatial-prototype/glider_spatial_e0.001_8986.glb","5e3846d3a56923d85102c3e66cee2d70f2f8e436d4721ac3ce93e4a8c178a48c"),
 ("spatial_error_0.002",BASE/"glider-spatial-prototype/glider_spatial_e0.002_4758.glb","18a13e125c85fd25e3f127b2e80ebbdffd083100dca5b6000aec85f027c921ba")
]
witness=json.loads((HERE/"glider-two-witnesses.json").read_text())
extent=witness["source_extent"];eps=extent*1e-10
regions=[]
for pair in witness["candidate_triangle_pairs"]:
 points=np.asarray(pair["triangles"]).reshape(-1,3)
 regions.append((points.min(axis=0)-extent*.01,points.max(axis=0)+extent*.01))

def scan(model):
 start=time.monotonic();ts=model["triangles"]
 mins=ts.min(axis=1);maxs=ts.max(axis=1)
 order=np.argsort(mins[:,0],kind="stable");ordered_low=mins[order,0]
 posids={};geom=np.empty((len(ts),3),np.int64)
 for i,t in enumerate(ts):
  for j,v in enumerate(t):geom[i,j]=posids.setdefault(tuple(v),len(posids))
 pairs=[];aabb_count=0;nonadj_count=0;plane_count=0
 local=[[] for _ in regions]
 for at,i in enumerate(order):
  end=np.searchsorted(ordered_low,maxs[i,0]+eps,side="right")
  possible=order[at+1:end]
  possible=possible[np.all(maxs[possible]>=mins[i]-eps,axis=1)&np.all(mins[possible]<=maxs[i]+eps,axis=1)]
  aabb_count+=len(possible)
  if not len(possible):continue
  common=np.any(geom[possible,:,None]==geom[i,None,:],axis=(1,2))
  possible=possible[~common];nonadj_count+=len(possible)
  if not len(possible):continue
  da=np.einsum("nij,nj->ni",ts[i][None,:,:]-ts[possible,0,None,:],model["normals"][possible])
  db=np.einsum("nij,j->ni",ts[possible]-ts[i,0],model["normals"][i])
  possible=possible[(da.min(axis=1)<=eps)&(da.max(axis=1)>=-eps)&(db.min(axis=1)<=eps)&(db.max(axis=1)>=-eps)]
  plane_count+=len(possible)
  for j in possible:
   cross=proper(ts[i],ts[j],eps)
   if cross is None:continue
   record={"faces":[int(i),int(j)],"segment_length":cross["segment_length"],"midpoint":cross["midpoint"],"normal_dot":cross["normal_dot"]}
   pairs.append(record)
   midpoint=np.asarray(cross["midpoint"])
   for r,(low,high) in enumerate(regions):
    if np.all(midpoint>=low)&np.all(midpoint<=high):local[r].append(record)
 elapsed=time.monotonic()-start
 return {"model":model["label"],"sha256":model["sha256"],"bytes":model["bytes"],"triangles":len(ts),
  "nonadjacent_proper_crossing_pairs":len(pairs),"aabb_overlap_pairs":aabb_count,
  "aabb_pairs_without_shared_geometric_vertex":nonadj_count,"plane_candidates":plane_count,
  "diagnostic_region_counts":[len(x) for x in local],"diagnostic_region_examples":[x[:6] for x in local],
  "largest_crossing_examples":sorted(pairs,key=lambda p:p["segment_length"],reverse=True)[:8],
  "all_pair_ids_sha256":hashlib.sha256(json.dumps(sorted(tuple(sorted(p["faces"])) for p in pairs),separators=(",",":")).encode()).hexdigest(),
  "elapsed_seconds":elapsed,"all_pair_ids":[p["faces"] for p in pairs]}

result=[]
for label,path,sha in models:
 model=data(path,sha);model["label"]=label
 row=scan(model)
 row["rays"]=[]
 for w in witness["diagnostic_rays"]:
  hits=trace(model,np.asarray(w["source_origin"]),np.asarray(w["source_direction"]))
  outer=next((x for x in hits if x["front_facing"]),None)
  inner=next((x for x in hits if not x["front_facing"]),None)
  row["rays"].append({"pixel":w["pixel"],"nearest_faces":[x["face"] for x in hits[:2]],
    "nearest_front_facing":[x["front_facing"] for x in hits[:2]],
    "signed_outer_inner_gap":None if outer is None or inner is None else inner["distance_source_units"]-outer["distance_source_units"],
    "hits":hits})
 result.append(row)
 print(json.dumps({k:row[k] for k in ["model","triangles","nonadjacent_proper_crossing_pairs","diagnostic_region_counts","aabb_overlap_pairs","plane_candidates","elapsed_seconds"]}),flush=True)
report={"scope":"All nonadjacent triangle pairs within exactly four pinned Glider specimens, with two bounded diagnostic regions and rays; no other fleet models tested.",
 "method":"Axis-aligned broad phase; exclude faces sharing any exact geometric vertex; normalized plane cuts; require positive-length segment and a midpoint strictly inside both triangles.",
 "limits":"Does not count coplanar overlaps, tangential contact, or crossings between faces sharing a vertex. Pair counts alone do not establish preservation of the locations of original defects. QEM input bounds are not asserted to be Hausdorff bounds.",
 "source_extent":extent,"position_epsilon":eps,"barycentric_interior_epsilon":1e-8,"diagnostic_regions":[{"minimum":a.tolist(),"maximum":b.tolist()} for a,b in regions],
 "helper_git_blob":"6090e88f9ed47c9cd59b6c0e8404943570ff2554","script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),"results":result}
(HERE/"glider-crossing-comparison.json").write_text(json.dumps(report,indent=2)+"\n")
print("GLIDER GEOMETRY COMPARISON FINISHED; raw measurements, no release PASS",flush=True)

