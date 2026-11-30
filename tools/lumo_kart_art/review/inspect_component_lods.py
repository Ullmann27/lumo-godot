#!/usr/bin/env python3
"""Attribute original GLB components without modifying geometry or the QA verifier."""
import argparse, collections, hashlib, json, pathlib, struct, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from compare_triangle_attributes import read_glb, accessor

def inventory(path):
    doc, binary, sha = read_glb(path)
    meshes={}
    for node in doc["nodes"]:
        if "mesh" not in node: continue
        if "rotation" in node or "scale" in node or "matrix" in node:
            raise ValueError("Attribution supports the actual translation-only input")
        points=[]; faces=[]; materials=[]
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            if primitive.get("mode",4)!=4: raise ValueError("Only TRIANGLES")
            raw,spec=accessor(doc,binary,primitive["attributes"]["POSITION"])
            if spec["type"]!="VEC3" or spec["componentType"]!=5126: raise ValueError("Expected Float32 positions")
            verts=[struct.unpack("<fff",p) for p in raw]
            indices=(list(range(len(verts))) if "indices" not in primitive else
                     [int.from_bytes(x,"little") for x in accessor(doc,binary,primitive["indices"])[0]])
            if len(indices)%3: raise ValueError("Incomplete triangle")
            offset=len(points); points+=verts
            for i in range(0,len(indices),3):
                faces.append(tuple(offset+x for x in indices[i:i+3]))
                materials.append(doc["materials"][primitive["material"]]["name"])
        unique={}; welded=[unique.setdefault(tuple(round(v,7) for v in p),len(unique)) for p in points]
        parent=list(range(len(faces)))
        def root(i):
            while parent[i]!=i: parent[i]=parent[parent[i]]; i=parent[i]
            return i
        edges=collections.defaultdict(list); valid=[]; rejected=[]
        for i,f in enumerate(faces):
            ids=[welded[v] for v in f]
            if len(set(ids))!=3: rejected.append(i); continue
            a,b,c=[points[v] for v in f]
            u=[b[j]-a[j] for j in range(3)];v=[c[j]-a[j] for j in range(3)]
            cross=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
            if sum(x*x for x in cross)==0: rejected.append(i);continue
            valid.append(i)
            for a,b in zip(ids,ids[1:]+ids[:1]): edges[tuple(sorted((a,b)))].append(i)
        for linked in edges.values():
            if len(linked)==2:parent[root(linked[1])]=root(linked[0])
        groups=collections.defaultdict(list)
        for i in valid:groups[root(i)].append(i)
        bad=collections.defaultdict(list)
        for edge,linked in edges.items():
            for group,count in collections.Counter(root(i) for i in linked).items():
                if count!=2:bad[group].append({"welded_vertices":edge,"incident_faces_in_component":count})
        rows=[]
        trans=node.get("translation",[0,0,0])
        for group,indices in groups.items():
            vids=sorted({v for i in indices for v in faces[i]})
            positions=[tuple(points[v][j]+trans[j] for j in range(3)) for v in vids]
            rows.append({"triangles":len(indices),"closed_by_scalar_edge_diagnostic":not bad[group],
                         "materials":dict(collections.Counter(materials[i] for i in indices)),
                         "bounds_gltf_yup":{"min":[min(p[j] for p in positions) for j in range(3)],
                                             "max":[max(p[j] for p in positions) for j in range(3)]},
                         "bad_edge_count":len(bad[group]),"source_triangle_indices":indices})
        meshes[node["name"]]={"triangles":len(faces),"diagnostic_degenerate_triangles":len(rejected),
                              "components":rows,"open_components":sum(not x["closed_by_scalar_edge_diagnostic"] for x in rows)}
    return {"sha256":sha,"meshes":meshes}

def main():
    p=argparse.ArgumentParser();p.add_argument("--original",type=pathlib.Path,required=True);p.add_argument("--candidate",type=pathlib.Path,required=True);p.add_argument("--output",type=pathlib.Path,required=True);a=p.parse_args()
    result={"status":"READ_ONLY_COMPONENT_ATTRIBUTION_NOT_QA_ACCEPTANCE",
            "method":"Raw float32 positions; round(7) keys; scalar cross products; adjacency attribution. No geometry modification. The independent unchanged Blender/mathutils canonical verifier remains authoritative.",
            "script_sha256":hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
            "models":{"original":inventory(a.original),"candidate":inventory(a.candidate)}}
    a.output.write_text(json.dumps(result,indent=2)+"\n")
    for name,model in result["models"].items():
        print(json.dumps({"model":name,"open_lod2":[{k:v for k,v in row.items() if k!="source_triangle_indices"} for row in model["meshes"]["LOD2"]["components"] if not row["closed_by_scalar_edge_diagnostic"]]}))
if __name__=="__main__":main()

