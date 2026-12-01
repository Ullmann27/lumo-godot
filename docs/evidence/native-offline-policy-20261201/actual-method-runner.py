#!/usr/bin/env python3
"""Run the actual scoped methods against full owned resources; restore originals."""
import hashlib,json,os,shutil,subprocess,sys,time
from pathlib import Path
R=Path('/workspace/library-files/lumo-build-staging-20261201-dpsfccii/native-agent')
WORK=R/'producer-work-a21a8b30/pck-export'; SOURCE=R/'source'; PATCH=R/'offline-policy-patch'; OUT=R/'local-validation-a21/policy-red-green-v2'
ENGINE=R/'tools/bin/Godot_v4.6.3-stable_linux.x86_64'
BASE=json.loads((PATCH/'BASE-MANIFEST.json').read_text())
MANIFEST=json.loads((PATCH/'PATCH-MANIFEST.json').read_text())
new=['scripts/games/kart_friends/kart_candidate_policy.gd','scripts/tests/kart_candidate_policy_regression.gd']
if OUT.exists():raise SystemExit('Evidence already exists')
OUT.mkdir()
if subprocess.check_output(['git','diff','HEAD','--name-only'],cwd=WORK): raise SystemExit('Original producer worktree has tracked changes')
for row in BASE['files']:
 data=(WORK/row['path']).read_bytes()
 if hashlib.sha256(data).hexdigest()!=row['sha256']:raise SystemExit('Original file differs: '+row['path'])
for name in new:
 if (WORK/name).exists() or (WORK/(name+'.uid')).exists():raise SystemExit('New path already exists')
for row in MANIFEST['files']:
 if hashlib.sha256((PATCH/row['path']).read_bytes()).hexdigest()!=row['sha256']:raise SystemExit('Patch changed: '+row['path'])
shutil.copytree(WORK/'dual-extra',OUT/'original-a21-dual-extra')
(OUT/'patch-manifest.json').write_bytes((PATCH/'PATCH-MANIFEST.json').read_bytes())
(OUT/'base-manifest.json').write_bytes((PATCH/'BASE-MANIFEST.json').read_bytes())
records=[]
restored=False

def install(name):
 src=PATCH/name;dst=WORK/name
 dst.parent.mkdir(parents=True,exist_ok=True)
 temp=dst.with_name(dst.name+'.policy-test-staging')
 shutil.copy2(src,temp);os.replace(temp,dst)

def run(phase):
 data=OUT/('user-'+phase);data.mkdir()
 evidence=OUT/(phase+'.json')
 command=[str(ENGINE),'--headless','--single-threaded-scene','--audio-driver','Dummy','--path',str(WORK),'--script','res://scripts/tests/kart_candidate_policy_regression.gd','--','--output='+str(evidence)]
 env=dict(os.environ,XDG_DATA_HOME=str(data),PYTHONDONTWRITEBYTECODE='1')
 start=time.monotonic()
 with (OUT/(phase+'.log')).open('wb') as log:
  cp=subprocess.run(command,cwd=WORK,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=90)
 row={'phase':phase,'command':command,'exit_code':cp.returncode,'seconds':round(time.monotonic()-start,6),'log_sha256':hashlib.sha256((OUT/(phase+'.log')).read_bytes()).hexdigest()}
 if evidence.exists():row['evidence']=json.loads(evidence.read_text())
 records.append(row)
 (OUT/'results.json').write_text(json.dumps({'scope':'Local actual-method regression, no provider or Android approval','source_base':BASE['base_commit'],'candidate_tree':MANIFEST['candidate_tree'],'runs':records,'original_files_restored':False},indent=2)+'\n')
 return row

try:
 for name in new:install(name)
 red=run('original-red')
 if red['exit_code']==0 or red.get('evidence',{}).get('failure_count')!=3:
  raise SystemExit('Original did not reproduce the three expected safe local counterexamples; inspect raw log')
 expected={'disabled configuration creates no identity file','disabled configuration creates no account key','old launch profile name cannot become the shared driver'}
 if set(red['evidence']['failures'])!=expected:raise SystemExit('Unexpected original counterexamples')
 for row in BASE['files']:install(row['path'])
 green=run('candidate-green')
 if green['exit_code'] or green.get('evidence',{}).get('failure_count')!=0:raise SystemExit('Candidate methods did not pass; inspect raw evidence')
 if not green['evidence']['checks']:raise SystemExit('Empty actual-method evidence')
 for row in records:
  text=(OUT/(row['phase']+'.log')).read_text(errors='replace')
  markers=['SCRIPT ERROR','Parse Error','Compile Error','ERROR:','ObjectDB instances leaked','resources still in use at exit']
  if any(marker in text for marker in markers):raise SystemExit('Engine error marker in '+row['phase'])
finally:
 for row in BASE['files']:
  source=SOURCE/row['path'];target=WORK/row['path']
  original=source.read_bytes()
  if hashlib.sha256(original).hexdigest()!=row['sha256']:raise RuntimeError('Restoration source changed')
  staging=target.with_name(target.name+'.policy-restore-staging');staging.write_bytes(original);shutil.copystat(source,staging);os.replace(staging,target)
 for name in new:
  for relative in [name,name+'.uid']:
   target=WORK/relative
   if target.exists():target.unlink()
 restored=not subprocess.check_output(['git','diff','HEAD','--name-only'],cwd=WORK)
 (OUT/'results.json').write_text(json.dumps({'scope':'Local actual-method regression, no provider or Android approval','source_base':BASE['base_commit'],'candidate_tree':MANIFEST['candidate_tree'],'runs':records,'original_files_restored':restored},indent=2)+'\n')
 if not restored:raise RuntimeError('Original source restoration failed')
print(json.dumps({'runs':[(r['phase'],r['exit_code'],r['seconds'],len(r.get('evidence',{}).get('checks',[])),r.get('evidence',{}).get('failure_count')) for r in records],'original_files_restored':restored}),flush=True)
