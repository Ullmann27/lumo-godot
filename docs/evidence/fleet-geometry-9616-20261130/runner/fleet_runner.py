#!/usr/bin/env python3
"""Bound, sequential packed-resource diagnostic; never a replacement for dual CI."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile
import importlib.util

sys.dont_write_bytecode = True
from geometry_budget import GIB, MIB, atomic_json, memory_available, run

HERE = Path(__file__).resolve().parent
REVIEW = HERE.parent / "root-binding-review-20261130"
ORIGINAL = Path("/workspace/library-files/lumo-production-a5882150/native")
CANDIDATE = Path("/run/lumo-native-candidate-9616e292")
WORK = Path("/run/lumo-fleet-geometry-20261130")
BASE = "9616e292c468cea6022351d0eae527248b30d3bf"
BASE_TREE = "52cad126b397c48ee0cba916d00aaa2f2acaf3e0"
FIX = "0281237fa0a025ab855e4ccf6c465c582f9727ee"
PCK_SHA = "4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db"
PCK_BYTES = 479107220
MANIFEST_SHA = "2e4e574facb1bfb57d88c35d5bc30fb19413864be4cdd3f9019c8456c6d9b21f"
ENGINE = Path("/workspace/library-files/lumo-production-a5882150/godot/Godot_v4.6.3-stable_linux.x86_64")
ENGINE_SHA = "f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3"
ADAPTER = "scripts/characters/lumo/lumo_kart_animation_adapter.gd"
KUPFER = "assets/kart/production/fleet/kupferpfeil.glb"
ENV_KEYS = ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS",
            "NUMEXPR_NUM_THREADS", "BLIS_NUM_THREADS")
PROCESS_CAP = 1536 * MIB

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def sha(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as handle:
        for block in iter(lambda: handle.read(MIB), b""):
            h.update(block)
    return h.hexdigest()

def read(path):
    return json.loads(Path(path).read_text())

def verify_bytes(data, row):
    require(len(data) == row["bytes"], "Byte length differs: " + row["path"])
    require(hashlib.sha256(data).hexdigest() == row["sha256"], "SHA differs: " + row["path"])
    if "git_blob" in row:
        git = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        require(git == row["git_blob"], "Git blob differs: " + row["path"])

def source_manifest():
    path = CANDIDATE / "source-files.json"
    require(sha(path) == MANIFEST_SHA, "Canonical source manifest changed")
    candidate = read(CANDIDATE / "candidate.json")
    require(candidate["source"]["commit"] == BASE and candidate["source"]["tree"] == BASE_TREE,
            "Candidate source identity differs")
    require(candidate["artifact"]["sha256"] == PCK_SHA and candidate["artifact"]["bytes"] == PCK_BYTES,
            "Candidate PCK declaration differs")
    require(candidate["release_accepted"] is False, "This diagnostic cannot change acceptance")
    return {row["path"]: row for row in read(path)}

def original_assets(manifest):
    rows = list(read(HERE / "local-original-asset-objects.json")["rows"])
    rows.append(manifest[KUPFER])
    require(len(rows) == 118 and len({row["path"] for row in rows}) == 118,
            "The complete original 118-resource roster is required")
    for row in rows:
        expected = manifest[row["path"]]
        require(all(row[k] == expected[k] for k in ("bytes", "sha256", "git_blob")),
                "Asset row differs from canonical manifest: " + row["path"])
    return sorted(rows, key=lambda row: row["path"])

def zip_entry(archive, path, data, entries):
    require(path not in entries and not path.startswith("/") and ".." not in Path(path).parts,
            "Repeated or unsafe overlay path")
    info = zipfile.ZipInfo(path, date_time=(2026, 11, 30, 0, 0, 0))
    info.compress_type = zipfile.ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    archive.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=3)
    entries[path] = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}

def add_script(archive, relative, data, entries):
    zip_entry(archive, relative, data, entries)
    remap = ('[remap]\npath="res://' + relative + '"\n').encode()
    zip_entry(archive, relative + ".remap", remap, entries)

def prepare():
    require(not WORK.exists(), "Fresh preparation directory required")
    require(memory_available() >= 2 * GIB, "Insufficient memory for bounded source preparation")
    stat = os.statvfs(HERE)
    require(stat.f_bavail * stat.f_frsize >= 256 * MIB, "Insufficient preparation filesystem space")
    manifest = source_manifest()
    contract_path = REVIEW / "prepared/tools/lumo_kart_art/review/root_binding_matrix_contract.json"
    contract = read(contract_path)
    require(sha(ENGINE) == ENGINE_SHA, "Godot executable differs from original pin")
    require((CANDIDATE / "lumo3d.pck").stat().st_size == PCK_BYTES
            and sha(CANDIDATE / "lumo3d.pck") == PCK_SHA, "PCK bytes differ")
    rows = original_assets(manifest)
    WORK.mkdir()
    (WORK / "original-tools").mkdir()
    shutil.copyfile(contract_path, WORK / "contract.json")
    envelope = REVIEW / "prepared/tools/lumo_kart_art/review/verify_root_binding_matrix.py"
    shutil.copyfile(envelope, WORK / "verify_root_binding_matrix.py")
    code_rows = read(HERE / "input-code-sha256.json")
    tool_rows = [row for row in code_rows if row.get("kind") == "unchanged_original_tool"]
    tools = {}
    for row in tool_rows:
        data = (ORIGINAL / row["path"]).read_bytes()
        verify_bytes(data, row)
        require(manifest[row["path"]]["sha256"] == row["sha256"], "Tool differs from 9616")
        destination = WORK / "original-tools" / Path(row["path"]).name
        destination.write_bytes(data)
        tools[destination.name] = {"path": str(destination), "sha256": row["sha256"]}
    common_entries = {}
    proc = subprocess.Popen(["git", "-C", str(ORIGINAL), "cat-file", "--batch"],
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        with zipfile.ZipFile(HERE / "original-resources-and-probe.zip", "x") as archive:
            for row in rows:
                if row["path"] == KUPFER:
                    data = (HERE / "kupferpfeil-9616.glb").read_bytes()
                else:
                    proc.stdin.write((row["git_blob"] + "\n").encode())
                    proc.stdin.flush()
                    header = proc.stdout.readline().decode().strip().split()
                    require(header == [row["git_blob"], "blob", str(row["bytes"])],
                            "Original Git object unavailable: " + row["path"])
                    data = proc.stdout.read(row["bytes"])
                    require(proc.stdout.read(1) == b"\n", "Malformed Git batch delimiter")
                verify_bytes(data, row)
                zip_entry(archive, row["path"], data, common_entries)
            for path, digest in contract["code_sha256"].items():
                data = (REVIEW / "sources/9616" / path).read_bytes()
                require(hashlib.sha256(data).hexdigest() == digest == manifest[path]["sha256"],
                        "Original probe/product source differs: " + path)
                add_script(archive, path, data, common_entries)
        proc.stdin.close()
        require(proc.wait(timeout=10) == 0, "Git object reader failed")
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=5)
    overlays = {}
    for variant, reference in (("baseline", BASE), ("root-bound", FIX)):
        data = (REVIEW / "sources" / ("9616" if variant == "baseline" else "028") / ADAPTER).read_bytes()
        digest = contract["native_refs"][reference]["adapter_sha256"]
        require(hashlib.sha256(data).hexdigest() == digest, "Variant adapter differs")
        entries = {}
        path = WORK / (variant + "-adapter.zip")
        with zipfile.ZipFile(path, "x") as archive:
            add_script(archive, ADAPTER, data, entries)
        overlays[variant] = {"path": str(path), "sha256": sha(path), "entries": entries}
    common = HERE / "original-resources-and-probe.zip"
    preparation = {
        "schema": "lumo.fleet.packed-diagnostic-preparation/v1",
        "native_base": BASE, "base_tree": BASE_TREE, "candidate_adapter_ref": FIX,
        "pck": {"path": str(CANDIDATE / "lumo3d.pck"), "bytes": PCK_BYTES, "sha256": PCK_SHA},
        "source_manifest_sha256": MANIFEST_SHA,
        "engine": {"path": str(ENGINE), "sha256": ENGINE_SHA},
        "blender": {"path": "/usr/bin/blender", "sha256": sha("/usr/bin/blender")},
        "asset_sha256": {"res://" + row["path"]: row["sha256"] for row in rows},
        "common_overlay": {"path": str(common), "sha256": sha(common), "bytes": common.stat().st_size,
                           "entries": common_entries},
        "variant_overlays": overlays, "original_tools": tools,
        "contract_sha256": sha(WORK / "contract.json"),
        "envelope_sha256": sha(WORK / "verify_root_binding_matrix.py"),
        "starter_sha256": {p.name: sha(p) for p in HERE.glob("*.py")},
        "gd_starter_sha256": {p.name: sha(p) for p in HERE.glob("*.gd")},
        "process_watch_support": read(HERE / "support-source.json"),
        "fixed_limits": {"process_pss_bytes": PROCESS_CAP,
                         "capture_output_bytes": 512 * MIB,
                         "global_memory_floor_bytes": GIB,
                         "actual_required_peak_unknown": True,
                         "scope_reduction_allowed": False},
        "historical_capture_different": True, "historical_kupferpfeil_different": True,
        "provider_fresh_build": False, "geometry_accepted": False, "release_accepted": False}
    atomic_json(WORK / "preparation.json", preparation)
    shutil.copyfile(WORK / "preparation.json", HERE / "preparation.json")
    print(json.dumps({"status": "PREPARED_NO_ENGINE_RUN", "overlay_bytes": common.stat().st_size,
                      "original_assets": len(rows), "work": str(WORK)}))

def verify_preparation():
    prep = read(WORK / "preparation.json")
    require(prep == read(HERE / "preparation.json"), "Preparation evidence changed")
    require(prep["fixed_limits"]["process_pss_bytes"] == PROCESS_CAP,
            "The two comparisons must retain the same approved process cap")
    require(sha(CANDIDATE / "lumo3d.pck") == PCK_SHA, "PCK changed since preparation")
    require(sha(ENGINE) == ENGINE_SHA, "Engine changed since preparation")
    require(sha(prep["blender"]["path"]) == prep["blender"]["sha256"], "Blender changed since preparation")
    for row in prep["process_watch_support"]:
        require(sha(HERE / row["path"]) == row["sha256"], "Reviewed process watcher changed")
    for overlay in [prep["common_overlay"], *prep["variant_overlays"].values()]:
        require(sha(overlay["path"]) == overlay["sha256"], "Overlay changed")
    for value in prep["original_tools"].values():
        require(sha(value["path"]) == value["sha256"], "Original unchanged tool changed")
    require(sha(WORK / "contract.json") == prep["contract_sha256"], "Contract changed")
    require(sha(WORK / "verify_root_binding_matrix.py") == prep["envelope_sha256"], "Envelope changed")
    for key in ("starter_sha256", "gd_starter_sha256"):
        for name, digest in prep[key].items():
            require(sha(HERE / name) == digest, "Starter changed after preparation: " + name)
    return prep

def environment(case):
    env = dict(os.environ)
    env.update({key: "1" for key in ENV_KEYS})
    env.update({"PYTHONDONTWRITEBYTECODE": "1", "PYTHONUNBUFFERED": "1",
                "XDG_DATA_HOME": str(case / "profile/data"),
                "XDG_CONFIG_HOME": str(case / "profile/config"),
                "XDG_CACHE_HOME": str(case / "profile/cache")})
    return env

def execute(variant, mode, attempt=1):
    prep = verify_preparation()
    require(attempt > 0 and (mode == "verify-only" or attempt == 1), "Invalid diagnostic attempt")
    name = variant + (("-binding" + ("" if attempt == 1 else "-attempt-" + str(attempt)))
                      if mode == "verify-only" else "")
    case = WORK / name
    require(not case.exists(), "A previous diagnostic must remain untouched")
    case.mkdir()
    output = case / "capture"
    contract = read(WORK / "contract.json")
    code = dict(contract["code_sha256"])
    reference = BASE if variant == "baseline" else FIX
    code[ADAPTER] = contract["native_refs"][reference]["adapter_sha256"]
    control = {"mode": mode, "output": str(output),
               "binding_report": str(case / "binding.json"),
               "native_base": BASE, "adapter_ref": reference,
               "engine": contract["engine"], "code_sha256": code,
               "asset_sha256": prep["asset_sha256"],
               "overlays": [prep["common_overlay"], prep["variant_overlays"][variant]]}
    atomic_json(case / "control.json", control)
    marker = "[FleetBinding] PASS" if mode == "verify-only" else "[TailFleet] CAPTURE PASS"
    original = prep["original_tools"]["run_godot_probe.py"]["path"]
    limit = 120 if mode == "verify-only" else 1500
    cmd = [sys.executable, original, "--timeout", str(limit), "--required", marker,
           "--log", str(case / "original-capture.log"), "--",
           str(ENGINE), "--headless", "--single-threaded-scene",
           "--audio-driver", "Dummy", "--main-pack", str(CANDIDATE / "lumo3d.pck"),
           "--script", str(HERE / "fleet_bootstrap.gd"), "--",
           "--geometry-control=" + str(case / "control.json"), "--output=" + str(output)]
    result = run(cmd, directory=case, record_dir=case / "observer-capture",
                 output_root=case, output_cap=8 * MIB if mode == "verify-only" else 512 * MIB,
                 timeout=limit + 15, process_cap=PROCESS_CAP, env=environment(case))
    atomic_json(case / "capture-execution.json", result)
    verify_preparation()
    require(result.get("return_code") == 0 and result["status"] == "PROCESS_PASS",
            "Original capture/binding did not finish cleanly; preserve its exact blocked/error report")
    binding = read(case / "binding.json")
    require(binding["asset_sha256"] == prep["asset_sha256"] and
            binding["code_sha256"] == {"res://" + k: v for k, v in code.items()},
            "Runtime source/resource binding differs")
    require(sha(CANDIDATE / "lumo3d.pck") == PCK_SHA, "PCK changed during capture")
    if mode == "verify-only":
        print(json.dumps({"status": "BINDING_ONLY_PASS", "case": variant,
                          "geometry_accepted": False}))
        return
    capture = read(output / "captures.json")
    require(capture["asset_sha256"] == prep["asset_sha256"],
            "Actual full capture did not use exactly the 118 bound original assets")
    spec = importlib.util.spec_from_file_location("matrix_envelope", WORK / "verify_root_binding_matrix.py")
    envelope = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(envelope)
    check = envelope.validate_capture(capture, contract, reference)
    envelope.check_files(output, capture)
    check["capture_sha256"] = sha(output / "captures.json")
    check["all_original_asset_count"] = len(capture["asset_sha256"])
    atomic_json(case / "matrix-envelope.json", check)
    files = []
    for path in sorted(output.iterdir()):
        require(path.is_file() and not path.is_symlink(), "Unexpected capture output")
        files.append({"path": path.name, "bytes": path.stat().st_size, "sha256": sha(path)})
    atomic_json(case / "complete-capture-files.json", files)
    print(json.dumps({"status": "FULL_CAPTURE_ENVELOPE_PASS", "variant": variant,
                      "samples": len(capture["samples"]), "geometry_accepted": False}))

def bvh(variant, self_test=False):
    prep = verify_preparation()
    case = WORK / variant
    require((case / "matrix-envelope.json").is_file(), "A complete bound capture is required")
    for item in read(case / "complete-capture-files.json"):
        path = case / "capture" / item["path"]
        require(path.stat().st_size == item["bytes"] and sha(path) == item["sha256"],
                "Captured input changed before BVH")
    phase = "bvh-selftest" if self_test else "strict-bvh"
    tool = "test_tail_fleet_geometry.py" if self_test else "verify_tail_fleet.py"
    command = ["/usr/bin/blender", "-b", "-t", "1", "--python-exit-code", "1",
               "--python", prep["original_tools"][tool]["path"]]
    if not self_test:
        command += ["--", "--samples", str(case / "capture"),
                    "--output", str(case / "strict-bvh-report.json")]
    result = run(command, directory=WORK / "original-tools", record_dir=case / ("observer-" + phase),
                 output_root=case, output_cap=16 * MIB if self_test else 64 * MIB,
                 timeout=120 if self_test else 3600, process_cap=PROCESS_CAP, env=environment(case))
    atomic_json(case / (phase + "-execution.json"), result)
    verify_preparation()
    require(not result.get("blocked") and result.get("started"), "BVH infrastructure stage was blocked")
    if self_test:
        require(result["return_code"] == 0, "Original geometry self-test failed")
    else:
        report = read(case / "strict-bvh-report.json")
        require(report["sample_count"] == 648 and len(report["samples"]) == 648,
                "Strict verifier did not report the entire matrix")
        require(report["status"] in ("PASS", "FAIL"), "Unknown original BVH status")
        expected_exit = 0 if report["status"] == "PASS" else 1
        require(result["return_code"] == expected_exit
                and bool(report["failures"]) == bool(expected_exit),
                "Original verifier exit/status/failures disagree")
        require(sha(CANDIDATE / "lumo3d.pck") == PCK_SHA, "PCK changed during BVH")
        print(json.dumps({"status": report["status"], "samples": report["sample_count"],
                          "failure_entries": len(report["failures"]),
                          "native_base": BASE, "adapter_ref": BASE if variant == "baseline" else FIX,
                          "original_verifier_sha256": prep["original_tools"][tool]["sha256"],
                          "provider_accepted": False, "release_accepted": False}))
        return expected_exit
    return 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("prepare", "binding", "capture", "bvh-selftest", "bvh"))
    parser.add_argument("--case", choices=("baseline", "root-bound"))
    parser.add_argument("--attempt", type=int, default=1)
    args = parser.parse_args()
    if args.action == "prepare":
        require(args.case is None, "Preparation is shared by both cases")
        prepare()
    else:
        require(args.case is not None, "An explicit original/candidate case is required")
        if args.action in ("binding", "capture"):
            execute(args.case, "verify-only" if args.action == "binding" else "complete-capture", args.attempt)
        else:
            return bvh(args.case, args.action == "bvh-selftest")

if __name__ == "__main__":
    raise SystemExit(main())

