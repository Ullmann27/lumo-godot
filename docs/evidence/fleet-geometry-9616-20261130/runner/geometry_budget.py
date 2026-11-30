"""Fixed resource admission for the original complete fleet probes."""
from pathlib import Path
import json
import os
import signal
import subprocess
import sys
import time
from datetime import datetime, timezone

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent / "support"))
import run_monitored_apk as watch

GIB = 1024 ** 3
MIB = 1024 ** 2

def now():
    return datetime.now(timezone.utc).isoformat()

def atomic_json(path, value):
    path = Path(path)
    temporary = path.with_name(path.name + ".new")
    with temporary.open("x") as handle:
        json.dump(value, handle, indent=2)
        handle.write("\n")
    os.replace(temporary, path)

def memory_available():
    for line in Path("/proc/meminfo").read_text().splitlines():
        if line.startswith("MemAvailable:"):
            return int(line.split()[1]) * 1024
    raise RuntimeError("MemAvailable is not observable")

def live_identity(pid, expected_start):
    try:
        text = Path("/proc", str(pid), "stat").read_text()
        fields = text[text.rfind(")") + 2:].split()
        return int(fields[19]) == expected_start and fields[0] not in ("Z", "X", "x")
    except (OSError, ValueError, IndexError):
        return False

def allocated_bytes(root):
    total = 0
    seen = set()
    root = Path(root)
    for directory, dirs, files in os.walk(root, followlinks=False):
        for name in dirs + files:
            path = Path(directory) / name
            info = path.lstat()
            if path.is_symlink():
                raise RuntimeError("Unexpected output symlink: " + str(path))
            identity = (info.st_dev, info.st_ino)
            if identity not in seen:
                total += info.st_blocks * 512
                seen.add(identity)
    return total

def evaluate(*, mem_available, disk_free, process_cap, output_cap, global_floor,
             output_used=0, pss=0, memory_credit=0, missing_live_pss=False):
    remaining_output = max(0, output_cap - output_used)
    remaining_process = max(0, process_cap - memory_credit)
    needed = remaining_output + remaining_process + global_floor
    failures = []
    if missing_live_pss:
        failures.append("live_process_pss_unavailable")
    if pss > process_cap:
        failures.append("process_pss_cap_exceeded")
    if output_used > output_cap:
        failures.append("new_output_cap_exceeded")
    if mem_available < needed:
        failures.append("insufficient_observed_memory_reserve")
    if disk_free < remaining_output + 64 * MIB:
        failures.append("insufficient_output_filesystem_reserve")
    return {"allowed": not failures, "failures": failures,
            "mem_available_bytes": mem_available, "required_memory_bytes": needed,
            "process_pss_bytes": pss, "verified_private_memory_credit_bytes": memory_credit,
            "remaining_process_bytes": remaining_process, "output_used_bytes": output_used,
            "remaining_output_bytes": remaining_output, "disk_free_bytes": disk_free}

def run(command, *, directory, record_dir, output_root, output_cap,
        timeout, process_cap=2 * GIB, global_floor=GIB, env=None):
    """Run only the supplied original probe. Never relabel an infrastructure stop."""
    record_dir, output_root = Path(record_dir), Path(output_root)
    record_dir.mkdir(parents=True, exist_ok=False)
    output_root.mkdir(parents=True, exist_ok=True)
    initial_bytes = allocated_bytes(output_root)
    initial = evaluate(
        mem_available=memory_available(),
        disk_free=os.statvfs(output_root).f_bavail * os.statvfs(output_root).f_frsize,
        process_cap=process_cap, output_cap=output_cap, global_floor=global_floor)
    atomic_json(record_dir / "admission.json", initial)
    if not initial["allowed"]:
        result = {"status": "BLOCKED_RESOURCES", "started": False, "admission": initial,
                  "command": command, "geometry_accepted": False}
        atomic_json(record_dir / "execution.json", result)
        return result
    started_at, started = now(), time.monotonic()
    observed, child, blocked, stop_at = {}, None, None, None
    peak_pss = peak_rss = peak_output = 0
    minimum_memory = initial["mem_available_bytes"]
    missing_observations = []
    exit_code = None
    with (record_dir / "stdout.log").open("xb", buffering=0) as log, \
         (record_dir / "resources.jsonl").open("x") as resources:
        try:
            child = subprocess.Popen(command, cwd=directory, env=env, stdout=log,
                                     stderr=subprocess.STDOUT, start_new_session=True)
            identity = watch.processes().get(child.pid)
            if identity is None or identity["ppid"] != os.getpid():
                raise RuntimeError("Cannot bind the original process identity")
            observed[child.pid] = identity["start"]
            print(json.dumps({"phase": record_dir.name, "pid": child.pid,
                              "status": "started", "at": started_at}), flush=True)
            last_notice = started
            while True:
                rows = watch.processes()
                pids = watch.owned(rows, child.pid, observed)
                memory = watch.owned_memory_credit(rows, pids)
                # A child may disappear between snapshots. Only a still-live
                # identical PID with missing PSS is a missing observation.
                live_missing = [pid for pid in memory["missing_pid_observations"]
                                if live_identity(pid, observed.get(pid))]
                rss = sum(rows[pid]["rss"] for pid in pids)
                used = max(0, allocated_bytes(output_root) - initial_bytes)
                free = os.statvfs(output_root)
                assessment = evaluate(
                    mem_available=memory_available(), disk_free=free.f_bavail * free.f_frsize,
                    process_cap=process_cap, output_cap=output_cap, global_floor=global_floor,
                    output_used=used, pss=memory["pss_bytes"],
                    memory_credit=memory["credited_bytes"],
                    missing_live_pss=bool(live_missing))
                peak_pss = max(peak_pss, memory["pss_bytes"])
                peak_rss = max(peak_rss, rss)
                peak_output = max(peak_output, used)
                minimum_memory = min(minimum_memory, assessment["mem_available_bytes"])
                sample = {"at": now(), "elapsed_seconds": time.monotonic() - started,
                          "pids": sorted(pids), "rss_bytes": rss, "memory": memory,
                          "live_missing_pss": live_missing, "budget": assessment}
                resources.write(json.dumps(sample) + "\n")
                resources.flush()
                if live_missing:
                    missing_observations.append(sample["at"])
                # Preserve a final observed violation even when the child has
                # just exited successfully.
                if blocked is None and not assessment["allowed"]:
                    blocked = {"kind": "resource_budget", "sample": sample}
                if blocked is None and time.monotonic() - started > timeout:
                    blocked = {"kind": "timeout", "seconds": timeout}
                if child.poll() is not None:
                    exit_code = child.returncode
                    break
                if blocked is not None and stop_at is None:
                    watch.stop_original_child(child, observed, signal.SIGTERM)
                    stop_at = time.monotonic()
                if stop_at is not None and time.monotonic() - stop_at >= 5:
                    watch.stop_original_child(child, observed, signal.SIGKILL)
                if time.monotonic() - last_notice >= 30:
                    print(json.dumps({"phase": record_dir.name, "elapsed_seconds": sample["elapsed_seconds"],
                                      "pss_bytes": memory["pss_bytes"], "output_bytes": used,
                                      "mem_available_bytes": assessment["mem_available_bytes"],
                                      "blocked": blocked is not None}), flush=True)
                    last_notice = time.monotonic()
                time.sleep(0.5)
        except BaseException as error:
            blocked = blocked or {"kind": "supervisor_error", "error": str(error)}
            raise
        finally:
            if child is not None:
                watch.stop_original_child(child, observed, signal.SIGTERM)
                if child.poll() is None:
                    try:
                        child.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        watch.stop_original_child(child, observed, signal.SIGKILL)
                        child.wait(timeout=5)
                exit_code = child.returncode
            result = {
                "status": "BLOCKED_INFRASTRUCTURE" if blocked else
                          ("PROCESS_PASS" if exit_code == 0 else "PROCESS_FAILURE"),
                "started": child is not None, "started_at": started_at, "finished_at": now(),
                "elapsed_seconds": time.monotonic() - started,
                "command": command, "cwd": str(directory), "return_code": exit_code,
                "blocked": blocked, "process_pss_cap_bytes": process_cap,
                "output_cap_bytes": output_cap, "global_memory_floor_bytes": global_floor,
                "timeout_seconds": timeout, "peak_sampled_pss_bytes": peak_pss,
                "peak_sampled_rss_bytes": peak_rss, "peak_new_output_bytes": peak_output,
                "minimum_observed_mem_available_bytes": minimum_memory,
                "sampling_interval_seconds": 0.5,
                "unobserved_shorter_spikes_not_excluded": True,
                "missing_observation_times": missing_observations,
                "geometry_accepted": False}
            atomic_json(record_dir / "execution.json", result)
    return result

