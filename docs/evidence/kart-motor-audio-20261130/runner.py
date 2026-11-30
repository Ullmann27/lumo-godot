#!/usr/bin/env python3
"""Run one authorized original-PCK audio probe and preserve its exact evidence."""
from pathlib import Path
import hashlib,json,os,re,resource,signal,subprocess,sys,time
BASE=Path('/run/lumo-motor-audio-red-green-bd7f66-20261130')
PCK=Path('/run/lumo-native-candidate-bd7f66/lumo3d.pck')
ENGINE=Path('/workspace/scratch/a419059a55eb/native-tools/bin/Godot_v4.6.3-stable_linux.x86_64')
CASES={'red':'original_with_metrics.gd','green':'fixed.gd','negative':'zero_step_warmup.gd'}
def sha(p):
    with p.open('rb') as f: return hashlib.file_digest(f,'sha256').hexdigest()
def available_memory():
    values={}
    for line in Path('/proc/meminfo').read_text().splitlines():
        key,value=line.split(':',1)
        values[key]=int(value.strip().split()[0])*1024
    return values['MemAvailable']
def main():
    case=sys.argv[1]
    if case not in CASES: raise ValueError('Unknown explicit probe case')
    prep=json.loads((BASE/'preparation.json').read_text())
    script=BASE/'probes'/CASES[case]
    assert sha(script)==prep['probe_sha256'][case]
    assert sha(ENGINE)==prep['engine_sha256']
    assert PCK.stat().st_size==prep['pck_bytes']
    assert sha(PCK)==prep['pck_sha256']
    folder=BASE/case
    folder.mkdir()
    work=folder/'empty-cwd';work.mkdir()
    profile=folder/'profile';profile.mkdir()
    env={**os.environ,'XDG_DATA_HOME':str(profile),'XDG_CONFIG_HOME':str(folder/'config'),'XDG_CACHE_HOME':str(folder/'cache')}
    before=available_memory()
    result={'schema':'game.packed-motor-probe/v1','case':case,'source_commit':prep['source_commit'],
            'source_tree':prep['source_tree'],'pck_sha256':prep['pck_sha256'],'pck_bytes':prep['pck_bytes'],
            'engine_sha256':prep['engine_sha256'],'original_probe_sha256':prep['original_probe_sha256'],
            'probe_sha256':prep['probe_sha256'][case],'memory_available_before_bytes':before,
            'required_memory_available_bytes':2*1024**3,'fresh_working_directory':not any(work.iterdir()),
            'fresh_profile_directory':not any(profile.iterdir()),'source_or_gain_modified':False,
            'scope':'Original immutable bd7 PCK, external regression probe only; no Android, visual or full-provider acceptance',
            'release_accepted':False}
    if before<2*1024**3:
        result.update(executed=False,status='blocked_resources',expectation_met=False)
        (folder/'result.json').write_text(json.dumps(result,indent=2)+'\n')
        print(json.dumps(result));return 2
    command=[str(ENGINE),'--headless','--single-threaded-scene','--audio-driver','Dummy','--max-fps','60',
             '--main-pack',str(PCK),'--script',str(script)]
    result['command']=command
    started=time.monotonic()
    timed_out=False
    log=folder/'motor.log'
    with log.open('xb') as output:
        process=subprocess.Popen(command,cwd=work,env=env,stdin=subprocess.DEVNULL,
                                 stdout=output,stderr=subprocess.STDOUT,start_new_session=True)
        try: return_code=process.wait(timeout=120)
        except subprocess.TimeoutExpired:
            timed_out=True
            os.killpg(process.pid,signal.SIGKILL)
            return_code=process.wait()
    elapsed=time.monotonic()-started
    text=log.read_text(errors='replace')
    metrics={}
    failures=[]
    for line in text.splitlines():
        if line.startswith('[KartMotorAudio] {'):
            metrics=json.loads(line[len('[KartMotorAudio] '):])
        elif line.startswith('[KartMotorAudio] ['):
            failures=json.JSONDecoder().raw_decode(line[len('[KartMotorAudio] '):])[0]
    engine_errors=[line for line in text.splitlines() if re.search(r'SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|^ERROR:',line)]
    leaks=bool(re.search(r'ObjectDB instances leaked|resources still in use at exit|Leaked instance:|Resource still in use:',text))
    complete=all(name in metrics for name in ('rival_left','rival_right','paused','resumed','effects_off'))
    pass_marker='[KartMotorAudio] PASS ' in text
    if case=='green':
        expected=return_code==0 and not timed_out and pass_marker and complete and not failures and not engine_errors and not leaks
    elif case=='red':
        expected=return_code==1 and not timed_out and complete and failures==['Nearby motor crosses the actual stereo field'] and not leaks
    else:
        expected=return_code==1 and not timed_out and complete and 'Nearby rival completes its startup fade before stereo comparison' in failures and not leaks
    artifacts=[]
    for path in sorted(folder.rglob('*')):
        if path.is_file():
            artifacts.append({'path':str(path.relative_to(folder)),'bytes':path.stat().st_size,'sha256':sha(path)})
    result.update(executed=True,return_code=return_code,timed_out=timed_out,elapsed_seconds=elapsed,
                  children_maximum_resident_set_kib=resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,
                  memory_available_after_bytes=available_memory(),log_sha256=sha(log),
                  original_product_probe_passed=bool(pass_marker and return_code==0),
                  expectation_met=expected,complete_measurement_set=complete,
                  failures=failures,engine_error_lines=engine_errors,leaks_detected=leaks,
                  measurements=metrics,artifacts=artifacts)
    (folder/'result.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k!='measurements'}))
    print(json.dumps({'case':case,'rivals':{name:metrics.get(name) for name in ('rival_left','rival_right')}}))
    return 0 if expected else 1
if __name__=='__main__': raise SystemExit(main())
