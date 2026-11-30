#!/usr/bin/env python3
import hashlib, importlib.util, json, pathlib, tempfile
ROOT=pathlib.Path("/run/lumo-kupferpfeil-profile-v1-review-20261130")
spec=importlib.util.spec_from_file_location("reed_transfer",ROOT/"repair_kupferpfeil_reed_lod.py")
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
original=pathlib.Path("/workspace/scratch/a419059a55eb/lumo-profile-candidate-20261130/evidence/original-kupferpfeil.glb")
selection=ROOT/"kupferpfeil_reed_lod2_transfer.json"
checks=[]
def rejects(name, action):
    try:action()
    except ValueError as e:checks.append({"name":name,"status":"PASS","rejection":str(e)})
    else:raise AssertionError(name+" was accepted")
with tempfile.TemporaryDirectory(prefix="lumo-reed-negative-",dir="/run") as temporary:
    temp=pathlib.Path(temporary)
    damaged=temp/"altered.glb";b=bytearray(original.read_bytes());b[-1]^=1;damaged.write_bytes(b)
    out=temp/"bad-source"
    rejects("modified source bytes rejected before output",lambda:module.repair(damaged,selection,out))
    assert not out.exists()
    badplan=temp/"selection.json";doc=json.loads(selection.read_text());doc["parts"][0]["target_source_triangle_indices"]=[0,1];badplan.write_text(json.dumps(doc))
    out=temp/"bad-selection"
    rejects("changed triangle selection rejected before output",lambda:module.repair(original,badplan,out))
    assert not out.exists()
    existing=temp/"existing";existing.mkdir();sentinel=existing/"retained";sentinel.write_bytes(b"preserve previous candidate")
    rejects("existing candidate root preserved",lambda:module.repair(original,selection,existing))
    assert sentinel.read_bytes()==b"preserve previous candidate" and sorted(p.name for p in existing.iterdir())==["retained"]
    link=temp/"source-link";link.symlink_to(original.parent,target_is_directory=True)
    rejects("symlink parent rejected",lambda:module.require_fresh_root(link/"forbidden",original))
    rejects("source directory rejected",lambda:module.require_fresh_root(original.parent/"forbidden-new-output",original))
    native=pathlib.Path("/workspace/scratch/a419059a55eb/lumo-native-current")
    native_source=native/"assets/kart/production/fleet/kupferpfeil.glb"
    rejects("other native repository subdirectory rejected",lambda:module.require_fresh_root(native/"forbidden-new-output",native_source))
    assert not (native/"forbidden-new-output").exists()
report={"status":"PASS","check_count":len(checks),"checks":checks,"scope":"Authoring input and output guards only; no geometry, engine or product acceptance.",
        "source_sha256":hashlib.sha256(original.read_bytes()).hexdigest(),
        "script_sha256":hashlib.sha256((ROOT/"repair_kupferpfeil_reed_lod.py").read_bytes()).hexdigest(),
        "test_sha256":hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()}
(ROOT/"reed-negative-controls.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report))

