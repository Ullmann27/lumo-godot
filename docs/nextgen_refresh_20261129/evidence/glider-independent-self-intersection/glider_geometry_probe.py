#!/usr/bin/env python3
"""Independent, bounded geometry-only diagnosis of rejected Glider3k."""
from __future__ import annotations
import hashlib, importlib.util, json, math, sys, time
from pathlib import Path
from fractions import Fraction as F
import numpy as np

BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
sys.path.insert(0,str(BASE))
import strict_probe as p
SOURCE=Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project/assets/kart/production/meshy/glider.glb")
CANDIDATE=BASE/"topology-normal-candidate/glider_3000_w1.glb"
OUT=BASE/"independent-geometry-review"
OUT.mkdir(exist_ok=True)
EXPECTED_SOURCE="7bfd4d5358f84d9648dd920c3ff30bbdb2655814f91b67ce9f70fe5aff888000"
EXPECTED_CANDIDATE="bfe0abe74401fef8c3c40158a21271906b26a650227175702046f5b5c3bbf26f"

def data(path,expected):
 g=p.reader.Geometry(path)
 sha=hashlib.sha256(g.raw).hexdigest()
 assert sha==expected
 vs=np.asarray(g.positions,dtype=np.float64);ids=np.asarray(g.indices).reshape(-1,3)
 ts=vs[ids]
 cross=np.cross(ts[:,1]-ts[:,0],ts[:,2]-ts[:,0])
 lengths=np.linalg.norm(cross,axis=1)
 assert np.all(lengths>0)
 return {"path":str(path),"sha256":sha,"bytes":len(g.raw),"vertices":vs,"ids":ids,"triangles":ts,"normals":cross/lengths[:,None],"minimum":vs.min(axis=0),"maximum":vs.max(axis=0)}

def barycentric(point,tri):
 v0,v1,v2=tri[1]-tri[0],tri[2]-tri[0],point-tri[0]
 d00,d01,d11,d20,d21=np.dot(v0,v0),np.dot(v0,v1),np.dot(v1,v1),np.dot(v2,v0),np.dot(v2,v1)
 denom=d00*d11-d01*d01
 v=(d11*d20-d01*d21)/denom;w=(d00*d21-d01*d20)/denom
 return np.asarray([1-v-w,v,w])

def cut(tri,dist,eps):
 points=[]
 for i in range(3):
  j=(i+1)%3
  if abs(dist[i])<=eps:points.append(tri[i])
  if (dist[i]<-eps and dist[j]>eps) or (dist[i]>eps and dist[j]<-eps):
   points.append(tri[i]+(tri[j]-tri[i])*(dist[i]/(dist[i]-dist[j])))
 unique=[]
 for q in points:
  if not any(np.linalg.norm(q-other)<=eps for other in unique):unique.append(q)
 return unique

def proper_intersection(a,b,eps):
 if set(map(tuple,a))&set(map(tuple,b)):return None
 if np.any(a.max(axis=0)<b.min(axis=0)-eps) or np.any(b.max(axis=0)<a.min(axis=0)-eps):return None
 na=np.cross(a[1]-a[0],a[2]-a[0]);nb=np.cross(b[1]-b[0],b[2]-b[0])
 na/=np.linalg.norm(na);nb/=np.linalg.norm(nb)
 da=(a-b[0])@nb;db=(b-a[0])@na
 if np.min(da)>eps or np.max(da)<-eps or np.min(db)>eps or np.max(db)<-eps:return None
 direction=np.cross(na,nb)
 length=np.linalg.norm(direction)
 if length<=1e-10:return None
 direction/=length
 ca,cb=cut(a,da,eps),cut(b,db,eps)
 if len(ca)!=2 or len(cb)!=2:return None
 ca,cb=np.asarray(ca),np.asarray(cb)
 sa,sb=ca@direction,cb@direction
 low,high=max(float(sa.min()),float(sb.min())),min(float(sa.max()),float(sb.max()))
 if high-low<=eps:return None
 midpoint=ca[0]+direction*((low+high)*.5-sa[0])
 ba,bb=barycentric(midpoint,a),barycentric(midpoint,b)
 if min(float(ba.min()),float(bb.min()))<=1e-8:return None
 return {"segment_length":high-low,"segment_endpoints":[(ca[0]+direction*(v-sa[0])).tolist() for v in (low,high)],
  "midpoint":midpoint.tolist(),"midpoint_barycentric_a":ba.tolist(),"midpoint_barycentric_b":bb.tolist(),
  "normal_dot":float(np.dot(na,nb)),"plane_distances_a_to_b":da.tolist(),"plane_distances_b_to_a":db.tolist()}

def rational_certificate(a,b):
 def sub(a,b):return tuple(x-y for x,y in zip(a,b))
 def dot(a,b):return sum(x*y for x,y in zip(a,b))
 def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
 def add(a,b):return tuple(x+y for x,y in zip(a,b))
 def mul(a,s):return tuple(x*s for x in a)
 a=[tuple(F(float(v)) for v in q) for q in a];b=[tuple(F(float(v)) for v in q) for q in b]
 na=cross(sub(a[1],a[0]),sub(a[2],a[0]));nb=cross(sub(b[1],b[0]),sub(b[2],b[0]))
 da=[dot(sub(q,b[0]),nb) for q in a];db=[dot(sub(q,a[0]),na) for q in b]
 def exact_cut(tri,dist):
  qs=[]
  for i in range(3):
   j=(i+1)%3
   if dist[i]==0:qs.append(tri[i])
   if dist[i]*dist[j]<0:qs.append(add(tri[i],mul(sub(tri[j],tri[i]),dist[i]/(dist[i]-dist[j]))))
  return list(dict.fromkeys(qs))
 ca,cb=exact_cut(a,da),exact_cut(b,db)
 if len(ca)!=2 or len(cb)!=2:return {"strict_intersection":False,"reason":"no pair of plane-cut segments","plane_signs_a":[int(x>0)-int(x<0) for x in da],"plane_signs_b":[int(x>0)-int(x<0) for x in db]}
 delta=sub(ca[1],ca[0]);axis=max(range(3),key=lambda i:abs(delta[i]))
 lo=max(min(q[axis] for q in ca),min(q[axis] for q in cb));hi=min(max(q[axis] for q in ca),max(q[axis] for q in cb))
 if hi<=lo:return {"strict_intersection":False,"reason":"disjoint plane-cut intervals"}
 mid=add(ca[0],mul(delta,((lo+hi)/2-ca[0][axis])/delta[axis]))
 def exact_bary(q,t):
  x,y,z=sub(t[1],t[0]),sub(t[2],t[0]),sub(q,t[0])
  d00,d01,d11,d20,d21=dot(x,x),dot(x,y),dot(y,y),dot(z,x),dot(z,y)
  den=d00*d11-d01*d01
  v=(d11*d20-d01*d21)/den;w=(d00*d21-d01*d20)/den
  return [1-v-w,v,w]
 ba,bb=exact_bary(mid,a),exact_bary(mid,b)
 positive=all(x>0 for x in ba+bb)
 return {"strict_intersection":positive,"method":"exact rational plane cuts and strictly positive midpoint barycentric coordinates on float32-origin vertex coordinates",
  "plane_membership_exact":[dot(sub(mid,a[0]),na)==0,dot(sub(mid,b[0]),nb)==0],
  "midpoint":[float(v) for v in mid],"midpoint_rationals":[str(v) for v in mid],
  "barycentric_a":[str(v) for v in ba],"barycentric_b":[str(v) for v in bb]}

def unit_fixtures():
 a=np.array([[0,0,0],[2,0,0],[0,2,0]],dtype=float)
 b=np.array([[.5,.5,-1],[.5,.5,1],[1.5,.5,0]],dtype=float)
 assert proper_intersection(a,b,1e-10)
 assert rational_certificate(a,b)["strict_intersection"]
 assert proper_intersection(a,b+[0,0,3],1e-10) is None
 assert proper_intersection(a,a+[0,0,.1],1e-10) is None
 assert proper_intersection(a,np.array([[0,0,0],[2,0,0],[1,1,1]],float),1e-10) is None
 assert proper_intersection(a,np.array([[2,0,-1],[2,0,1],[3,0,0]],float),1e-10) is None
 return {"checks":6,"result":"PASS","scope":"synthetic intersection helper fixtures, not product geometry"}

def trace(model,origin,direction):
 ts=model["triangles"];e1=ts[:,1]-ts[:,0];e2=ts[:,2]-ts[:,0]
 h=np.cross(direction,e2);det=np.einsum("ij,ij->i",e1,h)
 inv=np.divide(1.,det,out=np.zeros_like(det),where=np.abs(det)>1e-14)
 s=origin-ts[:,0];u=inv*np.einsum("ij,ij->i",s,h)
 q=np.cross(s,e1);v=inv*(q@direction);distance=inv*np.einsum("ij,ij->i",e2,q)
 valid=np.flatnonzero((np.abs(det)>1e-14)&(u>=0)&(v>=0)&(u+v<=1)&(distance>0))
 order=valid[np.argsort(distance[valid])]
 return [{"face":int(i),"distance_source_units":float(distance[i]),"point":(origin+direction*distance[i]).tolist(),
  "front_facing":bool(np.dot(model["normals"][i],direction)<0)} for i in order[:6]]

source=data(SOURCE,EXPECTED_SOURCE);candidate=data(CANDIDATE,EXPECTED_CANDIDATE)
extent=float(max(source["maximum"]-source["minimum"]));eps=extent*1e-10
fixtures=unit_fixtures()
lo,hi=source["minimum"],source["maximum"]
bl_lo=np.array([lo[0],-hi[2],lo[1]]);bl_hi=np.array([hi[0],-lo[2],hi[1]])
scale=3/max(bl_hi-bl_lo)
offset=np.array([-(bl_lo[0]+bl_hi[0])*.5,-(bl_lo[1]+bl_hi[1])*.5,-bl_lo[2]])*scale
camera=np.array([-4.5,-3.8,2.8]);forward=np.array([0,0,.6])-camera;forward/=np.linalg.norm(forward)
right=np.cross(forward,[0,0,1]);right/=np.linalg.norm(right);up=np.cross(right,forward)
direction=np.array([forward[0],forward[2],-forward[1]])
rays=[]
for x,y in [(488,422),(351,428)]:
 origin_world=camera+right*((x+.5)/960-.5)*4.5+up*(.5-(y+.5)/720)*(4.5*720/960)
 normalized=(origin_world-offset)/scale
 origin=np.array([normalized[0],normalized[2],-normalized[1]])
 source_hits=trace(source,origin,direction);candidate_hits=trace(candidate,origin,direction)
 def gap(hits):
  outer=next(h for h in hits if h["front_facing"])
  inner=next(h for h in hits if not h["front_facing"])
  return inner["distance_source_units"]-outer["distance_source_units"]
 rays.append({"pixel":[x,y],"source_origin":origin.tolist(),"source_direction":direction.tolist(),
  "source_hits":source_hits,"candidate_hits":candidate_hits,"source_signed_outer_inner_gap":gap(source_hits),
  "candidate_signed_outer_inner_gap":gap(candidate_hits)})
pairs=[]
for a,b in [(270,1865),(1912,110)]:
 intersection=proper_intersection(candidate["triangles"][a],candidate["triangles"][b],eps)
 pairs.append({"candidate_faces":[a,b],"triangles":candidate["triangles"][[a,b]].tolist(),
  "floating_intersection":intersection,"exact_certificate":rational_certificate(candidate["triangles"][a],candidate["triangles"][b])})
source_vertex_set=set(map(tuple,source["vertices"]))
all_positions_source=all(tuple(v) in source_vertex_set for v in candidate["vertices"])
report={"scope":"Bounded independent geometry-only diagnosis of two observed Glider3k skin-order failures; no product edits or render pipeline",
 "source":{k:source[k] for k in ["path","sha256","bytes"]},"candidate":{k:candidate[k] for k in ["path","sha256","bytes"]},
 "source_extent":extent,"coordinate_units":"original GLB units; these are not asserted to be world metres","triangle_counts":{"source":len(source["triangles"]),"candidate":len(candidate["triangles"])},
 "all_candidate_vertex_positions_exactly_in_source":all_positions_source,"synthetic_helper_tests":fixtures,"diagnostic_rays":rays,"candidate_triangle_pairs":pairs,
 "method_limits":"Proper transverse nonadjacent intersections only; shared-vertex contacts and coplanar overlaps are excluded from the floating detector. Exact rational certificates bind the reported pairs.",
 "input_script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
path=OUT/"glider-two-witnesses.json";path.write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps({"source_extent":extent,"all_positions_in_source":all_positions_source,"helper":fixtures,"rays":[{"pixel":r["pixel"],"source_first_faces":[h["face"] for h in r["source_hits"][:2]],"candidate_first_faces":[h["face"] for h in r["candidate_hits"][:2]],"source_gap":r["source_signed_outer_inner_gap"],"candidate_gap":r["candidate_signed_outer_inner_gap"]} for r in rays],"pairs":[{"faces":r["candidate_faces"],"floating":r["floating_intersection"],"rational":r["exact_certificate"]} for r in pairs]},indent=2),flush=True)

