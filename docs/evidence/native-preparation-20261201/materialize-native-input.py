#!/usr/bin/env python3
"""Bounded restoration wrapper; executes Git only, never the native producer."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import resource
import shutil
import signal
import subprocess
import time

ROOT = Path('/tmp/lumo-release-20261201/native-agent')
INITIAL = ROOT / 'source'
CHECKOUT = Path('/dev/shm/lumo-release-20261201/native-agent/source')
WORKSPACE_POOL = Path('/workspace/scratch/d0f109f79329/lumo-native-objects-20261201/objects')
TMP_POOL = ROOT / 'blob-objects'
OLD_POOL = Path('/workspace/scratch/4e8c417d55ea/g/.git/objects')
COMMIT = 'a21a8b3013bd5b114dc1bf81823d93bb8013fd1a'
TREE = '160d98d121087a8d193ca628890f404bc6d27fb4'
FLOOR = 3 * 1024 ** 3

def write(path, value):
    path.write_text(json.dumps(value, indent=2) + '\n')

def memory():
    rows = dict(line.split(':', 1) for line in Path('/proc/meminfo').read_text().splitlines())
    available = int(rows['MemAvailable'].strip().split()[0]) * 1024
    maximum, current = Path('/sys/fs/cgroup/memory.max'), Path('/sys/fs/cgroup/memory.current')
    if maximum.is_file() and current.is_file():
        value = maximum.read_text().strip()
        if value.isdigit():
            available = min(available, max(0, int(value) - int(current.read_text().strip())))
    return available

def snapshot():
    return {'at': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
            'available_memory_bytes': memory(),
            'free_bytes': {str(p): shutil.disk_usage(p).free for p in (Path('/tmp'), Path('/dev/shm'), Path('/workspace'))}}

def git_env(repo):
    env = os.environ.copy()
    env.update(GIT_NO_LAZY_FETCH='1', GIT_OPTIONAL_LOCKS='0', GIT_TERMINAL_PROMPT='0', GIT_LFS_SKIP_SMUDGE='1')
    return env

def git(repo, *args, env=None, data=None):
    return subprocess.check_output(['git', '-C', str(repo), *args], env=env or git_env(repo), input=data)

def directory_bytes(root):
    return sum(p.stat().st_size for p in root.rglob('*') if p.is_file())

def run_monitored(phase, command, env, input_bytes, max_file_bytes):
    observed = snapshot()
    assert observed['available_memory_bytes'] >= FLOOR + 256 * 1024 ** 2, observed
    receipt = {'phase': phase, 'command': command, 'before': observed,
               'engine_executed': False, 'remote_ref_mutated': False, 'existing_object_pool_mutated': False}
    write(ROOT / (phase + '-running.json'), receipt)
    def limits():
        resource.setrlimit(resource.RLIMIT_FSIZE, (max_file_bytes, max_file_bytes))
    started = time.monotonic()
    paused = False
    minimum_memory = observed['available_memory_bytes']
    with (ROOT / (phase + '.log')).open('wb') as log, (ROOT / (phase + '-resources.jsonl')).open('w') as metrics:
        process = subprocess.Popen(command, env=env, stdin=subprocess.PIPE, stdout=log, stderr=subprocess.STDOUT,
                                   start_new_session=True, preexec_fn=limits)
        process.stdin.write(input_bytes)
        process.stdin.close()
        while process.poll() is None:
            row = snapshot()
            minimum_memory = min(minimum_memory, row['available_memory_bytes'])
            if row['available_memory_bytes'] < FLOOR and not paused:
                os.killpg(process.pid, signal.SIGSTOP)
                paused = True
                row['event'] = 'own_git_group_paused_memory_floor'
            elif paused and row['available_memory_bytes'] >= FLOOR + 256 * 1024 ** 2:
                os.killpg(process.pid, signal.SIGCONT)
                paused = False
                row['event'] = 'own_git_group_resumed_after_memory_recovery'
            row['own_process_paused'] = paused
            metrics.write(json.dumps(row) + '\n')
            metrics.flush()
            time.sleep(2)
        receipt.update(exit_code=process.returncode, elapsed_seconds=round(time.monotonic() - started, 3),
                       after=snapshot(), minimum_available_memory_bytes=minimum_memory,
                       max_child_rss_kib=resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)
    write(ROOT / (phase + '-result.json'), receipt)
    print(json.dumps(receipt), flush=True)
    if process.returncode:
        raise SystemExit(process.returncode)

def plan():
    path = ROOT / 'blob-transfer-plan.json'
    if path.exists():
        return json.loads(path.read_text())
    tree = json.loads((ROOT / 'native-tree-metadata.json').read_text())
    blobs = {x['sha']: x for x in tree['tree'] if x['type'] == 'blob'}
    original_missing = json.loads((ROOT / 'existing-git-blob-availability.json').read_text())['missing_shas']
    raw = git(INITIAL, 'cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)',
              data=''.join(x + '\n' for x in original_missing).encode()).decode().splitlines()
    missing = [line.split()[0] for line in raw if line.endswith(' missing')]
    compressed = {'.png', '.jpg', '.jpeg', '.webp', '.gz', '.zip', '.mp4', '.ogg', '.ogv', '.ttf'}
    ordered = sorted(missing, key=lambda x: (Path(blobs[x]['path']).suffix not in compressed, -blobs[x]['size'], x))
    selected, remainder, total = [], [], 0
    for sha in ordered:
        if total + blobs[sha]['size'] <= 590_000_000:
            selected.append(sha)
            total += blobs[sha]['size']
        else:
            remainder.append(sha)
    value = {'commit': COMMIT, 'tree': TREE,
             'workspace': {'objects': selected, 'raw_bytes': total, 'max_pool_bytes': 600_000_000},
             'tmp': {'objects': remainder, 'raw_bytes': sum(blobs[x]['size'] for x in remainder), 'max_pool_bytes': 396_000_000},
             'source_bytes': sum(x['size'] for x in tree['tree'] if x['type'] == 'blob')}
    assert value['tmp']['raw_bytes'] < 396_000_000
    write(path, value)
    return value

def transfer(phase, settings):
    destination = WORKSPACE_POOL if phase == 'workspace-pool' else TMP_POOL
    assert not destination.exists(), 'Refusing to overwrite an existing object pool'
    observed = snapshot()
    minimum_disk = settings['max_pool_bytes'] + 64 * 1024 ** 2
    filesystem = '/workspace' if phase == 'workspace-pool' else '/tmp'
    assert observed['free_bytes'][filesystem] >= minimum_disk, observed
    if phase == 'tmp-pool':
        assert observed['available_memory_bytes'] >= FLOOR + settings['max_pool_bytes'] + 128 * 1024 ** 2, observed
    destination.mkdir(parents=True)
    (destination / 'info').mkdir()
    (destination / 'pack').mkdir()
    local_alternates = INITIAL / '.git/objects/info/alternates'
    expected = str(OLD_POOL.resolve()) + '\n'
    if local_alternates.exists():
        assert local_alternates.read_text() == expected
    else:
        local_alternates.write_text(expected)
    env = git_env(INITIAL)
    env['GIT_OBJECT_DIRECTORY'] = str(destination)
    alternate_roots = [str(INITIAL / '.git/objects')]
    if phase == 'tmp-pool':
        alternate_roots.append(str(WORKSPACE_POOL))
    env['GIT_ALTERNATE_OBJECT_DIRECTORIES'] = os.pathsep.join(alternate_roots)
    command = ['git', '-c', 'fetch.negotiationAlgorithm=noop', '-c', 'gc.auto=0', '-c', 'maintenance.auto=false',
               '-c', 'pack.threads=1', '-c', 'index.threads=1', '-C', str(INITIAL), 'fetch',
               '--no-tags', '--no-write-fetch-head', '--recurse-submodules=no', '--filter=blob:none', 'origin', '--stdin']
    refs_before = git(INITIAL, 'show-ref')
    run_monitored(phase, command, env, ''.join(x + '\n' for x in settings['objects']).encode(), settings['max_pool_bytes'] - 1_000_000)
    assert git(INITIAL, 'show-ref') == refs_before
    assert directory_bytes(destination) <= settings['max_pool_bytes']
    blobs = {x['sha']: x for x in json.loads((ROOT / 'native-tree-metadata.json').read_text())['tree'] if x['type'] == 'blob'}
    answer = git(INITIAL, 'cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)', env=env,
                 data=''.join(x + '\n' for x in settings['objects']).encode()).decode().splitlines()
    assert len(answer) == len(settings['objects'])
    for sha, row in zip(settings['objects'], answer):
        assert row == f'{sha} blob {blobs[sha]["size"]}', row
    record = {'phase': phase, 'objects': len(answer), 'raw_bytes': settings['raw_bytes'],
              'actual_pool_bytes': directory_bytes(destination), 'all_requested_object_types_and_sizes_verified': True,
              'source_refs_unchanged': True, 'alternates_for_fetch': alternate_roots,
              'existing_read_only_object_pool': str(OLD_POOL), 'independent_complete_backup': False}
    write(ROOT / (phase + '-verified.json'), record)
    print(json.dumps(record), flush=True)

def checkout(settings):
    assert (ROOT / 'workspace-pool-verified.json').is_file() and (ROOT / 'tmp-pool-verified.json').is_file()
    observed = snapshot()
    assert observed['available_memory_bytes'] >= FLOOR + settings['source_bytes'] + 192 * 1024 ** 2, observed
    assert observed['free_bytes']['/dev/shm'] >= settings['source_bytes'] + 256 * 1024 ** 2, observed
    assert not CHECKOUT.exists()
    CHECKOUT.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(INITIAL), str(CHECKOUT))
    alternates = [str(OLD_POOL.resolve()), str(WORKSPACE_POOL.resolve()), str(TMP_POOL.resolve())]
    (CHECKOUT / '.git/objects/info/alternates').write_text('\n'.join(alternates) + '\n')
    env = git_env(CHECKOUT)
    command = ['git', '-c', 'gc.auto=0', '-c', 'maintenance.auto=false', '-c', 'checkout.workers=1',
               '-C', str(CHECKOUT), 'checkout', '--detach', COMMIT]
    run_monitored('full-input-checkout', command, env, b'', 32 * 1024 ** 2)
    assert git(CHECKOUT, 'rev-parse', 'HEAD').decode().strip() == COMMIT
    assert git(CHECKOUT, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE
    assert not git(CHECKOUT, 'status', '--porcelain=v1', '--untracked-files=all')
    entries = json.loads((ROOT / 'native-tree-metadata.json').read_text())['tree']
    inventory = []
    for entry in entries:
        if entry['type'] != 'blob':
            continue
        path = CHECKOUT / entry['path']
        assert path.is_file() and not path.is_symlink(), str(path)
        payload = path.read_bytes()
        assert len(payload) == entry['size']
        assert hashlib.sha1(b'blob ' + str(len(payload)).encode() + b'\0' + payload).hexdigest() == entry['sha'], entry['path']
        assert not payload.startswith(b'version https://git-lfs.github.com/spec/v1'), entry['path']
        assert bool(path.stat().st_mode & 0o111) == (entry['mode'] == '100755'), entry['path']
        inventory.append({'path': entry['path'], 'mode': entry['mode'], 'git_blob': entry['sha'],
                          'bytes': len(payload), 'sha256': hashlib.sha256(payload).hexdigest()})
    write(ROOT / 'full-input-files.json', inventory)
    record = {'commit': COMMIT, 'tree': TREE, 'checkout': str(CHECKOUT), 'files': len(inventory),
              'source_bytes': sum(x['bytes'] for x in inventory), 'all_bytes_modes_git_blobs_verified': True,
              'git_alternates': alternates, 'history_shallow': True, 'independent_complete_backup': False,
              'source_clean': True, 'engine_executed': False, 'after': snapshot()}
    write(ROOT / 'full-input-verified.json', record)
    print(json.dumps(record), flush=True)

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('phase', choices=['plan', 'workspace-pool', 'tmp-pool', 'checkout'])
    args = parser.parse_args()
    value = plan()
    if args.phase == 'plan':
        print(json.dumps({key: {k: v for k, v in data.items() if k != 'objects'} if isinstance(data, dict) else data for key, data in value.items()}))
    elif args.phase == 'checkout':
        checkout(value)
    else:
        transfer(args.phase, value['workspace' if args.phase == 'workspace-pool' else 'tmp'])
