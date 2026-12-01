#!/usr/bin/env python3
"""Observe an unchanged local command; never create CI/provider success evidence."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import resource
import signal
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument('--name', required=True)
parser.add_argument('--timeout', type=int, required=True)
parser.add_argument('command', nargs=argparse.REMAINDER)
args = parser.parse_args()
if args.command and args.command[0] == '--':
    args.command.pop(0)
if not args.command or not args.name.replace('-', '').isalnum():
    raise SystemExit('A named original command is required')
ROOT = Path('/workspace/library-files/lumo-build-staging-20261201-dpsfccii/native-agent')
PROOF = ROOT / 'local-validation-a21'
WORK = ROOT / 'producer-work-a21a8b30/pck-export'
FLOOR = 900 * 1024 ** 2
record_path = PROOF / (args.name + '-result.json')
if record_path.exists() or (PROOF / (args.name + '.log')).exists():
    raise SystemExit('Evidence already exists; choose a fresh name')

def memory():
    rows = dict(line.split(':', 1) for line in Path('/proc/meminfo').read_text().splitlines())
    return int(rows['MemAvailable'].strip().split()[0]) * 1024

def descendants(parent):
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

def process_samples(parent):
    rows = []
    for pid in [parent] + descendants(parent):
        try:
            status = dict(line.split(':', 1) for line in (Path('/proc') / str(pid) / 'status').read_text().splitlines())
            value = {'pid': pid, 'name': status.get('Name', '').strip()}
            for field in ('VmRSS', 'VmHWM', 'VmSwap', 'Threads', 'PPid'):
                value[field] = status.get(field, '').strip()
            rows.append(value)
        except (OSError, ValueError):
            continue
    return rows

def signal_owned(parent, sig):
    affected = []
    for pid in descendants(parent):
        try:
            os.kill(pid, sig)
            affected.append(pid)
        except ProcessLookupError:
            pass
    return affected

def write(value):
    record_path.write_text(json.dumps(value, indent=2) + '\n')

env = dict(os.environ, GIT_NO_LAZY_FETCH='1', GIT_OPTIONAL_LOCKS='0', GIT_TERMINAL_PROMPT='0', PYTHONDONTWRITEBYTECODE='1')
env.update(PATH=str(PROOF / 'bin') + os.pathsep + os.environ['PATH'], GODOT_BIN=str(ROOT / 'tools/bin/Godot_v4.6.3-stable_linux.x86_64'), LUMO_GODOT=str(ROOT / 'tools/bin/Godot_v4.6.3-stable_linux.x86_64'), XDG_DATA_HOME=str(PROOF / 'user'), RUNNER_TEMP=str(PROOF / 'temp'), GITHUB_WORKSPACE=str(WORK))
for forbidden in ['GITHUB_ACTIONS', 'GITLAB_CI', 'GITHUB_RUN_ID', 'CI_PIPELINE_ID']:
    if env.get(forbidden):
        raise SystemExit('Do not borrow a provider identity for a local run')
head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=WORK, env=env, text=True).strip()
if head != 'a21a8b3013bd5b114dc1bf81823d93bb8013fd1a':
    raise SystemExit('Unexpected source commit')
if memory() < FLOOR:
    raise SystemExit('Insufficient memory before the local command')
record = {'scope': 'local product check only', 'provider_acceptance': False, 'source_commit': head, 'command': args.command, 'cwd': str(WORK), 'started_at': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'timeout_seconds': args.timeout, 'resource_abort': None, 'timeout_abort': False, 'external_memory_abort_floor_bytes': FLOOR, 'observer_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(), 'observer_rlimit_as': list(resource.getrlimit(resource.RLIMIT_AS)), 'observer_rlimit_data': list(resource.getrlimit(resource.RLIMIT_DATA)), 'cgroup_memory_events_available': Path('/sys/fs/cgroup/memory.events').exists()}
write(record)
start = time.monotonic()
minimum = memory()
with (PROOF / (args.name + '.log')).open('wb') as log, (PROOF / (args.name + '-resources.jsonl')).open('w') as metrics:
    proc = subprocess.Popen(args.command, cwd=WORK, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    aborted_at = None
    while proc.poll() is None:
        available = memory()
        elapsed = time.monotonic() - start
        minimum = min(minimum, available)
        row = {'elapsed_seconds': round(elapsed, 3), 'available_memory_bytes': available, 'disk_free_bytes': os.statvfs(ROOT).f_bavail * os.statvfs(ROOT).f_frsize, 'processes': process_samples(proc.pid)}
        if aborted_at is None and (available < FLOOR or elapsed > args.timeout):
            aborted_at = time.monotonic()
            affected = signal_owned(proc.pid, signal.SIGTERM)
            if available < FLOOR:
                record['resource_abort'] = {'observed_available_bytes': available, 'floor_bytes': FLOOR, 'owned_descendants_signalled': affected}
            else:
                record['timeout_abort'] = True
            if not affected:
                proc.terminate()
            write(record)
            row['event'] = 'owned_process_abort'
        elif aborted_at is not None and time.monotonic() - aborted_at > 3:
            signal_owned(proc.pid, signal.SIGKILL)
            if time.monotonic() - aborted_at > 8 and proc.poll() is None:
                proc.kill()
        metrics.write(json.dumps(row) + '\n')
        metrics.flush()
        time.sleep(0.25)
    code = proc.wait()
record.update(exit_code=code, finished_at=time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), elapsed_seconds=round(time.monotonic() - start, 3), minimum_available_memory_bytes=minimum, max_child_rss_kib=resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)
write(record)
print(json.dumps(record), flush=True)
raise SystemExit(code if record['resource_abort'] is None and not record['timeout_abort'] else 137)
