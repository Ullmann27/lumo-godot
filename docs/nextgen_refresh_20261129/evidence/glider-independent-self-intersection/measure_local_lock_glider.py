#!/usr/bin/env python3
"""Run unchanged distance/ray probes on the one authorized local lock correction."""
from pathlib import Path
import hashlib,json
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
original_path=HERE/"measure_glider_distances.py"
original=original_path.read_text()
candidates=[
 ("spatial_local_lock_0.001",BASE/"glider-spatial-local-lock-prototype/glider_spatial_e0.001_9054.glb","d9caca2a896be7e41ff719ab3a565f414d3ab044af0bd883c66e90b9b176af09"),
 ("spatial_local_lock_0.002",BASE/"glider-spatial-local-lock-prototype/glider_spatial_e0.002_4864.glb","00525ab72f0e3e4c56e84b9f09d29655b16b3cf83b44e86b4eadf2e3cfabdf43")]
for label,path,sha in candidates:assert hashlib.sha256(path.read_bytes()).hexdigest()==sha
start=original.index("specs=[\n");end=original.index("\nmodels=[]",start)
replacement='specs=[("original",ns["SOURCE"],ns["EXPECTED_SOURCE"])'+''.join(','+repr((label,str(path),sha)) for label,path,sha in candidates)+']'
replacement=replacement.replace("'"+str(BASE)+"/","BASE/'")
# repr provides a path string; wrap those path strings with Path for the existing reader.
replacement='specs=[("original",ns["SOURCE"],ns["EXPECTED_SOURCE"])'+''.join(',('+repr(label)+',Path('+repr(str(path))+'),'+repr(sha)+')' for label,path,sha in candidates)+']'
executed=original[:start]+replacement+original[end:]
executed=executed.replace('"glider-distance-and-ray-comparison.json"','"glider-local-lock-distance-and-ray-comparison.json"').replace('"glider-local-ray-records.json"','"glider-local-lock-ray-records.json"')
exec(compile(executed,str(original_path),"exec"),{"__name__":"__main__","__file__":str(original_path)})
report_path=HERE/"glider-local-lock-distance-and-ray-comparison.json"
report=json.loads(report_path.read_text())
report["input_override"]={"candidates":[{"label":label,"path":str(path),"sha256":sha} for label,path,sha in candidates],
 "changes":"Only input candidate list and output basenames replaced; algorithms,512 sample settings,578 ray locations,eligibility and thresholds unchanged",
 "original_script_sha256":hashlib.sha256(original.encode()).hexdigest(),"executed_source_sha256":hashlib.sha256(executed.encode()).hexdigest(),"wrapper_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
report_path.write_text(json.dumps(report,indent=2)+"\n")

