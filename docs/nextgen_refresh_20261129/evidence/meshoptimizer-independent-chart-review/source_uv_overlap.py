#!/usr/bin/env python3
"""Independent source-UV overlap check for the chart-coverage assumption."""
from collections import Counter
import hashlib, json, sys, time
from pathlib import Path
import numpy as np

BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
sys.path.insert(0,str(BASE))
import chart_coverage_probe as coverage
import strict_probe as probe

def measure(path):
    start=time.monotonic()
    source, positions, uv, indices, locks=probe.read_source(path)
    triangles=indices.reshape(-1,3)
    parents=list(range(len(positions)))
    def root(vertex):
        vertex=int(vertex)
        while parents[vertex] != vertex:
            parents[vertex]=parents[parents[vertex]]
            vertex=parents[vertex]
        return vertex
    for a,b,c in triangles:
        ra,rb,rc=root(a),root(b),root(c)
        parents[rb]=ra;parents[rc]=ra
    charts={}
    for t in triangles:
        polygon=uv[t].astype(np.float64)
        key=tuple(sorted(tuple(p) for p in polygon))
        charts.setdefault(root(t[0]),{})[key]=polygon
    checked=0; total_overlapping=0; max_area=0.0; overlap_sum=0.0; examples=[]
    for chart, by_key in charts.items():
        polys=np.asarray(list(by_key.values()))
        mins=polys.min(axis=1); maxs=polys.max(axis=1)
        areas=np.asarray([coverage.twice_area(p)*.5 for p in polys])
        for i, poly in enumerate(polys):
            eligible=np.flatnonzero(np.all(maxs>mins[i],axis=1)&np.all(mins<maxs[i],axis=1)&(np.arange(len(polys))>i))
            for j in eligible:
                checked+=1
                overlap=coverage.intersect_area(poly,polys[j])
                if overlap > max(1e-12,min(areas[i],areas[j])*1e-7):
                    total_overlapping+=1; overlap_sum+=overlap;max_area=max(max_area,overlap)
                    if len(examples)<5:
                        examples.append({"chart":chart,"chart_face_indices":[i,int(j)],"intersection_area":overlap,"triangle_areas":[float(areas[i]),float(areas[j])]})
    return {"model":path.stem,"source_sha256":hashlib.sha256(path.read_bytes()).hexdigest(),
        "source_triangles":len(triangles),"source_charts":len(charts),
        "unique_uv_triangles_after_exact_duplicate_removal":sum(len(x) for x in charts.values()),
        "uv_orientations":probe.uv_measure(uv,indices),
        "broad_phase_triangle_pairs":checked,"positive_area_overlap_pairs":total_overlapping,
        "pairwise_overlap_area_sum":overlap_sum,"maximum_pairwise_overlap_area":max_area,
        "examples":examples,"elapsed_seconds":time.monotonic()-start,
        "numerical_threshold":"max(1e-12 UV area, min(source face areas)*1e-7); touching edges excluded; no external geometry library",
        "scope":"Checks the nonoverlap assumption of summed clipping areas for these exact source charts; not a production LOD acceptance."}

folder=Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project/assets/kart/production/meshy")
result={"results":[measure(folder/(model+".glb")) for model in ["nala_comet","glider","blitz","boru_rally","comet","gecko_velo","iva_aurora","koloss","noa_tide","phantom","stella","terra","turbo","zuri_volt"]]}
out=BASE/"independent-review/source-uv-overlap.json"
out.write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result,indent=2),flush=True)

