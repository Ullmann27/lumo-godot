#!/usr/bin/env python3
"""Small analytic fixtures for the inactive seat surface authoring draft."""
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np
import author_seat_surface as author

def main():
    p=argparse.ArgumentParser(); p.add_argument("--cushion",type=Path,required=True); p.add_argument("--output",type=Path,required=True); a=p.parse_args()
    if a.output.exists() or a.output.is_symlink(): raise ValueError("Evidence output must be fresh")
    checks=[]
    def check(name,value,detail=None):
        checks.append({"name":name,"passed":bool(value),"detail":detail})
        if not value: raise AssertionError(name)
    point=np.array([[0.,0.,0.]]*3)
    poly=np.array(author.projected_offset_polygon(point,.025))
    check("original axis side reserve",np.allclose(np.max(np.abs(poly),axis=0),[.025,.025],rtol=0,atol=1e-15))
    diagonals=np.array([[1,1],[1,-1],[-1,1],[-1,-1]])/np.sqrt(2.)
    check("original diagonal support reserve",np.allclose(np.max(poly@diagonals.T,axis=0),.025,rtol=0,atol=1e-15))
    bevel=.025*(np.sqrt(2)-1)
    check("octagon has eight support corners",len(poly)==8 and np.allclose(np.sort(np.abs(poly).ravel()),[bevel]*8+[.025]*8,rtol=0,atol=1e-15))
    source=np.array([[[-1.,1.,-1.],[1.,1.,-1.],[0.,1.,1.]]])
    face=np.array([[-.01,0.,-.01],[.01,0.,-.01],[0.,0.,.01]])
    group=[(source.min(1),source.max(1),.025,.008,"fixture",source)]
    limit,label=author.face_ceiling(face,group)
    check("horizontal plane full downward reserve",abs(limit-(1-.008-.0001))<1e-12 and label=="fixture",limit)
    remote=source.copy();remote[:,:,0]+=10
    rgroup=[(remote.min(1),remote.max(1),.025,.008,"remote",remote)]
    check("disjoint projection stays disjoint",math.isinf(author.face_ceiling(face,rgroup)[0]))
    tail=source.copy();tail[:,:,1]=.5
    mixed=group+[(tail.min(1),tail.max(1),.055,.055,"tail",tail)]
    limit,label=author.face_ceiling(face,mixed)
    check("tail takes unchanged 55mm reserve",abs(limit-(.5-.055-.0001))<1e-12 and label=="tail",limit)
    trap=np.array([[[-10.,0.,0.],[0.,1.,0.],[0.,1.,.1]],[[-1.,.5,-1.],[1.,.5,-1.],[0.,.5,1.]]])
    trap_group=[(trap.min(1),trap.max(1),.025,.008,"sorted",trap)]
    limit,_=author.face_ceiling(face,trap_group)
    check("early exit uses clipped minimum not unclipped vertex",abs(limit-(.5-.008-.0001))<1e-12,limit)
    clip=[np.array([-1.,0.,0.]),np.array([1.,2.,0.]),np.array([0.,1.,1.])]
    clipped=author.clip_projected(clip,(0.,2.),(0.,-2.))
    check("clip retains true interpolated height",all(abs(float(v[1]-v[0])-1)<1e-12 for v in clipped) and min(float(v[0]) for v in clipped)>=0, [v.tolist() for v in clipped])
    doc=json.loads(a.cushion.read_text())
    check("draft is bound to its actual authoring code",doc["script_sha256"]==hashlib.sha256(Path(author.__file__).read_bytes()).hexdigest())
    check("unchanged measured reserves",doc["body_side_reserve_m"]==.025 and doc["body_downward_reserve_m"]==.008 and doc["tail_reserve_m"]==.055)
    check("complete source topology and all nine phases",doc["full_original_triangles_per_pose"]==34320 and tuple(doc["source_poses"])==author.PHASES)
    for name,m in doc["lods"].items():
        v=np.array(m["vertices"]); f=np.array(m["faces"],dtype=int)
        keys=[tuple(round(float(c),7) for c in point) for point in v]
        ids={};w=np.array([ids.setdefault(key,len(ids)) for key in keys],dtype=int)
        wf=w[f];edges={};orientation={}
        for face in wf:
            for x,y in zip(face,np.roll(face,-1)):
                edge=tuple(sorted((int(x),int(y))))
                edges[edge]=edges.get(edge,0)+1;orientation[edge]=orientation.get(edge,0)+(1 if x<y else -1)
        check("LOD"+name+" no canonical-rounding collapsed triangles",bool(np.all(np.sort(wf,axis=1)[:,1:]!=np.sort(wf,axis=1)[:,:-1])))
        check("LOD"+name+" every welded edge has two faces",all(count==2 for count in edges.values()),{"vertices":len(v),"welded_vertices":len(ids),"triangles":len(f)})
        check("LOD"+name+" opposite edge winding",all(count==0 for count in orientation.values()))
        signed=float(np.einsum("ij,ij->",v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]]))/6)
        check("LOD"+name+" positive closed volume",signed>0,signed)
        normals=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
        check("LOD"+name+" actual top faces point upward",bool(np.all(normals[:m["top_face_count"],1]>0)))
    result={"status":"PASS","scope":"Analytic projection/triangle fixtures and recorded Float32 indexed/welded topology only. Not the unchanged canonical Blender BVH, a GLB import, contact acceptance or visual acceptance.","checks":checks,"count":len(checks),"source_sha256":hashlib.sha256(Path(author.__file__).read_bytes()).hexdigest(),"cushion_sha256":hashlib.sha256(a.cushion.read_bytes()).hexdigest(),"test_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),"production_registered":False}
    a.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({"status":result["status"],"count":len(checks),"output":str(a.output)}))
if __name__=="__main__": main()

