#!/usr/bin/env python3
"""Move only this agent's verified private copies to the root-approved disk."""
import hashlib
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import time

R = Path('/tmp/lumo-release-20261201/native-agent')
D = Path('/workspace/library-files/lumo-build-staging-20261201-dpsfccii/native-agent')
OLD = Path('/workspace/scratch/4e8c417d55ea/g/.git/objects')
M = runpy.run_path(str(R / 'materialize-native-input.py'))
assert D.parent.is_dir() and not D.exists()
assert D.parent.stat().st_mode & 0o777 == 0o700
assert shutil.disk_usage(D.parent).free > 5 * 1024 ** 3
assert M['memory']() >= 3 * 1024 ** 3 + 64 * 1024 ** 2
D.mkdir(mode=0o700)

def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()

def inventory(root):
    result = []
    for path in sorted(root.rglob('*')):
        rel = path.relative_to(root).as_posix()
        if path.is_symlink():
            result.append({'path': rel, 'symlink': os.readlink(path)})
        elif path.is_file():
            result.append({'path': rel, 'bytes': path.stat().st_size, 'mode': path.stat().st_mode & 0o777, 'sha256': sha(path)})
        else:
            assert path.is_dir(), path
    return result

started = M['snapshot']()
copies = []
for source, target in [
    (Path('/workspace/scratch/d0f109f79329/lumo-native-objects-20261201/objects'), D / 'git-objects/workspace'),
    (R / 'blob-objects', D / 'git-objects/tmp'),
    (R / 'source', D / 'source'),
    (R / 'tools-restore/native-tools', D / 'tools')]:
    assert source.is_dir() and not source.is_symlink() and not target.exists()
    before = inventory(source)
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, target, symlinks=True, copy_function=shutil.copy2)
    after = inventory(target)
    assert before == after, (source, target)
    assert inventory(source) == before, 'Original changed during copying'
    copies.append({'source': str(source), 'target': str(target), 'verified_entries': before,
                   'regular_bytes': sum(x.get('bytes', 0) for x in before), 'full_sha256_mode_link_readback': True})
    print(json.dumps({'copied_and_verified': str(target), 'regular_bytes': copies[-1]['regular_bytes']}), flush=True)

repo = D / 'source'
alternates = [str(OLD), str(D / 'git-objects/workspace'), str(D / 'git-objects/tmp')]
(repo / '.git/objects/info/alternates').write_text('\n'.join(alternates) + '\n')
env = M['git_env'](repo)
def git(*args, data=None):
    return subprocess.check_output(['git', '-C', str(repo), *args], input=data, env=env)
assert git('rev-parse', 'HEAD').decode().strip() == M['COMMIT']
assert git('rev-parse', 'HEAD^{tree}').decode().strip() == M['TREE']
tree = json.loads((R / 'native-tree-metadata.json').read_text())
blobs = {x['sha']: x for x in tree['tree'] if x['type'] == 'blob'}
answer = git('cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)', data=''.join(x + '\n' for x in blobs).encode()).decode().splitlines()
assert len(answer) == len(blobs)
for key, row in zip(blobs, answer):
    assert row == f'{key} blob {blobs[key]["size"]}', row

record = {'started': started, 'verified_at': M['snapshot'](), 'new_root': str(D), 'commit': M['COMMIT'], 'tree': M['TREE'],
          'copies': copies, 'new_own_git_alternates': alternates, 'all_unique_git_blobs_available': len(blobs),
          'source_refs_unchanged': True, 'old_external_pools_modified': False, 'engine_executed': False,
          'library_item_created_or_replaced': False, 'independent_complete_backup': False,
          'materializer_sha256': sha(R / 'materialize-native-input.py'), 'migration_script_sha256': sha(Path(__file__)),
          'own_old_copies_removed': []}
(R / 'disk-staging-migration.json').write_text(json.dumps(record, indent=2) + '\n')
for item in copies:
    source = Path(item['source'])
    assert inventory(source) == item['verified_entries'], 'Refusing removal after mutation'
    shutil.rmtree(source)
    record['own_old_copies_removed'].append(str(source))
    (R / 'disk-staging-migration.json').write_text(json.dumps(record, indent=2) + '\n')
record['finished'] = M['snapshot']()
(R / 'disk-staging-migration.json').write_text(json.dumps(record, indent=2) + '\n')
print(json.dumps({'new_root': str(D), 'unique_blobs_available': len(blobs), 'old_own_copies_removed': record['own_old_copies_removed'],
                  'after': record['finished'], 'engine_executed': False}), flush=True)
