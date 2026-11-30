from pathlib import Path
import json,os,signal,subprocess,time
root=Path('/workspace/scratch/a419059a55eb/lumo-profile-candidate-20261130')
evidence=root/'evidence'
preflight=json.loads((evidence/'export-preflight.json').read_text())
output=Path('/run/lumo-kupferpfeil-profile-v1-review-20261130')
assert not output.exists()
available_before=next(int(line.split()[1])*1024 for line in Path('/proc/meminfo').read_text().splitlines() if line.startswith('MemAvailable:'))
assert available_before >= preflight['required_combined_available_memory_bytes'], available_before
command=['/usr/bin/blender','-b','--factory-startup','-t','2','--python-exit-code','1','--python','/workspace/scratch/a419059a55eb/lumo-native-current/tools/lumo_kart_art/review/render_clearance_comparison.py','--','--original',str(evidence/'original-kupferpfeil.glb'),'--candidate',str(evidence/'candidate-component-v1.glb'),'--output',str(output)]
cpus=sorted(os.sched_getaffinity(0))[:2]
def prepare():
    os.sched_setaffinity(0,set(cpus))
environment=dict(os.environ)
environment.update({'OPENBLAS_NUM_THREADS':'1','OMP_NUM_THREADS':'2','MKL_NUM_THREADS':'2'})
started=time.monotonic();peak=0;minimum=2**64;threads=0;abort=None
with (evidence/'render.stdout.log').open('w') as log:
    process=subprocess.Popen(command,cwd=root,stdout=log,stderr=subprocess.STDOUT,env=environment,preexec_fn=prepare)
    print(json.dumps({'status':'STARTED','pid':process.pid,'cpu_affinity':cpus,'output':str(output)}),flush=True)
    while process.poll() is None:
        try:
            status={line.split(':')[0]:line.split()[1:] for line in Path(f'/proc/{process.pid}/status').read_text().splitlines() if ':' in line}
            peak=max(peak,int(status.get('VmRSS',['0'])[0])*1024)
            threads=max(threads,int(status.get('Threads',['0'])[0]))
        except FileNotFoundError:
            pass
        available=next(int(line.split()[1])*1024 for line in Path('/proc/meminfo').read_text().splitlines() if line.startswith('MemAvailable:'))
        minimum=min(minimum,available)
        output_bytes=sum(p.stat().st_size for p in output.rglob('*') if p.is_file()) if output.exists() else 0
        if peak>preflight['planned_maximum_process_rss_bytes']:abort='PROCESS_RSS_BUDGET'
        elif available<preflight['preserved_memory_floor_bytes']:abort='MEMORY_FLOOR'
        elif output_bytes>preflight['planned_maximum_output_growth_bytes']:abort='OUTPUT_GROWTH_BUDGET'
        elif time.monotonic()-started>180:abort='TIME_BUDGET'
        if abort:
            process.terminate()
            try:process.wait(timeout=10)
            except subprocess.TimeoutExpired:process.kill();process.wait()
            break
        time.sleep(.2)
result={'source_commit':preflight['source_commit'],'command':command,'exit_code':process.returncode,'elapsed_seconds':time.monotonic()-started,'peak_rss_bytes':peak,'minimum_available_memory_bytes':minimum,'actual_os_thread_peak':threads,'configured_blender_threads':2,'cpu_affinity':cpus,'abort':abort,'output_path':str(output),'blender_sha256':preflight['blender_sha256'],'production_registered':False}
(evidence/'render-run.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result),flush=True)
print((evidence/'render.stdout.log').read_text()[-5000:],flush=True)
raise SystemExit(0 if process.returncode==0 and not abort else 1)
