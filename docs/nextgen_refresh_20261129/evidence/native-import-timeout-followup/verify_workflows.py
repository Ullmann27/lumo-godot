#!/usr/bin/env python3
"""Bounded YAML/Bash/log-fixture verification; no actual Godot import."""
from pathlib import Path
import argparse,copy,difflib,hashlib,json,os,subprocess,sys,tempfile
import yaml

ROOT=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--repo",type=Path,help="Additionally require the live repository workflows to match the reviewed after-snapshots.")
parser.add_argument("--report-dir",type=Path,default=ROOT,help="Directory for actual validation output; CI should use RUNNER_TEMP.")
args=parser.parse_args()
REPORT=args.report_dir.resolve()
REPORT.mkdir(parents=True,exist_ok=True)
NAMES=["kart-video-visual-grade.yml","lumo-sonnenhafen-2003-aerial-qa.yml","kart-rival-feedback.yml"]
EXPECTED_BLOBS=["1538bd99deadecd93f81ffcff045e5f68f117a4c","992b0240b1ac97b5e9c6b767e4c1c7880a0c8039","8ced976ee680915d5ea784041da72aa0a2a1c394"]
MINUTES=[34,25,30]
NEW_REGEX="SCRIPT ERROR:|Parse Error:|Compile Error:|Shader compilation failed|ERROR:"
FIXTURES=[
 ("successful progress","Godot Engine v4.6.3.stable.official\n[ DONE ] reimport\n",0,True),
 ("nonfatal warning","WARNING: fixture diagnostic\n[ DONE ] reimport\n",0,True),
 ("generic engine error","ERROR: Cannot instantiate an imported resource\n",0,False),
 ("compile error","Compile Error: Invalid function body\n",0,False),
 ("script error","SCRIPT ERROR: Invalid access\n",0,False),
 ("parse error","Parse Error: Unexpected token\n",0,False),
 ("shader error","Shader compilation failed\n",0,False),
 ("previous failed-load error","ERROR: Failed to load resource\n",0,False),
 ("success marker cannot conceal error","[ DONE ] reimport\nERROR: importer failed\n",0,False),
 ("nonzero importer exit","No diagnostic text\n",7,False),
 ("exit124 remains fatal","[ DONE ] loading_editor_layout\n",124,False),
]
def binding(path):
 raw=path.read_bytes()
 return {"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
         "git_blob":hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()}
checks=[];sources=[];shell_blocks=0
with tempfile.TemporaryDirectory(prefix="lumo-import-log-fixtures-",dir="/tmp") as t:
 temporary=Path(t);binary=temporary/"Godot_v4.6.3-stable_linux.x86_64"
 binary.write_text("#!"+sys.executable+"\nimport os,sys\n"
   "assert '--single-threaded-scene' in sys.argv\n"
   "assert all(x in sys.argv for x in ('--headless','--editor','--import','--quit'))\n"
   "print(os.environ['LUMO_IMPORT_FIXTURE_LOG'],end='')\n"
   "sys.exit(int(os.environ['LUMO_IMPORT_FIXTURE_EXIT']))\n")
 binary.chmod(0o755)
 for index,name in enumerate(NAMES):
  before_path=ROOT/"before"/name;after_path=ROOT/"after"/name
  before=before_path.read_text();after=after_path.read_text()
  assert binding(before_path)["git_blob"]==EXPECTED_BLOBS[index]
  if args.repo is not None:
   live=args.repo/".github"/"workflows"/name
   assert live.read_bytes()==after_path.read_bytes(),"Live workflow differs from reviewed snapshot: "+name
  old=yaml.safe_load(before);new=yaml.safe_load(after)
  assert len(old["jobs"])==len(new["jobs"])==1
  job_name=next(iter(old["jobs"]));old_job=old["jobs"][job_name];new_job=new["jobs"][job_name]
  matches=[i for i,s in enumerate(old_job["steps"]) if "--editor --import --quit" in s.get("run","")]
  assert len(matches)==1
  import_index=matches[0];old_step=old_job["steps"][import_index]["run"]
  expected=copy.deepcopy(old)
  expected["jobs"][job_name]["timeout-minutes"]=MINUTES[index]
  expected_run=old_step.replace("timeout 240s Godot_v4.6.3-stable_linux.x86_64",
                               "timeout 600s Godot_v4.6.3-stable_linux.x86_64")
  expected_run=expected_run.replace("--headless --path . --editor --import --quit",
       "--headless --single-threaded-scene --path . --editor --import --quit")
  old_regex=("SCRIPT ERROR:|Parse Error:|ERROR: Failed to load" if index==2 else
             "SCRIPT ERROR:|Parse Error:|Shader compilation failed|ERROR: Failed to load")
  assert old_regex in expected_run
  expected_run=expected_run.replace(old_regex,NEW_REGEX)
  expected["jobs"][job_name]["steps"][import_index]["run"]=expected_run
  assert new==expected,"Unexpected semantic workflow mutation: "+name
  assert new["permissions"]==old["permissions"]=={"contents":"read"}
  assert new_job["steps"][import_index]["run"]==expected_run
  for step in new_job["steps"]:
   if "run" not in step:continue
   run=subprocess.run(["bash","-n"],input=step["run"],text=True,capture_output=True)
   assert run.returncode==0,(name,run.stderr)
   shell_blocks+=1
  for case,log,status,accepted in FIXTURES:
   cwd=temporary/(str(index)+"-"+str(len(checks)));cwd.mkdir()
   env=dict(os.environ,PATH=str(temporary)+os.pathsep+os.environ.get("PATH",""),
        RUNNER_TEMP=str(cwd),LUMO_IMPORT_FIXTURE_LOG=log,LUMO_IMPORT_FIXTURE_EXIT=str(status))
   run=subprocess.run(["bash","-c",expected_run],cwd=cwd,env=env,text=True,capture_output=True)
   assert (run.returncode==0)==accepted,(name,case,run.returncode,run.stdout,run.stderr)
   if status:assert run.returncode==status,(name,case,run.returncode)
   checks.append({"workflow":name,"fixture":case,"expected_accept":accepted,
                  "exit_code":run.returncode,"result":"PASS"})
  difference="".join(difflib.unified_diff(before.splitlines(keepends=True),after.splitlines(keepends=True),
      fromfile="a/.github/workflows/"+name,tofile="b/.github/workflows/"+name))
  (REPORT/(name+".diff")).write_text(difference)
  sources.append({"path":".github/workflows/"+name,"before":binding(before_path),"after":binding(after_path),
      "job_timeout_minutes":MINUTES[index],"import_timeout_seconds":600,
      "unchanged_runtime_steps":len(new_job["steps"])-1,"all_other_yaml_nodes_unchanged":True})
report={"schema_version":1,"result":"PASS","scope":"Three exact workflow files only. Actual YAML parsing, all15 Bash blocks, and33 synthetic import-log/exit fixtures. No real Godot import or runtime/visual acceptance claimed.",
 "native_head_before_patch":"994ae4750cd2ddb051ee2399b744538df696b631",
 "sources":sources,"shell_blocks_checked":shell_blocks,"fixtures":checks,
 "fixture_count":len(checks),"permissions_and_triggers_preserved":True,
 "later_regressions_and_markers_preserved":True,"all_nonimport_timeouts_preserved":True,
 "live_workflow_binding_checked":args.repo is not None,
 "python_version":sys.version,"yaml_version":yaml.__version__,"script":binding(Path(__file__))}
assert shell_blocks==15 and len(checks)==33
(REPORT/"validation.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps({"result":report["result"],"shell_blocks":shell_blocks,"fixtures":len(checks),"sources":sources},indent=2))
