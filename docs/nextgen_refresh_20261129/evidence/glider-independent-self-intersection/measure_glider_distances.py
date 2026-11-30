#!/usr/bin/env python3
"""Sample geometric distances and two local ray neighborhoods, with exact inputs."""
from pathlib import Path
import hashlib, json, time
import numpy as np
from scipy.spatial import cKDTree
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
hp=HERE/"glider_geometry_probe.py"
ns={"__name__":"geometry_helper","__file__":str(hp)}
exec(compile(hp.read_text().split('source=data(SOURCE,EXPECTED_SOURCE);')[0],str(hp),"exec"),ns)
data=ns["data"];trace=ns["trace"]
specs=[
 ("original",ns["SOURCE"],ns["EXPECTED_SOURCE"]),
 ("rejected_3k",ns["CANDIDATE"],ns["EXPECTED_CANDIDATE"]),
 ("spatial_error_0.001",BASE/"glider-spatial-prototype/glider_spatial_e0.001_8986.glb","5e3846d3a56923d85102c3e66cee2d70f2f8e436d4721ac3ce93e4a8c178a48c"),
 ("spatial_error_0.002",BASE/"glider-spatial-prototype/glider_spatial_e0.002_4758.glb","18a13e125c85fd25e3f127b2e80ebbdffd083100dca5b6000aec85f027c921ba")]
models=[]
for label,path,sha in specs:
 m=data(path,sha);m["label"]=label;models.append(m)
source=models[0];extent=float(max(source["maximum"]-source["minimum"]))

def point_triangle_distances_squared(point,triangles):
 a=triangles[:,0];b=triangles[:,1];c=triangles[:,2]
 ab=b-a;ac=c-a;ap=point-a
 d00=np.einsum("ij,ij->i",ab,ab);d01=np.einsum("ij,ij->i",ab,ac)
 d11=np.einsum("ij,ij->i",ac,ac);d20=np.einsum("ij,ij->i",ap,ab);d21=np.einsum("ij,ij->i",ap,ac)
 den=d00*d11-d01*d01
 v=(d11*d20-d01*d21)/den;w=(d00*d21-d01*d20)/den
 projected=a+v[:,None]*ab+w[:,None]*ac
 plane=np.einsum("ij,ij->i",point-projected,point-projected)
 inside=(v>=0)&(w>=0)&(v+w<=1)
 out=np.where(inside,plane,np.inf)
 for start,end in ((a,b),(b,c),(c,a)):
  edge=end-start
  t=np.clip(np.einsum("ij,ij->i",point-start,edge)/np.einsum("ij,ij->i",edge,edge),0,1)
  closest=start+t[:,None]*edge
  out=np.minimum(out,np.einsum("ij,ij->i",point-closest,point-closest))
 return out

tri=np.array([[[0,0,0],[1,0,0],[0,1,0]]],float)
for point,expected in [([.25,.25,1],1),([2,0,0],1),([-1,-1,0],2),([.5,.5,0],0)]:
 assert abs(float(point_triangle_distances_squared(np.array(point),tri)[0])-expected)<1e-12

def prepare(model):
 ts=model["triangles"];centers=ts.mean(axis=1)
 model["centers"]=centers;model["face_tree"]=cKDTree(centers)
 model["max_radius"]=float(np.linalg.norm(ts-centers[:,None,:],axis=2).max())
 model["vertex_tree"]=cKDTree(model["vertices"])
 model["mins"]=ts.min(axis=1);model["maxs"]=ts.max(axis=1)
for m in models:prepare(m)

def nearest_distances(points,model):
 upper,_=model["vertex_tree"].query(points,k=1)
 output=[]
 for point,bound in zip(points,upper):
  ids=np.asarray(model["face_tree"].query_ball_point(point,float(bound)+model["max_radius"]+extent*1e-12),dtype=np.int64)
  box_delta=np.maximum(np.maximum(model["mins"][ids]-point,point-model["maxs"][ids]),0)
  ids=ids[np.einsum("ij,ij->i",box_delta,box_delta)<=bound*bound+extent*extent*1e-12]
  assert len(ids)>0
  distances=point_triangle_distances_squared(point,model["triangles"][ids])
  j=int(np.argmin(distances))
  output.append((float(np.sqrt(max(0,float(distances[j])))),int(ids[j])))
 return output

def samples(model,count=512):
 rng=np.random.default_rng(61029)
 ts=model["triangles"]
 areas=np.linalg.norm(np.cross(ts[:,1]-ts[:,0],ts[:,2]-ts[:,0]),axis=1)
 ids=rng.choice(len(ts),size=count,p=areas/areas.sum())
 uv=rng.random((count,2));reflected=uv.sum(axis=1)>1;uv[reflected]=1-uv[reflected]
 pts=ts[ids,0]+uv[:,0,None]*(ts[ids,1]-ts[ids,0])+uv[:,1,None]*(ts[ids,2]-ts[ids,0])
 return pts,ids

def stats(values,points,source_faces):
 distances=np.array([v[0] for v in values]);i=int(np.argmax(distances))
 return {"count":len(values),"maximum":float(distances.max()),"rms":float(np.sqrt(np.mean(distances**2))),
 "median":float(np.median(distances)),"p95":float(np.quantile(distances,.95)),
 "maximum_extent_fraction":float(distances.max()/extent),
 "maximum_witness":{"point":points[i].tolist(),"sample_face":int(source_faces[i]),"nearest_target_face":values[i][1],"distance":values[i][0]}}

source_points,source_faces=samples(source)
distance_rows=[]
for model in models[1:]:
 points,faces=samples(model)
 row={"model":model["label"],"sha256":model["sha256"],
 "candidate_to_original":stats(nearest_distances(points,source),points,faces),
 "original_to_candidate":stats(nearest_distances(source_points,model),source_points,source_faces)}
 distance_rows.append(row)
 print(json.dumps({"distance_model":model["label"],"forward_sampled_max":row["candidate_to_original"]["maximum"],"reverse_sampled_max":row["original_to_candidate"]["maximum"]}),flush=True)

lo,hi=source["minimum"],source["maximum"]
bl_lo=np.array([lo[0],-hi[2],lo[1]]);bl_hi=np.array([hi[0],-lo[2],hi[1]])
scale=3/max(bl_hi-bl_lo);offset=np.array([-(bl_lo[0]+bl_hi[0])*.5,-(bl_lo[1]+bl_hi[1])*.5,-bl_lo[2]])*scale
camera=np.array([-4.5,-3.8,2.8]);forward=np.array([0,0,.6])-camera;forward/=np.linalg.norm(forward)
right=np.cross(forward,[0,0,1]);right/=np.linalg.norm(right);up=np.cross(right,forward)
direction=np.array([forward[0],forward[2],-forward[1]])
aggregates={m["label"]:{"rays":0,"eligible_source_pairs":0,"new_back_face_first":0,"missing_candidate_pair":0,"positive_gap_below_half_source":0,"minimum_signed_gap_ratio":None,"new_reversal_examples":[]} for m in models[1:]}
rows=[]
for cx,cy in [(488,422),(351,428)]:
 for y in range(cy-16,cy+17,2):
  for x in range(cx-16,cx+17,2):
   world=camera+right*((x+.5)/960-.5)*4.5+up*(.5-(y+.5)/720)*(4.5*720/960)
   transformed=(world-offset)/scale;origin=np.array([transformed[0],transformed[2],-transformed[1]])
   original_hits=trace(source,origin,direction)
   eligible=(len(original_hits)>=2 and original_hits[0]["front_facing"] and not original_hits[1]["front_facing"]
     and 1e-7<(original_hits[1]["distance_source_units"]-original_hits[0]["distance_source_units"])<extent*.02)
   base_gap=(original_hits[1]["distance_source_units"]-original_hits[0]["distance_source_units"]) if eligible else None
   ray={"pixel":[x,y],"source_eligible":eligible,"source_gap":base_gap,"candidates":{}}
   for model in models[1:]:
    a=aggregates[model["label"]];a["rays"]+=1
    if not eligible:continue
    a["eligible_source_pairs"]+=1
    hits=trace(model,origin,direction)
    outer=next((h for h in hits if h["front_facing"]),None);inner=next((h for h in hits if not h["front_facing"]),None)
    if not outer or not inner:
     a["missing_candidate_pair"]+=1;ray["candidates"][model["label"]]={"missing_pair":True};continue
    gap=inner["distance_source_units"]-outer["distance_source_units"]
    ratio=gap/base_gap
    if a["minimum_signed_gap_ratio"] is None or ratio<a["minimum_signed_gap_ratio"]:a["minimum_signed_gap_ratio"]=ratio
    if not hits[0]["front_facing"]:
     a["new_back_face_first"]+=1
     if len(a["new_reversal_examples"])<6:a["new_reversal_examples"].append({"pixel":[x,y],"original_faces":[h["face"] for h in original_hits[:2]],"candidate_faces":[h["face"] for h in hits[:2]],"source_gap":base_gap,"candidate_signed_gap":gap})
    if 0<ratio<.5:a["positive_gap_below_half_source"]+=1
    ray["candidates"][model["label"]]={"signed_gap":gap,"signed_gap_ratio":ratio,"first_front_facing":hits[0]["front_facing"]}
   rows.append(ray)
print(json.dumps({"local_ray_comparison":aggregates}),flush=True)
report={"scope":"Independent geometry distances at 512 deterministic area-weighted surface samples per direction and 578 rays in two known failure neighborhoods; no raster generation.",
 "source_sha256":source["sha256"],"source_extent":extent,"units":"original GLB coordinates, not asserted world metres",
 "distance_method":"Exact point-to-triangle distances at each sampled point, with a nearest-source-vertex upper bound, triangle-center sphere broad phase and AABB lower bounds; four analytic helper fixtures passed.",
 "sampling_limit":"Reported maxima are lower bounds on the full surface Hausdorff error, not certified maxima. Unoriented nearest surface distances can match the wrong skin. Local ray comparison separately tests order and signed separation.",
 "ray_eligibility":"Original first hit front-facing, second back-facing, positive gap between1e-7 and2%of original extent. Candidates evaluated only against those fixed source rays.",
 "minimum_half_gap_policy":"The half-source-gap count is an explicitly proposed conservative repair diagnostic, not a pre-existing accepted product threshold.",
 "distance_measurements":distance_rows,"local_ray_comparison":aggregates,
 "ray_records_sha256":hashlib.sha256(json.dumps(rows,sort_keys=True,separators=(",",":")).encode()).hexdigest(),
 "script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
(HERE/"glider-distance-and-ray-comparison.json").write_text(json.dumps(report,indent=2)+"\n")
(HERE/"glider-local-ray-records.json").write_text(json.dumps(rows,separators=(",",":"))+"\n")

