#!/usr/bin/env python3
"""Run one explicitly provided local geometry probe with small resource bounds."""
import argparse, datetime, hashlib, json, os, pathlib, shutil, signal, subprocess, sys, time
p=argparse.ArgumentParser();p.add_argument("--output",type=pathlib.Path,required=True);p.add_argument("--name",required=True);p.add_argument("command",nargs=argparse.REMAINDER);a=p.parse_args()
command=a.command[1:] if a.command and a.command[0]=="--" else a.command
if not command:raise ValueError("Missing command")
a.output.mkdir(parents=True,exist_ok=True)
log_path=a.output/(a.name+".stdout.log");receipt_path=a.output/(a.name+"-run.json")
if log_path.exists() or receipt_path.exists():raise ValueError("Probe evidence must be fresh")
def available():return next(int(l.split()[1])*1024 for l in pathlib.Path("/proc/meminfo").read_text().splitlines() if l.startswith("MemAvailable:"))
before=available();free=shutil.disk_usage(a.output).free
if before<1024**3 or free<64*1024**2:raise RuntimeError("Insufficient preflight RAM or disk reserve")
cpus=sorted(os.sched_getaffinity(0))[:2]
env=dict(os.environ);env.update(OPENBLAS_NUM_THREADS="1",OMP_NUM_THREADS="2",MKL_NUM_THREADS="2")
start_utc=datetime.datetime.now(datetime.timezone.utc).isoformat();started=time.monotonic();rss=0;minimum=before;thread_peak=0;abort=None
with log_path.open("x") as log:
    process=subprocess.Popen(command,stdout=log,stderr=subprocess.STDOUT,env=env,start_new_session=True,
                             preexec_fn=lambda:os.sched_setaffinity(0,set(cpus)))
    print(json.dumps({"status":"STARTED","pid":process.pid,"available_before":before,"disk_free_before":free,"cpu_affinity":cpus}),flush=True)
    while process.poll() is None:
        try:
            status={l.split(":")[0]:l.split()[1:] for l in pathlib.Path("/proc/"+str(process.pid)+"/status").read_text().splitlines() if ":" in l}
            rss=max(rss,int(status.get("VmRSS",["0"])[0])*1024);thread_peak=max(thread_peak,int(status.get("Threads",["0"])[0]))
        except FileNotFoundError:pass
        minimum=min(minimum,available())
        if rss>768*1024**2:abort="RSS_LIMIT_768_MIB"
        elif minimum<1024**3:abort="PRESERVED_RAM_FLOOR_1_GIB"
        elif log_path.stat().st_size>16*1024**2:abort="LOG_GROWTH_16_MIB"
        elif time.monotonic()-started>120:abort="TIME_LIMIT_120_SECONDS"
        if abort:
            os.killpg(process.pid,signal.SIGTERM)
            try:process.wait(timeout=5)
            except subprocess.TimeoutExpired:os.killpg(process.pid,signal.SIGKILL);process.wait()
            break
        time.sleep(.1)
receipt={"started_utc":start_utc,"command":command,"exit_code":process.returncode,"elapsed_seconds":time.monotonic()-started,
         "peak_rss_bytes":rss,"minimum_available_memory_bytes":minimum,"available_before_bytes":before,"disk_free_before_bytes":free,
         "configured_worker_threads":2,"cpu_affinity":cpus,"actual_os_thread_peak":thread_peak,"abort":abort,
         "executable_sha256":hashlib.sha256(pathlib.Path(command[0]).read_bytes()).hexdigest(),"log_sha256":hashlib.sha256(log_path.read_bytes()).hexdigest(),
         "monitor_sha256":hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()}
receipt_path.write_text(json.dumps(receipt,indent=2)+"\n")
print(json.dumps(receipt),flush=True);print(log_path.read_text()[-5000:],flush=True)
sys.exit(0 if process.returncode==0 and abort is None else 1)

