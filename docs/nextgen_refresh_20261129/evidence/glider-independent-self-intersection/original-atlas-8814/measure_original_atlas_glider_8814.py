#!/usr/bin/env python3
"""Use the unchanged geometry probe on the one authorized original-atlas variant."""
from pathlib import Path
import hashlib,json
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
original_path=HERE/"measure_glider_distances.py"
original=original_path.read_text()
assert hashlib.sha1(b"blob "+str(len(original.encode())).encode()+b"\0"+original.encode()).hexdigest()=="62571e5c7007ee5fc72b1c359f5a27355a641ba0"
candidate=BASE/"glider-original-atlas-spatial-prototype/glider_original_atlas_e0.002_w0.01_8814.glb"
expected="b050b38fbee5f30ac790a14d136fc780012ddeaefeb309202e2024c6fb412f64"
assert hashlib.sha256(candidate.read_bytes()).hexdigest()==expected
start=original.index("specs=[\n");end=original.index("\nmodels=[]",start)
replacement='specs=[("original",ns["SOURCE"],ns["EXPECTED_SOURCE"]),("original_atlas_spatial_8814",BASE/"glider-original-atlas-spatial-prototype/glider_original_atlas_e0.002_w0.01_8814.glb","'+expected+'")]'
executed=original[:start]+replacement+original[end:]
executed=executed.replace('"glider-distance-and-ray-comparison.json"','"glider-original-atlas-8814-distance-and-ray-comparison.json"').replace('"glider-local-ray-records.json"','"glider-original-atlas-8814-local-ray-records.json"')
exec(compile(executed,str(original_path),"exec"),{"__name__":"__main__","__file__":str(original_path)})
report_path=HERE/"glider-original-atlas-8814-distance-and-ray-comparison.json"
report=json.loads(report_path.read_text())
report["input_override"]={"candidate":str(candidate),"sha256":expected,"changes":"Only candidate list and output basenames replaced; all algorithms,512-sample settings,578 ray locations,eligibility and thresholds unchanged",
 "original_script_sha256":hashlib.sha256(original.encode()).hexdigest(),"executed_source_sha256":hashlib.sha256(executed.encode()).hexdigest(),"wrapper_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
report_path.write_text(json.dumps(report,indent=2)+"\n")

