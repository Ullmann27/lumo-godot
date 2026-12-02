#!/usr/bin/env python3
"""Classify the new spatial-prototype ray witnesses using rational geometry."""
from pathlib import Path
import json,hashlib
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
hp=HERE/"glider_geometry_probe.py"
ns={"__name__":"classify_geometry","__file__":str(hp)}
exec(compile(hp.read_text().split('source=data(SOURCE,EXPECTED_SOURCE);')[0],str(hp),"exec"),ns)
report=json.loads((HERE/"glider-distance-and-ray-comparison.json").read_text())
specs=[("spatial_error_0.001","glider_spatial_e0.001_8986.glb","5e3846d3a56923d85102c3e66cee2d70f2f8e436d4721ac3ce93e4a8c178a48c"),("spatial_error_0.002","glider_spatial_e0.002_4758.glb","18a13e125c85fd25e3f127b2e80ebbdffd083100dca5b6000aec85f027c921ba")]
out=[]
for label,name,sha in specs:
 model=ns["data"](BASE/"glider-spatial-prototype"/name,sha)
 examples=report["local_ray_comparison"][label]["new_reversal_examples"]
 seen=set()
 for e in examples:
  pair=tuple(e["candidate_faces"])
  if pair in seen:continue
  seen.add(pair)
  a,b=(model["triangles"][i] for i in pair)
  cert=ns["rational_certificate"](a,b)
  out.append({"model":label,"candidate_sha256":sha,"pixel":e["pixel"],"candidate_faces":list(pair),"shared_geometric_vertices":len(set(map(tuple,a))&set(map(tuple,b))),
   "signed_gap_at_ray":e["candidate_signed_gap"],"classification":"proper transverse triangle crossing" if cert["strict_intersection"] else "ray-order/visibility regression; this pair has no certified strict crossing","exact_certificate":cert})
result={"scope":"Classifies all unique candidate face pairs from the four/six new backface-first witness rays. A changed first visible face is not automatically a crossing between that particular pair.","results":out,"script_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
(HERE/"spatial-prototype-exact-witnesses.json").write_text(json.dumps(result,indent=2)+"\n")
for row in out:print(json.dumps({k:row[k] for k in ["model","candidate_faces","shared_geometric_vertices","classification"]}))

