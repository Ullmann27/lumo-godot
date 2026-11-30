from pathlib import Path
import hashlib, json, sys
out = Path("/tmp/lumo-feedback-identity-review-20261129")
old = Path("/tmp/lumo-feedback-schema1-original")
new = Path("/workspace/scratch/9cef84347a83/lumo-feedback-mount-candidate/project/assets/kart/production/meshy_feedback")
project = new.parents[3]
expected = json.loads((out / "schema1-tree-entries.json").read_text())
report = json.loads((out / "resource-identity.json").read_text())
a = json.loads((old / "manifest.json").read_text())
b = json.loads((new / "manifest.json").read_text())
checks, failures, records = 0, [], []
def check(ok, label):
    global checks
    checks += 1
    if not ok:
        failures.append(label)
def blob(raw):
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
def identity(path):
    raw=path.read_bytes()
    return {"git_blob":blob(raw), "sha256":hashlib.sha256(raw).hexdigest(), "bytes":len(raw)}
by_basename={Path(v["path"]).name:v for v in expected}
check(len(by_basename)==43, "baseline tree exactly 42 resources and one manifest")
check({v.name for v in old.glob("*.res")}=={v.name for v in new.glob("*.res")}=={f"{r['identity']}.res" for r in report["resources"]}, "exact complete resource file set")
for name, entry in sorted(by_basename.items()):
    actual=identity(old/name)
    check(actual["git_blob"]==entry["sha"] and actual["bytes"]==entry["size"], "schema1 original source blob "+name)
    records.append({"path":entry["path"],"expected_72cd_git_blob":entry["sha"],"old":actual,"new":identity(new/name)})
check(report["checks"]==2362 and report["resource_count"]==42 and report["failures"]==[], "complete real loader result")
for row in report["resources"]:
    name=row["identity"]+".res"
    check(identity(old/name)["sha256"]==row["old_file_sha256"], "loader-bound original bytes "+name)
    check(identity(new/name)["sha256"]==row["new_file_sha256"], "loader-bound final bytes "+name)
    check(row["old_geometry_fingerprint"]==row["new_geometry_fingerprint"], "recomputed geometry identity "+name)
    check(all(v["equal"] and v["old_variant_sha256"]==v["new_variant_sha256"] for v in row["metadata"].values()), "all immutable metadata "+name)
    check(all(v["equal"] and v["old_variant_sha256"]==v["new_variant_sha256"] for s in row["surface_data"] for v in s["fields"].values()), "all actual raw surface fields "+name)
check(set(a)==set(b), "manifest top-level fields unchanged")
check(a["schema_version"]==1 and b["schema_version"]==2, "manifest schema1 to schema2")
check(a["complete"] is True and b["complete"] is True and a["failures"]==b["failures"]==[], "both complete manifests")
check(a["engine"]==b["engine"]==report["engine"], "same exact engine for schema1/schema2/independent loader")
expected_body={"all_other_raw_bytes_exact":True,"kind":"raw_tbn_angle_u16_v1","known_surface_format":34896613399,"maximum_tbn_angle_u16_delta":1,"same_tangent_handedness":True,"unknown_formats":"exact_raw_fingerprint"}
check(b["contract"]==dict(a["contract"],body_binding=expected_body), "only declared bounded body binding added to contract")
check(set(a["generator_sources"])==set(b["generator_sources"]), "generator path set identical")
for path,sha in b["generator_sources"].items():
    check(identity(project/path)["sha256"]==sha, "actual generator source "+path)
check(a["generator_sources"]["scripts/games/kart_production_vehicle.gd"]==b["generator_sources"]["scripts/games/kart_production_vehicle.gd"], "production source unchanged")
check([x["id"] for x in a["vehicles"]]==[x["id"] for x in b["vehicles"]] and len(a["vehicles"])==14, "same ordered 14-family set")
for first, second in zip(a["vehicles"], b["vehicles"]):
    name=first["id"]
    check(set(first)==set(second)=={"id","outputs","sources"}, "vehicle field set "+name)
    check(first["sources"]==second["sources"], "all original source references "+name)
    check(len(first["outputs"])==len(second["outputs"])==3, "all three LOD outputs "+name)
    for source,sha in second["sources"].items():
        check(identity(project/source)["sha256"]==sha, "actual exact source GLB "+source)
    for x,y in zip(first["outputs"],second["outputs"]):
        check({k:v for k,v in x.items() if k!="sha256"}=={k:v for k,v in y.items() if k!="sha256"}, "canonical path, LOD, triangle and mount counts "+y["path"])
        check(identity(old/Path(x["path"]).name)["sha256"]==x["sha256"], "old manifest output binding "+x["path"])
        check(identity(new/Path(y["path"]).name)["sha256"]==y["sha256"], "new manifest output binding "+y["path"])
check(identity(old/"manifest.json")["git_blob"]=="7d82fc1588652a6577d720de9a6670365632ec8a", "old manifest original git blob")
check(identity(new/"manifest.json")["git_blob"]=="85fd6fb16516bdc50f2b374249db72f977c23d95", "new manifest frozen runtime-agent git blob")
final={
"schema":"lumo-feedback-independent-schema-identity-binding-v1",
"status":"PASS" if not failures else "FAIL",
"baseline":{"repository":"Ullmann27/lumo-godot","commit":"72cd124f37d7bca04bcb4d772718176cf0baacc2","tree":"434d36f03d19c57b299b0b5e7db3241fc5977bf2","source_tree_truncated":False},
"checks":checks,"failures":failures,
"actual_loader":{"checks":report["checks"],"resources":report["resource_count"],"failures":report["failures"],"report_file":identity(out/"resource-identity.json"),"source_file":identity(out/"compare_feedback_resources.gd"),"original_log":identity(out/"engine.log"),"observed_pass_marker":True,"exit_code_not_independently_recorded":True},
"original_manifest":identity(old/"manifest.json"),"final_manifest":identity(new/"manifest.json"),
"permitted_resource_metadata_changes":["feedback_schema","feedback_body_reference","feedback_generator_sha256"],
"observed_manifest_changes":["schema_version: 1 -> 2","contract.body_binding added with exact fixed policy","generator source hashes for helper and generator","output file SHA256 reflecting changed metadata"],
"new_body_contract":expected_body,
"same_actual_light_buffers":True if not failures else None,
"same_mounts_transforms_source_references":True if not failures else None,
"same_complete_original_body_fingerprints":True if not failures else None,
"no_import_or_bake_performed_by_review":True,
"limitation":"This is exact preservation of the existing prepared light geometry and metadata across schema upgrade; it is not a new visual, Android, frame-rate or whole-product acceptance.",
"files":records
}
(out/"source-and-manifest-binding.json").write_text(json.dumps(final,indent=2,sort_keys=True)+"\n")
print(json.dumps({"status":final["status"],"checks":checks,"failures":failures,"original_manifest":final["original_manifest"],"final_manifest":final["final_manifest"],"report":identity(out/"source-and-manifest-binding.json")},indent=2))
sys.exit(1 if failures else 0)
