from pathlib import Path
import fnmatch,hashlib,importlib.util,json,os,struct,subprocess,sys,time,zipfile
sys.dont_write_bytecode=True
base=Path('/workspace/scratch/a419059a55eb')
native=base/'lumo-native-current'
host=base/'lumo-host-current'
candidate=base/'native-candidate-bd7f66'
sys.path.insert(0,str(host/'scripts'))
import lumo_native_candidate as h
report={"schema":"game.native-candidate-independent-review/v1","scope":"Read-only actual file/source/hash and original boot-validator recheck; no engine, import, export, APK build, device test or provider acceptance started.","checks":[]}
def check(ok,name):
    if not ok: raise AssertionError(name)
    report["checks"].append(name)
def git(root,*args):
    return subprocess.check_output(['git','-C',str(root),*args],env={**os.environ,'GIT_OPTIONAL_LOCKS':'0'}).decode().strip()
record=h.read_json(h.regular_file(candidate,'candidate.json'))
policy=h.read_json(h.regular_file(native,'ci/dual-platform-policy.json'))
expected=h.committed_json(host,'config/godot-source.json')
gate=h.provenance_module()
source,inventory=gate.collect_source(native,policy)
check(source==record['source'],'complete actual native source/resource/dependency bytes equal candidate source')
check(source['commit']=='bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf' and source['tree']=='878d95dc966481adec9500482b057a6ba2e3e234','canonical native commit and tree exact')
check(record['schema']=='game.native-candidate/v1' and record['status']=='candidate_available' and record['release_accepted'] is False,'candidate remains explicitly unreleased')
check(expected['repository']==h.NATIVE_URL and expected['revision']==source['commit'] and record['requested_commit']==source['commit'],'committed host native pin and candidate exact')
check(record['policy_sha256']==gate.object_sha256(policy) and record['engine']==policy['engine'] and policy['engine']['version'].startswith(expected['engine']+'.'),'policy and exact native engine bound')
pending=[{'id':c['id'],'github':'not_supplied','gitlab':'not_supplied'} for c in policy['required_checks']]
a=record['full_acceptance']
check(a['status']=='blocked' and a['release_accepted'] is False and a['required_providers']==['github','gitlab'] and a['checks']==pending and len(pending)==49,'all 49 mandatory provider checks remain not_supplied')
manifest=h.bound_file(candidate,record['source_manifest'],'source-files.json')
check(h.read_json(manifest,list)==inventory,'all 10237 source inventory entries equal actual checkout')
artifact=record['artifact']
pack=h.bound_file(candidate,artifact,'lumo3d.pck')
check(artifact['kind']=='pck' and artifact['source_commit']==source['commit'] and artifact['bytes']==479104212 and artifact['sha256']=='a155e1b96061db709e8ec14d89d1129b23244b7084675eb3e881e311ffed52d4','actual PCK bytes and SHA256 exact')
with pack.open('rb') as stream: header=struct.unpack('<4s4I',stream.read(20))
check(header[0]==b'GDPC' and header[2:]==(4,6,3),'actual pack header is Godot4.6.3')
sidepath=h.bound_file(candidate,record['source_sidecar'],'lumo_game_source.json')
side=h.read_json(sidepath)
fields={'repository':h.NATIVE_URL,'revision':source['commit'],'tree':source['tree'],'engine':expected['engine'],'engine_version_full':policy['engine']['version'],'engine_binary_sha256':policy['engine']['binary_sha256'],'pck_sha256':artifact['sha256'],'bytes':artifact['bytes'],'release_accepted':False,'acceptance_status':'test-candidate-full-acceptance-blocked'}
check(all(type(side.get(k)) is type(v) and side[k]==v for k,v in fields.items()),'actual sidecar hash, bytes and full native identity exact')
minimum=record['minimum_runtime']
proof=candidate/'checks/pck-export-boot'
check(h.read_json(h.regular_file(candidate,'checks/pck-export-boot/result.json'))==minimum,'original result.json equals candidate minimum_runtime')
required={'status':'passed','executed':True,'return_code':0,'fresh_checkout':True,'fresh_import':True,'source_commit':source['commit'],'source_tree':source['tree'],'pck_sha256':artifact['sha256'],'pck_bytes':artifact['bytes']}
check(all(type(minimum.get(k)) is type(v) and minimum[k]==v for k,v in required.items()) and minimum['source_integrity']['passed'] is True and minimum['source_integrity']['changes']==[],'fresh runtime result and complete source-integrity result passed')
proof_hashes={}
for step in ('import','export','boot'):
    v=minimum[step];p=h.regular_file(candidate,'checks/pck-export-boot/'+step+'.log')
    actual=h.digest(p)
    check(type(v['exit_code']) is int and v['exit_code']==0 and v['timed_out'] is False and p.stat().st_size>0 and actual==v['log_sha256'],'original '+step+' log bytes match successful result')
    proof_hashes[str(p.relative_to(candidate))]=actual
for name,key in [('boot-runtime.json','boot_runtime_sha256'),('native_pck_boot_probe.gd','boot_probe_sha256'),('import-derivatives.json','import_derivatives_sha256')]:
    p=h.regular_file(candidate,'checks/pck-export-boot/'+name)
    actual=h.digest(p)
    check(actual==minimum[key],'original '+name+' digest exact')
    proof_hashes[str(p.relative_to(candidate))]=actual
check(h.digest(native/'tools/ci/native_pck_boot_probe.gd')==minimum['boot_probe_sha256'],'executed external probe equals canonical native probe source')
h.validate_original_boot(native,proof)
check(True,'unchanged host invokes exact original native error, leak, marker and structured28-check validators successfully')
dep=h.regular_file(candidate,'build-dependencies.json')
check(h.digest(dep)==record['build_dependencies_sha256'],'build dependency manifest bytes bound')
proof_hashes['build-dependencies.json']=h.digest(dep)
known={'lumo3d.pck':artifact['sha256'],'lumo_game_source.json':record['source_sidecar']['sha256']}
sum_entries={}
for line in (candidate/'SHA256SUMS').read_text().splitlines():
    sha,path=line.split('  ',1)
    check(path not in sum_entries and path in {'lumo3d.pck','lumo_game_source.json','candidate.json','runtime-proof.zip'},'checksums entry safe and unique: '+path)
    actual=known.get(path) or h.digest(h.regular_file(candidate,path))
    check(actual==sha,'published checksum matches actual '+path)
    sum_entries[path]=sha
check(len(sum_entries)==4,'all four published download checksums present')
with zipfile.ZipFile(candidate/'runtime-proof.zip') as z:
    names=z.namelist()
    check(len(names)==len(set(names)) and all(not Path(n).is_absolute() and '..' not in Path(n).parts for n in names),'runtime proof ZIP names unique and confined')
    for name in names:
        if z.getinfo(name).is_dir(): continue
        actual=hashlib.sha256(z.read(name)).hexdigest()
        check(actual==h.digest(h.regular_file(candidate,name)),'runtime proof ZIP member equals original '+name)
check(git(native,'rev-parse','HEAD')==source['commit'] and git(native,'rev-parse','HEAD^{tree}')==source['tree'] and git(native,'status','--porcelain')=='','native checkout remains exact and clean after read-only review')
report.update({'status':'passed','source':source,'source_entry_count':len(inventory),'source_recomputed_from_actual_bytes':True,'artifact':artifact,'host_commit':git(host,'rev-parse','HEAD'),'host_tree':git(host,'rev-parse','HEAD^{tree}'),'host_config_sha256':h.digest(host/'config/godot-source.json'),'host_importer_sha256':h.digest(host/'scripts/lumo_native_candidate.py'),'native_aggregate_sha256':h.digest(native/'ci/dual_native/aggregate.py'),'candidate_sha256':h.digest(candidate/'candidate.json'),'proof_hashes':proof_hashes,'download_checksums':sum_entries,'full_acceptance':'blocked','check_count':len(report['checks']),'boot_runtime_check_count':len(h.read_json(proof/'boot-runtime.json')['checks'])})
print(json.dumps(report,ensure_ascii=False))

