"""Isolated original-source -> driver-opening -> real-engine review pipeline.

The runner never pushes. It installs candidates only into its disposable CI
checkout, records source and generated hashes, and always leaves visual/device
acceptance separate from numerical clearance.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tarfile
import time
import urllib.error
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
ARTIFACT_ID = 15318241364
ARTIFACT_SHA256 = "1ee9c875bc1da7956567b838b04cb55367b3a460fd082958a47f5917c1a4d464"
CAPTURE_SHA256 = "3163c9ecd83b6c4372fd8bd8774c2e2d91f5a013c192425bd7cc293f8cdf090c"
BLENDER_VERSION = "4.3.2"
BLENDER_ARCHIVE = "blender-4.3.2-linux-x64.tar.xz"
BLENDER_BYTES = 368852356
BLENDER_RELEASES = (
    "https://mirror.clarkson.edu/blender/release/Blender4.3/",
    "https://ftp.halifax.rwth-aachen.de/blender/release/Blender4.3/",
    "https://mirrors.ocf.berkeley.edu/blender/release/Blender4.3/",
)
BLENDER_MIRROR_REGISTRY = "https://projects.blender.org/infrastructure/mirror/wiki"
GODOT_VERSION = "4.6.3.stable.official.7d41c59c4"
PHASES = ["seated", "left", "right", "drift", "boost", "jump", "landing", "hit", "celebrate"]


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def json_file(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n")


def download(url, destination):
    request = urllib.request.Request(url, headers={"User-Agent": "LUMO-Kart-Driver-Review"})
    with urllib.request.urlopen(request, timeout=60) as response, destination.open("wb") as target:
        shutil.copyfileobj(response, target, length=1024 * 1024)


def install_blender(output):
    if os.environ.get("GITHUB_ACTIONS") != "true":
        raise ValueError("Tool installation is restricted to the authorized Actions runner")
    folder = Path(os.environ["RUNNER_TEMP"]) / "lumo-driver-blender-4.3.2"
    folder.mkdir(parents=True, exist_ok=True)
    archive = folder / BLENDER_ARCHIVE
    checksum_file = folder / "blender-4.3.2.sha256"
    attempts = []
    selected_release = None
    for release in BLENDER_RELEASES:
        try:
            download(release + checksum_file.name, checksum_file)
            matches = [row.split()[0] for row in checksum_file.read_text().splitlines()
                       if len(row.split()) >= 2 and row.split()[-1].lstrip("*") == BLENDER_ARCHIVE]
            if len(matches) != 1 or len(matches[0]) != 64:
                raise ValueError("Official Blender release checksum entry is missing")
            download(release + BLENDER_ARCHIVE, archive)
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, OSError) as error:
            attempts.append({"release_url": release, "error_type": type(error).__name__,
                             "http_status": getattr(error, "code", None)})
            json_file(output / "blender_download_attempts.json", attempts)
            continue
        digest = sha256(archive)
        if digest != matches[0].lower() or archive.stat().st_size != BLENDER_BYTES:
            raise ValueError("Official Blender 4.3.2 archive failed checksum/size verification")
        selected_release = release
        break
    if selected_release is None:
        raise RuntimeError("The registered public Blender mirrors were unavailable; see blender_download_attempts.json")
    with tarfile.open(archive) as source:
        source.extractall(folder, filter="data")
    binary_dir = folder / "blender-4.3.2-linux-x64"
    version = subprocess.check_output([str(binary_dir / "blender"), "--version"], text=True).splitlines()[0]
    if version != "Blender " + BLENDER_VERSION:
        raise ValueError("Unexpected Blender binary version: " + version)
    with Path(os.environ["GITHUB_PATH"]).open("a") as env_path:
        env_path.write(str(binary_dir) + "\n")
    json_file(output / "blender_setup.json", {"version": version, "archive": BLENDER_ARCHIVE,
              "release_url": selected_release, "official_mirror_registry": BLENDER_MIRROR_REGISTRY,
              "download_attempts": attempts, "sha256": digest, "bytes": BLENDER_BYTES,
              "checksum_method": "Exact 4.3.2 filename and byte size, matched against its official release SHA256 manifest."})
    archive.unlink()


def compact_original_capture(output, repository):
    if repository != "Ullmann27/lumo-godot":
        raise ValueError("Unexpected source repository")
    original = output / "original-driver.zip"
    log = output / "source-download.log"
    # gh follows GitHub's artifact redirect without exposing the token in
    # arguments or logs. GH_TOKEN is the existing Actions read-only token.
    with original.open("wb") as data, log.open("wb") as errors:
        subprocess.run(["gh", "api", "--method", "GET",
                        "repos/%s/actions/artifacts/%d/zip" % (repository, ARTIFACT_ID)],
                       stdout=data, stderr=errors, check=True, timeout=300)
    actual_sha = sha256(original)
    if actual_sha != ARTIFACT_SHA256:
        raise ValueError("Original driver artifact SHA256 mismatch")
    compact = output / "selected_driver_skins.zip"
    seen, index = {}, []
    with zipfile.ZipFile(original) as source, zipfile.ZipFile(compact, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as target:
        def write(name, data):
            entry = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o600 << 16
            target.writestr(entry, data, compresslevel=6)
        raw_capture = source.read("tail/captures.json")
        if hashlib.sha256(raw_capture).hexdigest() != CAPTURE_SHA256:
            raise ValueError("Measured capture index SHA256 mismatch")
        capture = json.loads(raw_capture)
        if capture["status"] != "PASS" or capture["failures"]:
            raise ValueError("Source geometry acquisition did not pass")
        if capture["phases"] != PHASES or len(capture["designs"]) != 24 or len(capture["samples"]) != 648:
            raise ValueError("Original source matrix is incomplete")
        for sample in capture["samples"]:
            if sample["lod"] != 0:
                continue
            if Path(sample["skin"]).name != sample["skin"]:
                raise ValueError("Unexpected source skin path")
            path = "tail/" + sample["skin"]
            raw = source.read(path)
            count, = struct.unpack_from("<I", raw)
            if count != capture["topology"][0]["vertex_count"] or len(raw) != 4 + 12 * count:
                raise ValueError("Invalid original skin vector count")
            digest = hashlib.sha256(raw).hexdigest()
            if digest not in seen:
                seen[digest] = path
                write(path, raw)
            index.append({"key": sample["key"], "file": seen[digest], "sha256": digest})
        if len(seen) != 27 or len(index) != 216:
            raise ValueError("Expected 27 real unique skins and 216 design/pose assignments")
        write("skin_index.json", json.dumps(index))
        write("tail/captures.json", raw_capture)
    source_observations = [{key: row.get(key) for key in
                            ("key", "phase", "clip", "clip_seconds", "driver_airborne", "hit_amount", "landing_amount")}
                           for row in capture["samples"] if row["lod"] == 0 and row["design"] in ("comet", "glider", "turbo")]
    original.unlink()
    result = {"artifact_id": ARTIFACT_ID, "workflow_run": 46280289667, "commit": "08e2799",
              "artifact_sha256": actual_sha, "capture_index_sha256": CAPTURE_SHA256,
              "compact_sha256": sha256(compact), "unique_skins": len(seen), "assignments": len(index),
              "source_pose_observations": source_observations,
              "source_observation_limit": "Missing/decayed historical reaction flags are retained as recorded. They are not promoted to a current hit/jump proof; the new current-engine capture asserts those states separately."}
    json_file(output / "source_acquisition.json", result)
    for name, digest in capture["asset_sha256"].items():
        path = ROOT / name.removeprefix("res://")
        if not path.is_file() or sha256(path) != digest:
            raise ValueError("Original source asset differs from measured capture: " + name)
    return compact, capture


def execute(output, stages, name, command, timeout, marker=None):
    log = output / (name + ".log")
    started = time.monotonic()
    timed_out = False
    full_command = ["/usr/bin/time", "-v"] + [str(value) for value in command]
    with log.open("wb") as stream:
        try:
            result = subprocess.run(full_command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                    timeout=timeout, check=False)
            code = result.returncode
        except subprocess.TimeoutExpired:
            code = -1
            timed_out = True
    text = log.read_text(errors="replace")
    ok = code == 0 and not timed_out and (marker is None or marker in text)
    row = {"stage": name, "status": "PASS" if ok else "FAIL", "exit_code": code,
           "timeout": timed_out, "elapsed_seconds": time.monotonic() - started,
           "required_marker": marker, "log": log.name,
           "command": [str(value) for value in command]}
    stages.append(row)
    json_file(output / "stages.json", stages)
    print(json.dumps({key: row[key] for key in ("stage", "status", "exit_code", "elapsed_seconds")}), flush=True)
    return ok



def write_candidate_meshy_manifest(source_root, candidate, designs, output):
    """Retain the established manifest schema; update only changed near bytes."""
    relative = Path("assets/kart/production/meshy/manifest.json")
    source = source_root / relative
    original_bytes = source.read_bytes()
    manifest = json.loads(original_bytes)
    changed = []
    for row in manifest["vehicles"]:
        if row["id"] not in designs:
            continue
        near_path = Path(row["path"])
        expected = Path("assets/kart/production/meshy") / (row["id"] + ".glb")
        if near_path != expected:
            raise ValueError("Unexpected near-hull manifest path")
        original_near = source_root / near_path
        authored_near = candidate / near_path
        if original_near.stat().st_size != row["bytes"] or sha256(original_near) != row["sha256"]:
            raise ValueError("Source near hull differs from its existing manifest")
        before = {"sha256": row["sha256"], "bytes": row["bytes"]}
        row["sha256"] = sha256(authored_near)
        row["bytes"] = authored_near.stat().st_size
        changed.append({"id": row["id"], "path": row["path"], "original": before,
                        "authored": {"sha256": row["sha256"], "bytes": row["bytes"]}})
    expected_changed = {design for design in designs
        if (candidate / "assets/kart/production/meshy" / (design + ".glb")).is_file()}
    if {row["id"] for row in changed} != expected_changed:
        raise ValueError("The existing near manifest did not account for every changed hull")
    target = candidate / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    if changed:
        target.write_text(json.dumps(manifest, indent=2) + "\n")
    else:
        target.write_bytes(original_bytes)
    record = {"source_manifest_sha256": hashlib.sha256(original_bytes).hexdigest(),
              "candidate_manifest_sha256": sha256(target), "changed_near_hulls": changed,
              "unchanged_contract": "Same manifest schema and garage entries; only selected vehicle bytes/sha256 are changed.",
              "derived_lod_contract": "assets/kart/production/tail_passage/lod_families.json"}
    json_file(output / "candidate_manifest_provenance.json", record)
    return relative



def acquire_original_13b_surfaces(output, repository):
    """Extract only the already-recorded source GLBs and unmodified render arrays."""
    if repository != "Ullmann27/lumo-godot":
        raise ValueError("Unexpected original surface repository")
    artifact = output / "original-13b-driver.zip"
    expected_archive = "dc4e4c9013f7b8ee5645f0eda2cab287324bcff637ba69a62216dcc3268f720f"
    expected_capture = "4b56c8f6eb571399cf79d81a9c8237f078c31ff16e60447f921fd54e8f7df8ee"
    folder = output / "original_13b_surface_reference"
    folder.mkdir(parents=True, exist_ok=True)
    with artifact.open("wb") as target, (folder / "download.log").open("wb") as log:
        subprocess.run(["gh", "api", "--method", "GET",
                        "repos/%s/actions/artifacts/15329659668/zip" % repository],
                       stdout=target, stderr=log, check=True, timeout=300)
    if artifact.stat().st_size != 61034531 or sha256(artifact) != expected_archive:
        raise ValueError("Original 13b driver artifact bytes differ")
    paths = {0: "assets/kart/production/meshy/comet.glb",
             1: "assets/kart/production/tail_passage/lods/comet_lod1.glb",
             2: "assets/kart/production/tail_passage/lods/comet_lod2.glb"}
    records = []
    with zipfile.ZipFile(artifact) as archive:
        raw_capture = archive.read("driver-authoring/current_engine_skin/captures.json")
        if hashlib.sha256(raw_capture).hexdigest() != expected_capture:
            raise ValueError("Original 13b capture index differs")
        capture = json.loads(raw_capture)
        if capture["status"] != "PASS" or capture["failures"] \
                or capture["vehicle_geometry_contract"] != "unsnapped_gpu_triangles_v1" \
                or len(capture["samples"]) != 27:
            raise ValueError("Original 13b render acquisition is not the exact recorded matrix")
        for level, relative in paths.items():
            pose = next(row for row in capture["samples"] if row["key"] == "comet_seated_lod%d" % level)
            pieces = [row for row in pose["pieces"] if row["node"].endswith("/MeshyLOD%d_comet" % level)]
            if len(pieces) != 1:
                raise ValueError("Original selected 13b render hull is ambiguous")
            geometry = capture["vehicle_geometries"][pieces[0]["geometry"]]
            name = geometry["file"]
            if Path(name).name != name or not name.startswith("vehicle_mesh_") or not name.endswith(".bin"):
                raise ValueError("Original recorded render geometry path is invalid")
            raw = archive.read("driver-authoring/current_engine_skin/" + name)
            if len(raw) > 16 * 1024 * 1024:
                raise ValueError("Original selected render geometry exceeded the declared bound")
            mesh_path = folder / name
            mesh_path.write_bytes(raw)
            source_path = folder / relative
            source_path.parent.mkdir(parents=True, exist_ok=True)
            source_path.write_bytes(archive.read("driver-authoring/candidate/" + relative))
            expected_source = capture["asset_sha256"]["res://" + relative]
            if sha256(source_path) != expected_source:
                raise ValueError("Original 13b candidate GLB differs from its recorded current render capture")
            records.append({"level": level, "path": "res://" + relative, "source_file": relative,
                            "source_sha256": expected_source, "geometry_file": name,
                            "geometry_sha256": sha256(mesh_path), "triangles": geometry["triangle_count"]})
    artifact.unlink()
    manifest = {"source_run_id": 46310958944, "source_commit": "13b590208a1e588b2ee6808625ea4d914d45761a",
                "artifact_id": 15329659668, "archive_sha256": expected_archive,
                "capture_sha256": expected_capture, "assets": records,
                "scope": "Unmodified original 13b Float32 GLBs and recorded rendered triangles; no replay."}
    json_file(folder / "reference.json", manifest)
    return folder / "reference.json"


def inspect_surface_import_contract(args, output, stages, candidate, families, blender_command):
    """A source-bound, compression-only import control; never a hidden fallback."""
    assets = sorted({"res://" + family["near_path"] for family in families}
                    | {"res://" + level["path"] for family in families for level in family["levels"]})
    family_designs = {family["design"] for family in families}
    fleet_only = set(args.designs.split(",")) - family_designs
    assets = sorted(set(assets) | {"res://assets/kart/production/fleet/" + design + ".glb"
                                  for design in fleet_only})
    if not assets:
        raise ValueError("No actual production hulls selected for the import contract")
    script = "res://scripts/tests/kart_import_surface_probe.gd"
    probe = [sys.executable, ROOT / "tools/run_godot_probe.py"]
    common = [args.godot, "--path", ROOT, "--single-threaded-scene", "--headless",
              "--script", script, "--"]
    tool = ROOT / "tools/lumo_kart_art/review/verify_imported_driver_surfaces.py"
    if not execute(output, stages, "imported_surface_gate_regression",
                   blender_command + [tool.with_name("test_imported_driver_surfaces.py")],
                   120, "[DriverImportSurfaceGate] PASS 3"):
        return False, {}
    reference_arguments = []
    if args.designs == "comet" and not args.current_driver_operands:
        reference_arguments = ["--reference-manifest", acquire_original_13b_surfaces(output, args.repository)]
    before_dir = output / "import_surface_before"
    before_report = output / "import_surface_before.json"
    after_dir = output / "import_surface_after"
    after_report = output / "import_surface_after.json"
    if not execute(output, stages, "capture_original_import_surfaces",
                   probe + ["--timeout", "180", "--required", "[DriverImportSurface] PASS",
                            "--log", output / "import-surface-before-probe.log", "--"] + common
                   + ["--assets=" + ",".join(assets), "--output=" + str(before_dir)],
                   210, "[DriverImportSurface] PASS"):
        return False, {}
    if not execute(output, stages, "compare_source_and_original_import_surfaces",
                   blender_command + [tool, "--", "--capture", before_dir, "--source-root", ROOT,
                                      "--output", before_report] + reference_arguments,
                   300, "[DriverImportTopology] CAPTURED"):
        return False, {}
    before = json.loads(before_report.read_text())
    repairs = before["repair_assets"]
    actual_report = before_report
    if repairs:
        if not set(repairs).issubset(assets):
            raise ValueError("Import control selected an unrelated asset")
        if not execute(output, stages, "apply_explicit_compression_control",
                       probe + ["--timeout", "90", "--required", "[DriverImportSurface] PASS",
                                "--log", output / "import-control-probe.log", "--"] + common
                       + ["--assets=" + ",".join(repairs), "--disable-compression",
                          "--output=" + str(output / "import_compression_control")],
                       120, "[DriverImportSurface] PASS"):
            return False, {}
        if not execute(output, stages, "reimport_only_changed_compression_settings",
                       [sys.executable, ROOT / "tools/quality_refresh/run_acceptance.py",
                        "--godot", args.godot, "--output", output / "controlled-import",
                        "--import-project", "--timeout", "900"], 1000):
            return False, {}
        if not execute(output, stages, "capture_controlled_import_surfaces",
                       probe + ["--timeout", "180", "--required", "[DriverImportSurface] PASS",
                                "--log", output / "import-surface-after-probe.log", "--"] + common
                       + ["--assets=" + ",".join(assets), "--output=" + str(after_dir)],
                       210, "[DriverImportSurface] PASS"):
            return False, {}
        if not execute(output, stages, "verify_exact_compression_control_causality",
                       blender_command + [tool, "--", "--capture", after_dir, "--source-root", ROOT,
                                          "--before", before_report, "--output", after_report],
                       300, "[DriverImportTopology] CAPTURED"):
            return False, {}
        actual_report = after_report
    actual = json.loads(actual_report.read_text())
    manifest = {"schema_version": 1, "revision": "closed_driver_surface_import_v1",
                "before_report_sha256": sha256(before_report),
                "actual_report_sha256": sha256(actual_report),
                "cause_status": actual["status"], "files": [],
                "limits": "Exact selected base render-surface import only: each coherent Meshy member or each separate named Fleet LOD0/1/2 primary hull. Buffer counts cover these primary hulls only. Existing automatic LOD and texture options were held constant for the controlled cause comparison. Current skin/contact checks still include visible non-primary pieces; actual visual and device acceptance remain separate."}
    for asset in actual["assets"]:
        if not asset["imported"]["closed"]:
            raise ValueError("Unclosed imported hull cannot enter the candidate")
        relative = Path(asset["path"].removeprefix("res://") + ".import")
        target = candidate / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / relative, target)
        manifest["files"].append({"source_path": asset["path"].removeprefix("res://"),
                                  "source_sha256": asset["source_sha256"], "path": relative.as_posix(),
                                  "sha256": sha256(target), "bytes": target.stat().st_size,
                                  "force_disable_compression": bool(asset["import_options"].get("meshes/force_disable_compression", False)),
                                  "generate_lods": bool(asset["import_options"].get("meshes/generate_lods", True)),
                                  "render_buffer_bytes": asset["render_buffer_bytes"]})
    relative = Path("assets/kart/production/tail_passage/surface_imports.json")
    json_file(candidate / relative, manifest)
    json_file(ROOT / relative, manifest)
    json_file(output / "surface_import_contract.json", manifest)
    return True, manifest



def inspect_explicit_lod_contract(args, output, stages, candidate, compression_contract, blender_command):
    """A separate follow-up: keep proven Float32 boundaries and only authored LODs."""
    entries = compression_contract["files"]
    if not entries or any(row["force_disable_compression"] is not True for row in entries):
        raise ValueError("Every selected new hull needs its independently measured uncompressed import before LOD-owner control")
    if any(row["generate_lods"] is not True for row in entries):
        raise ValueError("This controlled comparison requires the unchanged automatic-LOD baseline")
    assets = sorted("res://" + row["source_path"] for row in entries)
    if len(set(assets)) != len(entries):
        raise ValueError("Duplicate selected hull in the explicit LOD-owner control")
    tools = ROOT / "tools/lumo_kart_art/review"
    if not execute(output, stages, "explicit_lod_owner_regression",
                   blender_command + [tools / "test_explicit_driver_lods.py"], 120):
        return False, {}
    if not execute(output, stages, "import_contract_transport_regression",
                   [sys.executable, tools / "test_driver_import_contract.py"],
                   60, "[DriverImportContractTests] PASS 8"):
        return False, {}
    before_dir = output / "import_surface_after"
    compression_report = output / "import_surface_after.json"
    if not compression_report.is_file():
        before_dir = output / "import_surface_before"
        compression_report = output / "import_surface_before.json"
    probe = [sys.executable, ROOT / "tools/run_godot_probe.py"]
    common = [args.godot, "--path", ROOT, "--single-threaded-scene", "--headless",
              "--script", "res://scripts/tests/kart_import_surface_probe.gd", "--"]
    if not execute(output, stages, "apply_explicit_authored_lod_ownership",
                   probe + ["--timeout", "90", "--required", "[DriverImportSurface] PASS",
                            "--log", output / "explicit-lod-control-probe.log", "--"] + common
                   + ["--assets=" + ",".join(assets), "--disable-generated-lods",
                      "--output=" + str(output / "explicit_lod_control")],
                   120, "[DriverImportSurface] PASS"):
        return False, {}
    if not execute(output, stages, "reimport_only_changed_generated_lod_settings",
                   [sys.executable, ROOT / "tools/quality_refresh/run_acceptance.py",
                    "--godot", args.godot, "--output", output / "explicit-lod-import",
                    "--import-project", "--timeout", "900"], 1000):
        return False, {}
    actual_dir = output / "import_surface_explicit_lods"
    if not execute(output, stages, "capture_explicit_authored_lod_surfaces",
                   probe + ["--timeout", "180", "--required", "[DriverImportSurface] PASS",
                            "--log", output / "explicit-lod-surface-probe.log", "--"] + common
                   + ["--assets=" + ",".join(assets), "--output=" + str(actual_dir)],
                   210, "[DriverImportSurface] PASS"):
        return False, {}
    owner_report = output / "explicit_lod_owner.json"
    if not execute(output, stages, "verify_exact_base_surfaces_without_internal_lods",
                   blender_command + [tools / "verify_explicit_driver_lods.py", "--",
                                      "--before-capture", before_dir, "--capture", actual_dir,
                                      "--compression-report", compression_report,
                                      "--source-root", ROOT, "--output", owner_report],
                   300, "[DriverExplicitLOD] PASS"):
        return False, {}
    preserved = output / "compression_surface_import_contract.json"
    json_file(preserved, compression_contract)
    contract_path = output / "surface_import_contract.json"
    if not execute(output, stages, "bind_exact_explicit_lod_import_contract",
                   [sys.executable, tools / "build_driver_import_contract.py",
                    "--source-root", ROOT, "--owner-report", owner_report,
                    "--compression-report", compression_report,
                    "--surface-capture", actual_dir / "capture.json", "--output", contract_path],
                   60, "[DriverImportContract] PASS"):
        return False, {}
    manifest = json.loads(contract_path.read_text())
    for row in manifest["files"]:
        relative = Path(row["path"])
        source = ROOT / relative
        if sha256(source) != row["sha256"] or source.stat().st_size != row["bytes"]:
            raise ValueError("Controlled import changed before candidate packaging")
        target = candidate / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    relative = Path("assets/kart/production/tail_passage/surface_imports.json")
    json_file(candidate / relative, manifest)
    json_file(ROOT / relative, manifest)
    return True, manifest


def run_review(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    candidate = output / "candidate"
    stages = []
    report = {"status": "FAIL", "accepted": False, "engine_checked": False, "device_checked": False,
              "stages": stages, "remaining": ["Visual inspection of the actual engine views and seat/pedal support",
                                             "Full 24-design revision after the Comet review",
                                             "Continuous-animation, equipped-parts and target-device checks"]}
    result = False
    try:
        if os.environ.get("GITHUB_ACTIONS") != "true":
            raise ValueError("This authoring review mutates only an authorized disposable Actions checkout")
        designs = args.designs.split(",")
        if len(set(designs)) != len(designs) or any(not value for value in designs):
            raise ValueError("Invalid design selection")
        report["designs"] = designs
        author_timeout = max(1800, len(designs) * 360)
        capture_timeout = max(900, len(designs) * 180)
        geometry_timeout = max(1200, len(designs) * 240)
        report["source_commit"] = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        engine = subprocess.check_output([args.godot, "--version"], text=True).strip()
        blender = subprocess.check_output([args.blender, "--version"], text=True).splitlines()[0]
        if engine != GODOT_VERSION or blender != "Blender " + BLENDER_VERSION:
            raise ValueError("Engine/authoring version does not match the pinned tested versions")
        report.update({"godot": engine, "blender": blender, "render_resolution": [1280, 720],
                       "renderer": "Godot OpenGL Compatibility, Mesa software rendering on Linux",
                       "performance_scope": "No Fold7 or 60-FPS acceptance is asserted."})
        compact, capture = compact_original_capture(output, args.repository)
        if any(design not in capture["designs"] for design in designs):
            raise ValueError("Selected design was not in the measured source")
        b = [args.blender, "-b", "-t", "1", "--python-exit-code", "1", "--python"]
        tools = ROOT / "tools/lumo_kart_art/review"
        donor_arguments = []
        if args.current_driver_operands:
            donor_output = output / "current_operand_donors"
            if not execute(output, stages, "import_current_original_donor_assets",
                           [sys.executable, ROOT / "tools/quality_refresh/run_acceptance.py",
                            "--godot", args.godot, "--output", output / "donor-import",
                            "--import-project", "--timeout", "900"], 1000):
                return False
            if not execute(output, stages, "current_corrected_operand_donor_capture",
                           [sys.executable, ROOT / "tools/run_godot_probe.py",
                            "--timeout", "900", "--required", "[TailFleet] CAPTURE PASS",
                            "--log", output / "donor-capture-probe.log", "--",
                            args.godot, "--path", ROOT, "--single-threaded-scene", "--headless",
                            "--script", "res://scripts/tests/kart_tail_fleet_capture.gd", "--",
                            "--designs=comet,glider,turbo", "--lods=1", "--output=" + str(donor_output)],
                           1000, "[TailFleet] CAPTURE PASS"):
                return False
            if not execute(output, stages, "current_operand_union_regression",
                           b + [tools / "test_driver_operand_union.py"], 120,
                           "[DriverOperandUnion] PASS 3"):
                return False
            donor_arguments = ["--current-capture", donor_output]
            report["current_operand_donor_capture_sha256"] = sha256(donor_output / "captures.json")
        derived = candidate / "assets/kart/production/tail_passage/r02_driver_clearance.json"
        if not execute(output, stages, "derive_measured_driver_spaces",
                       b + [tools / "build_driver_clearance_spec.py", "--", "--capture", compact,
                            "--source-root", ROOT, "--output", derived] + donor_arguments, 600, "MEASURED_OPERANDS_AUTHORED"):
            return False
        build = b + [tools / "build_tail_passage.py", "--", "--source-root", ROOT,
                     "--output-root", candidate, "--spec", derived, "--report", output / "asset_build.json"]
        for design in designs:
            build += ["--only", design]
        if not execute(output, stages, "author_actual_hulls", build, author_timeout):
            return False
        build_report = json.loads((output / "asset_build.json").read_text())
        if build_report["status"] != "ASSETS_AUTHORED_NOT_RUNTIME_ACCEPTED" or build_report["failures"]:
            raise ValueError("The exported candidate is incomplete")
        expected_assets = {Path("assets/kart/production/fleet") / (design + ".glb") for design in designs}
        expected_assets.update(Path("assets/kart/production/meshy") / (design + ".glb") for design in designs
                               if "res://assets/kart/production/meshy/" + design + ".glb" in capture["asset_sha256"])
        built_assets = {Path(row["path"]) for row in build_report["results"]}
        if built_assets != expected_assets:
            raise ValueError("Wrong candidate asset set")
        lod_ok = execute(output, stages, "author_coherent_opened_hull_lods",
                         b + [tools / "build_driver_lod_family.py", "--", "--candidate-root", candidate,
                              "--spec", derived, "--designs", args.designs, "--report", output / "lod_build.json"],
                         author_timeout, "[DriverLODFamily] LOD_CANDIDATES_AUTHORED_NOT_ACCEPTED")
        if not lod_ok:
            return False
        lod_build = json.loads((output / "lod_build.json").read_text())
        expected_families = {design for design in designs
            if "res://assets/kart/production/meshy/" + design + ".glb" in capture["asset_sha256"]}
        if lod_build["failures"] or {f["design"] for f in lod_build["families"]} != expected_families:
            raise ValueError("The coherent LOD family set is incomplete")
        for family in lod_build["families"]:
            if sorted(row["level"] for row in family["levels"]) != [1, 2]:
                raise ValueError("The coherent LOD family has missing or duplicated levels")
            for row in family["levels"]:
                relative = Path(row["path"])
                expected_path = Path("assets/kart/production/tail_passage/lods") / (
                    "%s_lod%d.glb" % (family["design"], row["level"]))
                if relative != expected_path or sha256(candidate / relative) != row["sha256"]:
                    raise ValueError("Unexpected derived LOD member")
                expected_assets.add(relative)
        offline_ok = execute(output, stages, "exported_body_and_tail_clearance",
                             b + [tools / "verify_tail_passage_export.py", "--", "--capture", compact,
                                  "--candidate-root", candidate, "--original-root", ROOT,
                                  "--designs", args.designs, "--require-coherent-lods", "--output", output / "exported_clearance.json"],
                             geometry_timeout, "[TailPassageExport] OFFLINE_CANDIDATE_PASS")
        # Even a collision failure deserves genuine review images. Only a
        # complete structurally exported candidate reaches this isolated step.
        manifest_path = write_candidate_meshy_manifest(ROOT, candidate, designs, output)
        install_paths = list(sorted(expected_assets)) + [manifest_path]
        install_paths += [Path("scripts/games/kart_driver_fit_bounds.gd"),
                          Path("assets/kart/production/tail_passage/runtime_fit.json"),
                          Path("assets/kart/production/tail_passage/r02_driver_clearance.json"),
                          Path("assets/kart/production/tail_passage/lod_families.json"),
                          Path("scripts/games/kart_driver_lod_family.gd")]
        installed = {}
        for relative in install_paths:
            source = candidate / relative
            if not source.is_file():
                raise ValueError("Missing candidate installation member: " + str(relative))
            target = ROOT / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
            installed[str(relative)] = sha256(target)
        report["installed_candidate_sha256"] = installed
        json_file(output / "installed_candidate.json", {"source_commit": report["source_commit"],
                   "scope": "Generated files installed only into this isolated runner; no push",
                   "files_sha256": installed})
        import_ok = execute(output, stages, "import_actual_candidate",
                            [sys.executable, ROOT / "tools/quality_refresh/run_acceptance.py",
                             "--godot", args.godot, "--output", output / "import",
                             "--import-project", "--timeout", "900"], 1000)
        if not import_ok:
            return False
        compression_ok, compression_contract = inspect_surface_import_contract(
            args, output, stages, candidate, lod_build["families"], b)
        if not compression_ok:
            return False
        report["compression_only_import_contract"] = compression_contract
        surface_import_ok, surface_contract = inspect_explicit_lod_contract(
            args, output, stages, candidate, compression_contract, b)
        if not surface_import_ok:
            return False
        report["surface_import_contract"] = surface_contract
        for row in surface_contract.get("files", []):
            installed[row["path"]] = row["sha256"]
        if surface_contract:
            installed["assets/kart/production/tail_passage/surface_imports.json"] = sha256(
                candidate / "assets/kart/production/tail_passage/surface_imports.json")
        report["installed_candidate_sha256"] = installed
        json_file(output / "installed_candidate.json", {"source_commit": report["source_commit"],
                  "scope": "Generated candidates and measured import controls in the disposable runner; no push",
                  "files_sha256": installed})
        pose_output = output / "current_engine_skin"
        visual_output = output / "current_engine_views"
        probe = [sys.executable, ROOT / "tools/run_godot_probe.py"]
        common = [args.godot, "--path", ROOT, "--single-threaded-scene"]
        sole_api_ok = execute(output, stages, "original_skin_buffer_regression",
                              probe + ["--timeout", "90", "--required", "[KartSoleSkin] PASS 2",
                               "--log", output / "sole-skin-probe.log", "--"] + common + ["--headless",
                               "--script", "res://scripts/tests/kart_sole_skin_test.gd"],
                              120, "[KartSoleSkin] PASS 2")
        render_geometry_ok = execute(output, stages, "unsnapped_render_geometry_regression",
                                     probe + ["--timeout", "90", "--required", "[KartVisibleGeometry] PASS 4",
                                      "--log", output / "render-geometry-probe.log", "--"] + common + ["--headless",
                                      "--script", "res://scripts/tests/kart_visible_geometry_test.gd"],
                                     120, "[KartVisibleGeometry] PASS 4")
        # Images precede the final geometric gate so failed candidates remain
        # inspectable; captured images alone never turn clearance into PASS.
        images_ok = execute(output, stages, "render_current_driver_views",
                            probe + ["--timeout", str(capture_timeout), "--required", "[TailFleetVisual] CAPTURE PASS",
                             "--log", output / "views-probe.log", "--", "xvfb-run", "-a", "-s",
                             "-screen 0 1280x720x24"] + common + ["--audio-driver", "Dummy",
                             "--rendering-method", "gl_compatibility", "--resolution", "1280x720",
                             "--script", "res://scripts/tests/kart_tail_fleet_visual_capture.gd", "--",
                             "--designs=" + args.designs, "--lods=0,1,2", "--require-coherent-lods", "--output=" + str(visual_output)],
                            capture_timeout + 100, "[TailFleetVisual] CAPTURE PASS")
        if images_ok:
            visual = json.loads((visual_output / "visual_index.json").read_text())
            expected = len(designs) * 9 * 3 * 4
            if visual["failures"] or len(visual["samples"]) != expected or visual["expected_images"] != expected:
                raise ValueError("The actual visual review matrix is incomplete")
            report["captured_images"] = expected
        capture_ok = execute(output, stages, "capture_current_driver_skin",
                             probe + ["--timeout", str(capture_timeout), "--required", "[TailFleet] CAPTURE PASS",
                              "--log", output / "skin-probe.log", "--"] + common + ["--headless",
                              "--script", "res://scripts/tests/kart_tail_fleet_capture.gd", "--",
                              "--designs=" + args.designs, "--lods=0,1,2", "--require-coherent-lods", "--output=" + str(pose_output)],
                             capture_timeout + 100, "[TailFleet] CAPTURE PASS")
        regression_ok = execute(output, stages, "clearance_gate_regression",
                                b + [tools / "test_tail_fleet_geometry.py"], 120,
                                "[TailFleetGeometryGate] PASS 16")
        support_gate_ok = execute(output, stages, "physical_support_gate_regression",
                                  b + [tools / "test_driver_support_geometry.py"], 120,
                                  "[DriverSupportGate] PASS 5")
        current_ok = False
        if capture_ok and regression_ok and support_gate_ok and sole_api_ok and render_geometry_ok:
            current_ok = execute(output, stages, "current_engine_body_and_tail_clearance",
                                 b + [tools / "verify_tail_fleet.py", "--", "--samples", pose_output,
                                      "--require-body-clearance", "--require-physical-support", "--require-closed-production-hulls",
                                      "--output", output / "current_clearance.json"],
                                 geometry_timeout, "[TailFleetBVH] PASS")
        report["engine_checked"] = capture_ok and images_ok
        result = all((lod_ok, offline_ok, import_ok, images_ok, capture_ok, regression_ok, support_gate_ok, sole_api_ok, render_geometry_ok, surface_import_ok, current_ok))
        report["status"] = "NUMERICAL_CANDIDATE_PASS_VISUAL_REVIEW_PENDING" if result else "FAIL"
        return result
    except Exception as error:
        report["exception"] = {"type": type(error).__name__, "message": str(error)}
        print("Driver authoring review failed:", type(error).__name__, str(error), flush=True)
        return False
    finally:
        report["stages"] = stages
        report["source_code_sha256"] = {
            str(path.relative_to(ROOT)): sha256(path) for path in [
                ROOT / "tools/lumo_kart_art/review/build_driver_clearance_spec.py",
                ROOT / "tools/lumo_kart_art/review/test_driver_operand_union.py",
                ROOT / "tools/lumo_kart_art/review/build_tail_passage.py",
                ROOT / "tools/lumo_kart_art/review/build_driver_lod_family.py",
                ROOT / "scripts/games/kart_driver_lod_family.gd",
                ROOT / "tools/lumo_kart_art/review/gltf_mesh_geometry.py",
                ROOT / "tools/lumo_kart_art/review/verify_tail_passage_export.py",
                ROOT / "tools/lumo_kart_art/review/verify_tail_fleet.py",
                ROOT / "tools/lumo_kart_art/review/verify_imported_driver_surfaces.py",
                ROOT / "tools/lumo_kart_art/review/test_imported_driver_surfaces.py",
                ROOT / "tools/lumo_kart_art/review/verify_explicit_driver_lods.py",
                ROOT / "tools/lumo_kart_art/review/test_explicit_driver_lods.py",
                ROOT / "tools/lumo_kart_art/review/build_driver_import_contract.py",
                ROOT / "tools/lumo_kart_art/review/test_driver_import_contract.py",
                ROOT / "scripts/tests/kart_import_surface_probe.gd",
                ROOT / "scripts/games/kart_production_vehicle.gd",
                ROOT / "scripts/games/kart_production_lumo_seat.gd",
                ROOT / "scripts/games/kart_lumo_control_fit.gd",
                ROOT / "scripts/games/kart_lumo_sole_skin.gd",
                ROOT / "scripts/tests/kart_sole_skin_test.gd",
                ROOT / "scripts/tests/kart_visible_geometry_test.gd",
                ROOT / "scripts/games/kart_visible_geometry.gd",
                ROOT / "scripts/games/kart_driver_cockpit.gd",
                ROOT / "scripts/characters/lumo/lumo_kart_animation_adapter.gd",
                ROOT / "scripts/tests/kart_tail_fleet_capture.gd",
                ROOT / "scripts/tests/helpers/kart_driver_skin_probe.gd",
                ROOT / "scripts/tests/kart_tail_fleet_visual_capture.gd",
            ] if path.exists()}
        json_file(output / "authoring_review.json", report)
        print("[DriverAuthoring]", report["status"], flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install-blender", action="store_true")
    parser.add_argument("--output", type=Path, default=ROOT / "quality-proof/driver-authoring")
    parser.add_argument("--repository", default="Ullmann27/lumo-godot")
    parser.add_argument("--designs", default="comet")
    parser.add_argument("--current-driver-operands", action="store_true",
                        help="Capture all current corrected platform poses before authoring the fleet")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--blender", default="blender")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.install_blender:
        install_blender(args.output)
    else:
        raise SystemExit(0 if run_review(args) else 1)
