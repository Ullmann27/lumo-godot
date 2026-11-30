from pathlib import Path
from datetime import datetime, timezone
import hashlib
import json
import os
import re
import resource
import shutil
import signal
import subprocess
import time

SOURCE = Path("/workspace/scratch/a419059a55eb/lumo-intro-staging-20261130")
SNAPSHOT = Path("/run/lumo-intro-e6df-snapshot-20261130-v1")
OUT = Path("/run/lumo-intro-e6df-frame-20261130-v2")
PREFLIGHT = Path(__file__).with_name("preflight-denoise-off.json")
PROCESS_CAP = 2 * 1024**3
OUTPUT_CAP = 128 * 1024**2
RAM_RESERVE = 512 * 1024**2
PAGE = os.sysconf("SC_PAGE_SIZE")


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def available():
    return next(int(row.split()[1]) * 1024 for row in
                Path("/proc/meminfo").read_text().splitlines()
                if row.startswith("MemAvailable:"))


def process_group_rss(pid):
    rss = 0
    for item in Path("/proc").iterdir():
        if not item.name.isdigit():
            continue
        try:
            text = (item / "stat").read_text()
            fields = text[text.rfind(")") + 2:].split()
            if int(fields[3]) == pid:
                rss += max(0, int(fields[21])) * PAGE
        except (OSError, ValueError, IndexError):
            continue
    return rss


def main():
    initial = json.loads(PREFLIGHT.read_text())
    assert initial["allowed"] is True
    assert not OUT.exists() and not OUT.is_symlink()
    assert available() >= PROCESS_CAP + OUTPUT_CAP + RAM_RESERVE
    assert shutil.disk_usage(OUT.parent).free >= OUTPUT_CAP + 128 * 1024**2
    before = {str(SOURCE / row["path"]): row["sha256"]
              for row in initial["sources"]}
    before[initial["blender"]["path"]] = initial["blender"]["sha256"]
    for path in [SNAPSHOT / "execution.json", SNAPSHOT / "capture.log",
                 SNAPSHOT / "scene/snapshot.json",
                 SNAPSHOT / "scene/original-scene.glb"]:
        before[str(path)] = sha(path)
    for path, expected in before.items():
        assert sha(Path(path)) == expected, path
    OUT.mkdir()
    (OUT / "config").mkdir()
    (OUT / "cwd").mkdir()
    (OUT / "preflight.json").write_text(json.dumps(initial, indent=2) + "\n")
    command = [
        initial["blender"]["path"], "--background", "--factory-startup",
        "--threads", "2", "--python-exit-code", "1",
        "--python", str(SOURCE / "tools/lumo_kart_art/film/render_action_snapshot.py"),
        "--", "--snapshot", str(SNAPSHOT), "--output", str(OUT / "frame.png"),
        "--width", "640", "--samples", "8", "--threads", "2", "--denoise", "off",
    ]
    environment = dict(os.environ)
    environment.update(OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="2",
                       MKL_NUM_THREADS="2", NUMEXPR_NUM_THREADS="2",
                       BLENDER_USER_CONFIG=str(OUT / "config"))
    environment.pop("DISPLAY", None)
    environment.pop("WAYLAND_DISPLAY", None)
    started = time.monotonic()
    started_at = datetime.now(timezone.utc).isoformat()
    failures = []
    timed_out = False
    memory_min = available()
    peak_observed = 0
    rows = []
    with (OUT / "blender.log").open("xb") as log:
        process = subprocess.Popen(command, cwd=OUT / "cwd", env=environment,
                                   stdout=log, stderr=subprocess.STDOUT,
                                   start_new_session=True)
        while True:
            memory = available()
            memory_min = min(memory_min, memory)
            rss = process_group_rss(process.pid)
            peak_observed = max(peak_observed, rss)
            output_bytes = sum(p.stat().st_size for p in OUT.rglob("*") if p.is_file())
            elapsed = time.monotonic() - started
            rows.append({"elapsed_seconds": elapsed, "mem_available_bytes": memory,
                         "own_rss_bytes": rss, "output_bytes": output_bytes})
            if process.poll() is not None:
                break
            reason = None
            if elapsed > 120:
                timed_out = True
                reason = "120-second execution budget exhausted"
            elif rss > PROCESS_CAP:
                reason = "Observed own RSS exceeded the 2-GiB process budget"
            elif output_bytes > OUTPUT_CAP:
                reason = "Observed output exceeded the 128-MiB growth budget"
            elif memory < RAM_RESERVE:
                reason = "Global available memory fell below the 512-MiB reserve"
            if reason:
                failures.append(reason)
                os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait(timeout=5)
                break
            time.sleep(0.25)
        code = process.wait()
    if code != 0:
        failures.append(f"Original Blender exit code: {code}")
    log_text = (OUT / "blender.log").read_text(errors="strict")
    suspicious = [line for line in log_text.splitlines()
                  if re.search(r"(?:ERROR|Error:|WARNING|Warning:|Traceback|Segmentation fault)", line)]
    failures.extend(suspicious)
    image = OUT / "frame.png"
    rendered = OUT / "frame.json"
    if not image.is_file() or not rendered.is_file():
        failures.append("Actual image or renderer receipt missing")
    else:
        result = json.loads(rendered.read_text())
        if result["image_sha256"] != sha(image):
            failures.append("Rendered image differs from original renderer receipt")
        if (result["width"], result["height"], result["samples"], result["threads"]) != (640, 360, 8, 2):
            failures.append("Unexpected render budget/settings")
        if result.get("denoising_requested") != "off" or result.get("denoising_enabled") is not False:
            failures.append("Explicit raw-probe denoising setting was not honored")
        if result["capture_status"] != "captured":
            failures.append("Renderer did not accept the supervised source snapshot")
    for path, expected in before.items():
        if sha(Path(path)) != expected:
            failures.append("Original source/input changed: " + path)
    report = {
        "schema": "lumo.kart-one-frame-execution/v1",
        "status": "rendered" if not failures else "failed",
        "authoring_commit": "994d8660b73b1077a9c6472404d457dbc45d3b56",
        "snapshot_authoring_commit": "e6dfc3ee34820e87455e0c09e6931263af199ad3",
        "explicit_denoising": "off",
        "product_commit": "9616e292c468cea6022351d0eae527248b30d3bf",
        "started_at": started_at,
        "finished_at": datetime.now(timezone.utc).isoformat(),
        "command": command, "exit_code": code, "timed_out": timed_out,
        "elapsed_seconds": time.monotonic() - started,
        "children_peak_rss_kib": resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,
        "peak_observed_rss_bytes": peak_observed,
        "minimum_available_memory_bytes": memory_min,
        "input_sha256_before_and_after": before,
        "supervisor_sha256": sha(Path(__file__)),
        "failures": failures,
        "native_raster_equivalent": False,
        "full_film_accepted": False,
        "visual_review": "not_supplied",
        "files": [
            {"path": str(p.relative_to(OUT)), "bytes": p.stat().st_size, "sha256": sha(p)}
            for p in sorted(OUT.rglob("*")) if p.is_file()
        ],
    }
    (OUT / "execution.json").write_text(json.dumps(report, indent=2) + "\n")
    (OUT / "resources.json").write_text(json.dumps(rows, indent=2) + "\n")
    print(json.dumps({key: report[key] for key in (
        "status", "exit_code", "elapsed_seconds", "children_peak_rss_kib",
        "minimum_available_memory_bytes", "failures",
    )}))
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())
