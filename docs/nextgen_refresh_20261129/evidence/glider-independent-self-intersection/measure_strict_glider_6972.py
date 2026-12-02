#!/usr/bin/env python3
"""Use unchanged geometric probes with one explicitly substituted candidate."""
from pathlib import Path
import hashlib,json
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
original_path=HERE/"measure_glider_distances.py"
original=original_path.read_text()
candidate=BASE/"strict-chart-stopping-points/glider_6972_observed_stop.glb"
expected="f91e0c81ddc6ffd2c632190fb2848d20118e98f2dec6f25893d3ac803ac60aa8"
assert hashlib.sha256(candidate.read_bytes()).hexdigest()==expected
start=original.index("specs=[\n")
end=original.index("\nmodels=[]",start)
replacement='specs=[("original",ns["SOURCE"],ns["EXPECTED_SOURCE"]),("strict_chart_6972",BASE/"strict-chart-stopping-points/glider_6972_observed_stop.glb","'+expected+'")]'
executed=original[:start]+replacement+original[end:]
executed=executed.replace('"glider-distance-and-ray-comparison.json"','"glider-strict-6972-distance-and-ray-comparison.json"').replace('"glider-local-ray-records.json"','"glider-strict-6972-local-ray-records.json"')
exec(compile(executed,str(original_path),"exec"),{"__name__":"__main__","__file__":str(original_path)})
report_path=HERE/"glider-strict-6972-distance-and-ray-comparison.json"
report=json.loads(report_path.read_text())
report["input_override"]={"candidate":str(candidate),"sha256":expected,"changes":"Only candidate list and output basenames replaced; all algorithms,512-sample settings,578 ray locations, eligibility and thresholds unchanged",
 "original_script_sha256":hashlib.sha256(original.encode()).hexdigest(),"executed_source_sha256":hashlib.sha256(executed.encode()).hexdigest(),"wrapper_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
report_path.write_text(json.dumps(report,indent=2)+"\n")

