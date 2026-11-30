#!/usr/bin/env python3
"""Bound one Godot regression and preserve exact process/resource receipts."""
import argparse,hashlib,json,os,signal,subprocess,time
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument("--label",required=True);a=p.parse_args()
root=Path("/run/lumo-pck-9616e292-20261130/pck-export")
out=Path("/run/lumo-kupferpfeil-seat-binding-20261130")
engine=Path("/workspace/scratch/a419059a55eb/native-tools/bin/Godot_v4.6.3-stable_linux.x86_64")
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def available():
 return int(next(line.split()[1] for line in Path("/proc/meminfo").read_text().splitlines() if line.startswith("MemAvailable:")))*1024
if sha(engine)!="f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3":raise ValueError("Exact Godot binary changed")
if available()<1024**3:raise ValueError("Less than 1GiB available memory")
report=out/(a.label+".json");log=out/(a.label+".log");receipt=out/(a.label+"-process.json")
if any(path.exists() for path in (report,log,receipt)):raise ValueError("Probe outputs must be fresh")
argv=[str(engine),"--headless","--path",str(root),"--script","res://scripts/tests/kart_seated_root_regression.gd","--","--output="+str(report)]
env=dict(os.environ,GODOT_SILENCE_ROOT_WARNING="1",OMP_NUM_THREADS="2",OPENBLAS_NUM_THREADS="1")
allowed=sorted(os.sched_getaffinity(0))[:2]
def initialize():os.setsid();os.sched_setaffinity(0,allowed)
rss=0;cpu=0.;min_available=available();reason=None;start=time.monotonic()
with log.open("xb") as stream:
 proc=subprocess.Popen(argv,cwd=root,env=env,stdout=stream,stderr=subprocess.STDOUT,preexec_fn=initialize)
 while proc.poll() is None:
  try:
   status=Path("/proc/%d/status"%proc.pid).read_text()
   value=int(next(x.split()[1] for x in status.splitlines() if x.startswith("VmRSS:")))*1024
   rss=max(rss,value)
   raw=Path("/proc/%d/stat"%proc.pid).read_text();fields=raw[raw.rindex(")")+2:].split()
   cpu=max(cpu,(int(fields[11])+int(fields[12]))/os.sysconf("SC_CLK_TCK"))
  except (FileNotFoundError,ProcessLookupError,StopIteration):pass
  free=available();min_available=min(min_available,free)
  if time.monotonic()-start>120:reason="120-second probe deadline"
  elif rss>900*1024**2:reason="900MiB process RSS budget"
  elif free<1024**3:reason="1GiB system memory floor"
  if reason:
   os.killpg(proc.pid,signal.SIGTERM)
   try:proc.wait(timeout=3)
   except subprocess.TimeoutExpired:os.killpg(proc.pid,signal.SIGKILL)
   break
  time.sleep(.10)
 code=proc.wait()
duration=time.monotonic()-start
result={"label":a.label,"argv":argv,"cwd":str(root),"cpu_affinity":allowed,"exit_code":code,"termination_reason":reason,
 "wall_seconds":duration,"observed_cpu_seconds":cpu,"sampled_peak_rss_bytes":rss,"sampled_min_available_memory_bytes":min_available,
 "engine_sha256":sha(engine),"adapter_sha256":sha(root/"scripts/characters/lumo/lumo_kart_animation_adapter.gd"),
 "test_sha256":sha(root/"scripts/tests/kart_seated_root_regression.gd"),"fixture_sha256":sha(root/"scripts/tests/fixtures/lumo_seated_root_reference.json"),
 "model_sha256":sha(root/"assets/characters/lumo_facial/Lumo-Facial-Mobile.glb"),"log_sha256":sha(log),
 "report_exists":report.exists(),"report_sha256":sha(report) if report.exists() else None,
 "scope":"Targeted actual Original-Lumo Root/clip/hand fixture only; cached prior source import, not a new complete build or fleet acceptance."}
receipt.write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
raise SystemExit(code if code>=0 else 128-code)

