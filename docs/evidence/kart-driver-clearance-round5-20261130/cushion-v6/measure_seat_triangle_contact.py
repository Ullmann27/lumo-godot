#!/usr/bin/env python3
"""Measure actual skin-to-seat triangle distances without moving either mesh."""
import argparse, hashlib, json
from pathlib import Path
import numpy as np
from author_seat_surface import sources, PHASES, BODY_RESERVE, CONTACT_ERROR_LIMIT

def nearest_triangle(point, triangles):
    a, b, c = triangles[:,0], triangles[:,1], triangles[:,2]
    u, v = b-a, c-a
    normal = np.cross(u,v)
    norm2 = np.einsum("ij,ij->i",normal,normal)
    if np.any(norm2<=0):
        raise ValueError("Contact source contains a degenerate triangle")
    signed = np.einsum("ij,ij->i",point-a,normal)
    projected = point - (signed/norm2)[:,None]*normal
    w = projected-a
    uu=np.einsum("ij,ij->i",u,u);vv=np.einsum("ij,ij->i",v,v);uv=np.einsum("ij,ij->i",u,v)
    wu=np.einsum("ij,ij->i",w,u);wv=np.einsum("ij,ij->i",w,v)
    denominator=uu*vv-uv*uv
    if np.any(denominator<=0):
        raise ValueError("Contact barycentric system is degenerate")
    s=(wu*vv-wv*uv)/denominator;t=(wv*uu-wu*uv)/denominator
    inside=(s>=0)&(t>=0)&(s+t<=1)
    closest=np.empty_like(projected);distance=np.full(len(triangles),np.inf)
    distance[inside]=np.einsum("ij,ij->i",point-projected[inside],point-projected[inside])
    closest[inside]=projected[inside]
    for start,end in [(a,b),(b,c),(c,a)]:
        delta=end-start;length2=np.einsum("ij,ij->i",delta,delta)
        fraction=np.clip(np.einsum("ij,ij->i",point-start,delta)/length2,0,1)
        q=start+fraction[:,None]*delta
        d=np.einsum("ij,ij->i",point-q,point-q)
        replace=d<distance;distance[replace]=d[replace];closest[replace]=q[replace]
    index=int(np.argmin(distance))
    n=normal[index]/np.sqrt(norm2[index])
    return {"triangle":index,"point":closest[index].tolist(),"distance_m":float(np.sqrt(distance[index])),
            "signed_normal_gap_m":float(np.dot(point-closest[index],n)),"surface_normal":n.tolist(),
            "vertical_gap_m":float(point[1]-closest[index,1])}

def self_tests():
    triangle=np.array([[[0.,0,0],[0,0,1],[1,0,0]]])
    cases=[([.2,1,.2],[.2,0,.2],1),([-1,0,-1],[0,0,0],np.sqrt(2)),([.8,0,.8],[.5,0,.5],np.sqrt(.18))]
    checks=[]
    for point,wanted,distance in cases:
        result=nearest_triangle(np.array(point),triangle)
        if not np.allclose(result["point"],wanted,rtol=0,atol=1e-12) or abs(result["distance_m"]-distance)>1e-12:
            raise AssertionError("Independent triangle-distance fixture failed")
        checks.append({"input":point,"expected_point":wanted,"expected_distance":float(distance),"actual":result})
    try:nearest_triangle(np.array([0.,1,0]),np.zeros((1,3,3)))
    except ValueError:checks.append({"degenerate_triangle":"rejected"})
    else:raise AssertionError("Degenerate triangle accepted")
    return checks

def main():
    p=argparse.ArgumentParser();p.add_argument("--captures",type=Path,required=True);p.add_argument("--spec",type=Path,required=True);p.add_argument("--cushion",type=Path,required=True);p.add_argument("--output",type=Path,required=True);a=p.parse_args()
    if a.output.exists():raise ValueError("Contact evidence must be new")
    fixtures=self_tests();clouds,faces,tail,weights,pins,airborne=sources(a.captures,a.spec)
    draft=json.loads(a.cushion.read_text());mesh=draft["lods"]["0"];triangles=np.asarray(mesh["vertices"])[np.asarray(mesh["faces"][:mesh["top_face_count"]])]
    labels=np.array([v["dominant_bone"] for v in weights]);observations=[]
    for phase,skin in zip(PHASES,clouds):
        # Same explicit proposal as the vertical observation; no silent sample replacement.
        selected=(np.isin(labels,["Root","Thigh.L","Thigh.R"])&(skin[:,1]<=.42)&(skin[:,2]>=-.10)&(skin[:,2]<=.22))
        rows=[]
        for i in np.flatnonzero(selected):
            measurement=nearest_triangle(skin[i],triangles)
            measurement.update(source_vertex=int(i),dominant_bone=str(labels[i]),skin_position=skin[i].tolist(),
                               error_from_existing_8mm_target_m=abs(measurement["distance_m"]-BODY_RESERVE))
            rows.append(measurement)
        near=[r for r in rows if r["error_from_existing_8mm_target_m"]<CONTACT_ERROR_LIMIT and r["signed_normal_gap_m"]>0 and r["vertical_gap_m"]>=0]
        observations.append({"phase":phase,"driver_airborne":airborne[phase],"measured_source_vertices":len(rows),
                             "minimum_actual_triangle_distance_m":min(r["distance_m"] for r in rows),
                             "near_surface_points":len(near),"left_near":sum(r["skin_position"][0]<0 for r in near),
                             "right_near":sum(r["skin_position"][0]>=0 for r in near),"samples":rows})
    result={"status":"ACTUAL_TRIANGLE_DISTANCE_OBSERVATIONS_NO_CONTACT_ACCEPTANCE",
            "method":"Closest point on every actual authored top triangle; no mesh or driver movement. Same proposed low Root/Thigh vertex subset as the vertical observation. Both methods remain recorded.",
            "subset_status":"Anatomical proposal requires review and actual runtime binding. The complete body BVH still uses all original faces.",
            "existing_target_m":BODY_RESERVE,"existing_error_limit_m":CONTACT_ERROR_LIMIT,
            "source_skin_sha256":pins,"cushion_sha256":hashlib.sha256(a.cushion.read_bytes()).hexdigest(),
            "script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "independent_fixtures":fixtures,"observations":observations,"production_registered":False}
    a.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps([{k:v for k,v in o.items() if k!="samples"} for o in observations]))
if __name__=="__main__":main()

