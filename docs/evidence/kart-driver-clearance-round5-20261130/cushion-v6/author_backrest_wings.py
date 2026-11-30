#!/usr/bin/env python3
"""Inactive original-pose-bound padded side backrests; no production edits."""
from __future__ import annotations
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
import author_seat_surface as seat

SHARED_SHA="2c7637b459f212ae552424b537dea43005d40cef70f389780f14ad02f6da2943"

def wing_front(level):
    angles,rings=((48,6),(32,5),(20,4))[level]
    vertices=[(.375,-.255,.53)]
    for ring in range(1,rings+1):
        r=ring/rings
        for index in range(angles):
            a=math.tau*index/angles
            y=.53+.22*r*math.sin(a)
            z=.375+.40*(y-.53)+.08*r*math.cos(a)
            inner_x=.255+.024*r**4
            vertices.append((z,-inner_x,y))
    faces=[]
    for index in range(angles):faces.append((0,1+(index+1)%angles,1+index))
    for ring in range(rings-1):
        first=1+ring*angles;second=first+angles
        for index in range(angles):
            nxt=(index+1)%angles
            faces.extend(((first+index,first+nxt,second+nxt),(first+index,second+nxt,second+index)))
    return np.asarray(vertices),np.asarray(faces,dtype=int),list(range(1+(rings-1)*angles,1+rings*angles))

def wing(level,side,all_triangles,tail_triangles):
    # Orthogonal coordinate permutation, with a sign flip for the right side.
    # In these coordinates "below" means farther to the outside of the driver.
    def frame(t):
        return np.stack((t[:,:,2],-side*t[:,:,0],t[:,:,1]),axis=2)
    body,tail=frame(all_triangles),frame(tail_triangles)
    groups=[(body.min(1),body.max(1),.025,.025,"all_original_triangles",body),
            (tail.min(1),tail.max(1),.055,.055,"complete_original_tail_transitions",tail)]
    vertices,front,outer=wing_front(level)
    ceilings=np.full(len(vertices),math.inf);limiters={}
    for face in front:
        value,reason=seat.face_ceiling(vertices[face],groups)
        ceilings[face]=np.minimum(ceilings[face],value)
        limiters[reason]=limiters.get(reason,0)+1
    vertices[:,1]=np.minimum(vertices[:,1],ceilings)
    count=len(vertices);back=vertices.copy();back[:,1]-=.045
    vertices=np.concatenate((vertices,back)).astype("<f4").astype(float)
    faces=list(map(tuple,front.tolist()))
    materials=["WovenSeatUpholstery"]*len(faces)
    faces.extend(tuple((face+count)[::-1]) for face in front)
    materials.extend(["GraphiteComposite"]*len(front))
    for index,a in enumerate(outer):
        b=outer[(index+1)%len(outer)]
        faces.extend(((a,b,b+count),(a,b+count,a+count)))
        materials.extend(("WovenSeatUpholstery","WovenSeatUpholstery"))
    faces=np.asarray(faces,dtype=int)
    slack=math.inf
    for face in faces:
        value,_=seat.face_ceiling(vertices[face],groups)
        remaining=value-float(vertices[face,1].max())
        if remaining < -1e-7:raise ValueError("Float32 wing violates the original measured reserve")
        slack=min(slack,remaining)
    # Return the authored part to the original resting sprung frame.
    actual=np.stack((-side*vertices[:,1],vertices[:,2],vertices[:,0]),axis=1)
    if side==1:faces=faces[:,::-1]
    edges={};directions={}
    welded={};ids=np.asarray([welded.setdefault(tuple(round(float(c),7) for c in p),len(welded)) for p in actual])
    for face in ids[faces]:
        if len(set(face))!=3:raise ValueError("Float32/seven-decimal rounding collapses a wing triangle")
        for a,b in zip(face,np.roll(face,-1)):
            e=tuple(sorted((int(a),int(b))));edges[e]=edges.get(e,0)+1;directions[e]=directions.get(e,0)+(1 if a<b else -1)
    if any(c!=2 for c in edges.values()) or any(c!=0 for c in directions.values()):
        raise ValueError("Padded wing is not a closed consistently wound surface")
    crosses=np.cross(actual[faces[:,1]]-actual[faces[:,0]],actual[faces[:,2]]-actual[faces[:,0]])
    if np.any(np.einsum("ij,ij->i",crosses,crosses)<=0):raise ValueError("Degenerate wing face")
    volume=float(np.einsum("ij,ij->",actual[faces[:,0]],np.cross(actual[faces[:,1]],actual[faces[:,2]]))/6)
    if volume<=0:raise ValueError("Wing volume is not positive")
    normals=np.zeros_like(actual)
    for corner in range(3):np.add.at(normals,faces[:,corner],crosses)
    lengths=np.linalg.norm(normals,axis=1)
    if np.any(lengths<=0):raise ValueError("Undefined wing normal")
    normals/=lengths[:,None]
    uv=np.column_stack(((actual[:,2]-.2)/.35,(actual[:,1]-.31)/.44))
    return {"side":"right" if side==1 else "left","vertices":actual.tolist(),"faces":faces.tolist(),
            "normals":normals.tolist(),"uv":uv.tolist(),"materials":materials,"front_face_count":len(front),
            "triangle_count":len(faces),"closed_welded_surface":True,"positive_volume_m3":volume,
            "thickness_m":.045,"source_bound_limiter_counts":limiters,"conservative_bound_slack_min":slack,
            "aabb_min":actual.min(0).tolist(),"aabb_max":actual.max(0).tolist()}

def main():
    p=argparse.ArgumentParser();p.add_argument("--captures",type=Path,required=True);p.add_argument("--spec",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
    if a.output.exists() or a.output.is_symlink():raise ValueError("A fresh inactive candidate path is required")
    if hashlib.sha256(Path(seat.__file__).read_bytes()).hexdigest()!=SHARED_SHA:raise ValueError("Shared measured projection code changed")
    clouds,faces,tails,weights,pins,airborne=seat.sources(a.captures,a.spec)
    all_triangles=clouds[:,faces,:].reshape(-1,3,3)
    tail_triangles=clouds[:,faces[tails],:].reshape(-1,3,3)
    lods={str(level):[wing(level,side,all_triangles,tail_triangles) for side in (-1,1)] for level in range(3)}
    result={"status":"INACTIVE_PADDED_BACKREST_GEOMETRY_DRAFT_NO_MODEL_ACCEPTANCE",
            "source_skin_sha256":pins,"source_capture_sha256":seat.CAPTURE_SHA,"source_spec_sha256":seat.SPEC_SHA,
            "full_original_triangles_per_pose":len(faces),"source_poses":list(seat.PHASES),
            "source_code_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "shared_projection_sha256":SHARED_SHA,
            "body_all_axis_reserve_m":.025,"tail_all_axis_reserve_m":.055,"rounding_allowance_m":seat.ROUNDING_ALLOWANCE,
            "method":"Two closed padded side lobes. Every actual face is outside every unchanged original skin triangle after conservative projected-plane expansion. The original nine poses and all original tail transition faces remain included.",
            "lods":lods,"canonical_bvh_executed":False,"godot_import_executed":False,"model_review_executed":False,
            "production_registered":False,"control_points_or_driver_changed":False,"engine_cover_repaired":False}
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with a.output.open("x") as out:json.dump(result,out,indent=2);out.write("\n")
    print(json.dumps({"status":result["status"],"lods":{k:[{n:v[n] for n in ("side","triangle_count","aabb_min","aabb_max","positive_volume_m3")} for v in rows] for k,rows in lods.items()}}))
if __name__=="__main__":main()
