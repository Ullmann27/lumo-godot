#!/usr/bin/env python3
"""Exact RED/GREEN proof for the observed normal-length cone bypass."""
from pathlib import Path
from types import SimpleNamespace
import hashlib, importlib.util, json, math, struct

HERE=Path(__file__).resolve().parent
OLD=HERE/"meshy_lod_quality_before.py"
NEW=Path("/workspace/scratch/9cef84347a83/lumo-fleet-integration/lumo-godot/tools/art/meshy_lod_quality.py")
def binding(path):
    raw=path.read_bytes()
    return {"path":str(path),"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
            "git_blob":hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()}
assert binding(OLD)["git_blob"]=="f932e21d5d8f1276c4e7abb4944b807d90802501"
assert binding(NEW)["git_blob"]=="9622fe16bc44418d1e2a03de3487112c3172c7c9"
def load(path,name):
    spec=importlib.util.spec_from_file_location(name,path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module
old,new=load(OLD,"normal_before"),load(NEW,"normal_after")
angle=math.radians(45.04)
normal=struct.unpack("<3f",struct.pack("<3f",1.0009*math.sin(angle),0.,1.0009*math.cos(angle)))
geometry=SimpleNamespace(positions=[(0.,0.,0.),(1.,0.,0.),(0.,1.,0.)],
    indices=[0,1,2],normals=[normal]*3)
length=math.sqrt(sum(x*x for x in normal))
assert abs(length-1.)<=.001
before=old.final_normal_metrics(geometry)
try:
    new.final_normal_metrics(geometry)
except ValueError as error:
    after={"result":"REJECTED","error":str(error)}
else:
    raise AssertionError("Over-cone float32 normal still accepted")
assert "bounded face cone" in after["error"]
geometry.normals=[(0.,0.,1.)]*3
positive=new.final_normal_metrics(geometry)
report={"schema_version":1,"result":"PASS",
    "scope":"Same actual float32 counterexample accepted before and rejected after; valid normal remains accepted. No full-fleet or renderer claim.",
    "before_source":binding(OLD),"after_source":binding(NEW),"script":binding(Path(__file__)),
    "fixture":{"normal":normal,"length":length,"outer_unit_error":abs(length-1.),
        "outer_unit_error_limit":.001,"actual_normalized_angle_degrees":math.degrees(math.acos(normal[2]/length))},
    "red_before":{"result":"INCORRECTLY_ACCEPTED","metrics":before},
    "green_after":after,"positive_control":positive,
    "threshold_policy":"The same cos45 minus1e-6 threshold is retained; the guard now uses normalized rather than raw dot."}
(HERE/"normal-length-red-green.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2))
