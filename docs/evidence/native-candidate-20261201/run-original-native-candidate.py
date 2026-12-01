#!/usr/bin/env python3
"""Observe the unchanged producer; terminate only its descendants below 900 MiB."""
import hashlib
import json
import os
from pathlib import Path
import resource
import signal
import subprocess
import time

PROOF = Path('/tmp/lumo-release-20261201/native-agent')
ROOT = Path('/workspace/library-files/lumo-build-staging-20261201-dpsfccii/native-agent')
SOURCE = ROOT / 'source'
WORK = ROOT / 'producer-work-a21a8b30'
OUTPUT = ROOT / 'candidate-a21a8b30'
COMMIT = 'a21a8b3013bd5b114dc1bf81823d93bb8013fd1a'
FLOOR = 900 * 1024 ** 2
REASON = ('Same policy-pinned engine and identical asset, scene, art, evidence, project, export and CI trees as actual 9616 producer '
          '(max RSS 1087420 KiB). All 61 changed or added files total 1431045 bytes. Full source and fresh work/output are ext4; '
          'original disk and all product gates unchanged. External monitor stops only owned processes below 900 MiB available.')

def write(path, value):
    path.write_text(json.dumps(value, indent=2) + '\n')

def memory():
    rows = dict(line.split(':', 1) for line in Path('/proc/meminfo').read_text().splitlines())
    return int(rows['MemAvailable'].strip().split()[0]) * 1024

def owned_descendants(parent):
    parents = {}
    for path in Path('/proc').iterdir():
        if not path.name.isdigit():
            continue
        try:
            raw = (path / 'stat').read_text().rsplit(')', 1)[1].split()
            parents[int(path.name)] = int(raw[1])
        except (OSError, ValueError, IndexError):
            continue
    found = {parent}
    while True:
        added = {pid for pid, ppid in parents.items() if ppid in found} - found
        if not added:
            return sorted(found - {parent}, reverse=True)
        found.update(added)

def signal_owned(parent, sig):
    affected = []
    for pid in owned_descendants(parent):
        try:
            os.kill(pid, sig)
            affected.append(pid)
        except ProcessLookupError:
            pass
    return affected

doctor = json.loads((PROOF / 'native-doctor-2048-01.json').read_text())
assert doctor['resource_preflight_passed'] is True
assert doctor['reservation']['disk_free_bytes'] == 8589934592
assert doctor['reservation']['memory_available_bytes'] == 2147483648
assert not WORK.exists() and not OUTPUT.exists()
assert not (SOURCE / '.godot').exists()
env = os.environ.copy()
env.update(GIT_NO_LAZY_FETCH='1', GIT_OPTIONAL_LOCKS='0', GIT_TERMINAL_PROMPT='0', PYTHONDONTWRITEBYTECODE='1')
assert subprocess.check_output(['git', '-C', str(SOURCE), 'rev-parse', 'HEAD'], env=env, text=True).strip() == COMMIT
assert not subprocess.check_output(['git', '-C', str(SOURCE), 'status', '--porcelain=v1', '--untracked-files=all'], env=env)
command = [str(ROOT / 'tools/python/bin/python'), '-B', 'tools/cloud/lumo_candidate.py', 'pck', '--commit', COMMIT,
           '--output', str(OUTPUT), '--tools-directory', str(ROOT / 'tools'), '--work-directory', str(WORK),
           '--memory-budget-mib', '2048', '--budget-reason', REASON]
record = {'command': command, 'cwd': str(SOURCE), 'source_commit': COMMIT,
          'started_at': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
          'external_memory_abort_floor_bytes': FLOOR, 'resource_abort': None,
          'producer_modified': False, 'remote_refs_modified': False,
          'monitor_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
write(PROOF / 'native-producer-running.json', record)
start = time.monotonic()
minimum = memory()
with (PROOF / 'native-producer.log').open('wb') as log, (PROOF / 'native-producer-resources.jsonl').open('w') as metrics:
    proc = subprocess.Popen(command, cwd=SOURCE, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    aborted_at = None
    while proc.poll() is None:
        available = memory()
        minimum = min(minimum, available)
        row = {'elapsed_seconds': round(time.monotonic() - start, 3), 'available_memory_bytes': available,
               'disk_free_bytes': os.statvfs(ROOT).f_bavail * os.statvfs(ROOT).f_frsize}
        if available < FLOOR and aborted_at is None:
            aborted_at = time.monotonic()
            affected = signal_owned(proc.pid, signal.SIGTERM)
            record['resource_abort'] = {'observed_available_bytes': available, 'floor_bytes': FLOOR,
                                        'first_signalled_owned_descendants': affected}
            if not affected:
                proc.terminate()
            write(PROOF / 'native-producer-running.json', record)
            row['event'] = 'external_resource_abort_own_processes_only'
        elif aborted_at is not None and time.monotonic() - aborted_at > 3:
            signal_owned(proc.pid, signal.SIGKILL)
            if time.monotonic() - aborted_at > 8 and proc.poll() is None:
                proc.kill()
        metrics.write(json.dumps(row) + '\n')
        metrics.flush()
        time.sleep(0.5)
    code = proc.wait()
record.update(exit_code=code, finished_at=time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
              elapsed_seconds=round(time.monotonic() - start, 3), minimum_available_memory_bytes=minimum,
              max_child_rss_kib=resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)
write(PROOF / 'native-producer-result.json', record)
print(json.dumps(record), flush=True)
raise SystemExit(code if record['resource_abort'] is None else 137)
