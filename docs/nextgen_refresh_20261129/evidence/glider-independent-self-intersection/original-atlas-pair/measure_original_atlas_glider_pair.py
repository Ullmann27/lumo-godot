#!/usr/bin/env python3
"""Run the fixed independent geometry measurements for both proposed Glider LODs."""
from pathlib import Path
import hashlib,json
BASE=Path("/workspace/scratch/9cef84347a83/lumo-shared-runtime/lod")
HERE=BASE/"independent-geometry-review"
original_path=HERE/"measure_glider_distances.py"
original=original_path.read_text()
assert hashlib.sha1(b"blob "+str(len(original.encode())).encode()+b"\0"+original.encode()).hexdigest()=="62571e5c7007ee5fc72b1c359f5a27355a641ba0"
candidates=[('original_atlas_lod1', '/tmp/lumo-original-atlas-stop-table-3v0pagnb/glider_11790.glb', 'c72b451c3f9908b82a7206442d20b5f5c36fd33de960ad0d917cc63c374014ef'), ('original_atlas_lod2', '/tmp/lumo-original-atlas-stop-table-syfr2jbs/glider_8814_shared_normals.glb', '2372a8194e521e31309b59e11cfb471957e636d701d579cb57ea65ff2c6777a7')]
for label,path,expected in candidates:
    assert hashlib.sha256(Path(path).read_bytes()).hexdigest()==expected
start=original.index("specs=[\n");end=original.index("\nmodels=[]",start)
replacement='specs=[("original",ns["SOURCE"],ns["EXPECTED_SOURCE"])'+''.join(',('+repr(label)+',Path('+repr(path)+'),'+repr(sha)+')' for label,path,sha in candidates)+']'
executed=original[:start]+replacement+original[end:]
executed=executed.replace('"glider-distance-and-ray-comparison.json"','"glider-original-atlas-pair-distance-and-ray-comparison.json"').replace('"glider-local-ray-records.json"','"glider-original-atlas-pair-local-ray-records.json"')
exec(compile(executed,str(original_path),"exec"),{"__name__":"__main__","__file__":str(original_path)})
report_path=HERE/"glider-original-atlas-pair-distance-and-ray-comparison.json"
report=json.loads(report_path.read_text())
report["input_override"]={"candidates":[{"label":label,"path":path,"sha256":sha} for label,path,sha in candidates],"changes":"Only candidate list and output basenames replaced; all algorithms,512-sample settings,578 ray locations,eligibility and thresholds unchanged", "original_script_sha256":hashlib.sha256(original.encode()).hexdigest(),"executed_source_sha256":hashlib.sha256(executed.encode()).hexdigest(),"wrapper_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
report_path.write_text(json.dumps(report,indent=2)+"\n")
