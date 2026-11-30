"""Real Git, process and original-archive failure tests for the native producer."""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import yaml
sys.path.insert(0, str(Path(__file__).resolve().parent))
import aggregate
import prepare
import run_job


class NativeProducerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def repo(self):
        root = self.root / 'repo'; root.mkdir()
        subprocess.run(['git', 'init', '-q', str(root)], check=True)
        for key, value in [('user.email', 'fixture@example.invalid'), ('user.name', 'Native fixture')]:
            subprocess.run(['git', '-C', str(root), 'config', key, value], check=True)
        (root / 'scripts').mkdir(); (root / 'assets').mkdir()
        (root / 'scripts/probe.gd').write_text('extends Node\n')
        (root / 'assets/kart.glb').write_bytes(b'tracked fixture resource')
        (root / 'README.md').write_text('first\n')
        subprocess.run(['git', '-C', str(root), 'add', '.'], check=True)
        subprocess.run(['git', '-C', str(root), 'commit', '-qm', 'fixture'], check=True)
        return root, run_job.git(root, 'rev-parse', 'HEAD'), run_job.git(root, 'rev-parse', 'HEAD^{tree}')

    def test_unknown_setup_actions_and_mutating_commands_are_rejected(self):
        plan = {'jobs': [{'key': 'example', 'workflow': 'w.yml', 'source_job': 'qa', 'matrix': {}, 'baseline_commits': []}]}
        for step in [{'run': 'echo engine >> $GITHUB_PATH\n'}, {'uses': 'unknown/action@v1'}, {'run': 'git push origin HEAD\n'}]:
            (self.root / 'w.yml').write_text(yaml.safe_dump({'jobs': {'qa': {'timeout-minutes': 5, 'steps': [step]}}}))
            with self.subTest(step=step), self.assertRaises(prepare.provenance.GateError):
                prepare.bind_jobs(self.root, plan, {})

    def test_bound_block_cannot_change(self):
        path = self.root / 'w.yml'
        path.write_text(yaml.safe_dump({'jobs': {'qa': {'timeout-minutes': 5, 'steps': [{'run': 'exit 0\n'}]}}}))
        plan = {'jobs': [{'key': 'example', 'workflow': 'w.yml', 'source_job': 'qa', 'matrix': {}, 'baseline_commits': []}]}
        job = prepare.bind_jobs(self.root, plan, {})[0]
        run_job.workflow_definition(path, job)
        path.write_text(path.read_text().replace('exit 0', 'exit 1'))
        with self.assertRaises(ValueError): run_job.workflow_definition(path, job)

    def test_exit_zero_does_not_hide_engine_errors(self):
        with self.assertRaises(prepare.provenance.GateError):
            aggregate.checked_engine([sys.executable, '-c', "print('PASS');print('ERROR: broken resource')"], self.root, dict(os.environ), self.root/'engine.log', 5, ('PASS',))

    def test_required_marker_and_nonzero_exit_are_checked(self):
        for code in ["print('other')", "print('PASS');raise SystemExit(7)"]:
            with self.subTest(code=code), self.assertRaises(prepare.provenance.GateError):
                aggregate.checked_engine([sys.executable, '-c', code], self.root, dict(os.environ), self.root/'engine.log', 5, ('PASS',))

    def test_timeout_cannot_be_success(self):
        value = run_job.run_process([sys.executable, '-c', 'import time;time.sleep(2)'], self.root, dict(os.environ), self.root/'timeout.log', .05)
        self.assertEqual(value['exit_code'], 124); self.assertTrue(value['timed_out'])

    def test_negated_grep_blocks_error_and_missing_log(self):
        code, _ = run_job.adapt_script("! grep -qE 'Parse Error' probe.log\necho continued\n", {})
        for content in [None, 'ERROR: actual engine failure\n', 'clean log\n']:
            if content is not None: (self.root/'probe.log').write_text(content)
            result = subprocess.run(['bash', '-e', '-o', 'pipefail'], input=code, text=True, cwd=self.root, capture_output=True)
            self.assertEqual(result.returncode == 0, content == 'clean log\n')

    def test_head_swap_and_all_tracked_changes_are_detected(self):
        root, commit, tree = self.repo()
        self.assertTrue(run_job.check_source(root, commit, tree)['passed'])
        (root/'README.md').write_text('second\n')
        self.assertFalse(run_job.check_source(root, commit, tree)['passed'])
        subprocess.run(['git', '-C', str(root), 'add', '.'], check=True)
        subprocess.run(['git', '-C', str(root), 'commit', '-qm', 'different clean HEAD'], check=True)
        self.assertFalse(run_job.check_source(root, commit, tree)['passed'])

    def test_only_observed_unchanged_import_derivatives_are_allowed(self):
        root, commit, tree = self.repo()
        (root/'scripts/probe.gd.uid').write_text('uid://fixture\n')
        (root/'assets/kart_0.png').write_bytes(b'embedded image fixture')
        (root/'assets/kart.glb.import').write_text('import fixture\n')
        derived = run_job.imported_derivatives(root)
        self.assertEqual(len(derived), 3)
        self.assertTrue(run_job.check_source(root, commit, tree, derived)['passed'])
        (root/'assets/kart_0.png').write_bytes(b'changed image')
        self.assertFalse(run_job.check_source(root, commit, tree, derived)['passed'])
        (root/'scripts/injected.gd').write_text('extends Node\n')
        with self.assertRaises(ValueError): run_job.imported_derivatives(root)

    def cell(self):
        directory = self.root/'cell'; directory.mkdir()
        job = {'key': 'example', 'workflow_blob': 'b'*40, 'matrix': {}, 'steps': [{'index': 0, 'kind': 'run', 'run_sha256': 'a'*64, 'condition': None}]}
        manifest = {'execution_provider': 'github', 'product_commit': '1'*40, 'product_tree': '2'*40, 'pipeline_id': '12', 'policy_sha256': 'c'*64, 'source': {'commit':'1'*40}, 'execution_commit':'1'*40, 'source_transport':'provider-checkout', 'engine': {'version':'4.6.3.fixture','binary_sha256':'d'*64}}
        result = {'schema_version':2,'job':'example','provider':'github','workflow_blob':job['workflow_blob'],'engine_version':manifest['engine']['version'],'engine_binary_sha256':manifest['engine']['binary_sha256'],'status':'passed','fresh_checkout':True,'fresh_import':True,'source_integrity':{'passed':True},'initial_import':{'exit_code':0},'steps':[{**job['steps'][0],'status':'passed','exit_code':0,'timed_out':False}]}
        for key in ['product_commit','product_tree','pipeline_id','policy_sha256','source','execution_commit','source_transport']:result[key]=manifest[key]
        self.write_cell(directory,result)
        return directory,job,manifest,result

    def write_cell(self,directory,result):
        result.pop('archive',None);data=b'Actual native fixture log\n'
        with zipfile.ZipFile(directory/'proof.zip','w') as archive:
            archive.writestr('result.json',json.dumps(result))
            archive.writestr('runner/source-integrity.json',json.dumps({'passed':True}))
            archive.writestr('runner/initial-import.log','Godot fixture imported\n')
            archive.writestr('original.log',data)
            archive.writestr('artifact-manifest.json',json.dumps([{'path':'original.log','bytes':len(data),'sha256':hashlib.sha256(data).hexdigest()}]))
        result['archive']={'bytes':(directory/'proof.zip').stat().st_size,'sha256':run_job.sha256(directory/'proof.zip')}
        run_job.write_json(directory/'result.json',result)

    def test_original_archive_and_executed_steps_are_both_mandatory(self):
        directory,job,manifest,result=self.cell();aggregate.validate_cell(directory,job,manifest)
        result['steps'][0]['status']='skipped';self.write_cell(directory,result)
        with self.assertRaises(prepare.provenance.GateError):aggregate.validate_cell(directory,job,manifest)

    def test_changed_archive_and_wrong_provider_block(self):
        directory,job,manifest,result=self.cell()
        with (directory/'proof.zip').open('ab') as target:target.write(b'changed')
        with self.assertRaises(prepare.provenance.GateError):aggregate.validate_cell(directory,job,manifest)
        result['provider']='gitlab';self.write_cell(directory,result)
        with self.assertRaises(prepare.provenance.GateError):aggregate.validate_cell(directory,job,manifest)

    def test_missing_native_cell_cannot_reach_pack_export(self):
        policy={'fixture':True};(self.root/'ci').mkdir();run_job.write_json(self.root/'ci/dual-platform-policy.json',policy)
        manifest={'checkout_root':str(self.root),'policy_sha256':prepare.provenance.object_sha256(policy),'jobs':[{'key':'mandatory'}]}
        with patch.object(aggregate,'export_and_boot') as exporter:
            with self.assertRaises(prepare.provenance.GateError):aggregate.aggregate(manifest,self.root/'missing',self.root/'output')
            exporter.assert_not_called()

    def test_policy_and_both_executable_plans_have_complete_roster(self):
        root=Path(__file__).resolve().parents[2]
        plan=json.loads((root/'ci/dual_native/plan.json').read_text());policy=json.loads((root/'ci/dual-platform-policy.json').read_text());jobs={j['key']for j in plan['jobs']}
        self.assertEqual(len(jobs),48);self.assertEqual(jobs|{'pck-export-boot'},{j['id']for j in policy['required_checks']})
        gl=yaml.safe_load((root/'.gitlab/ci/dual-native.yml').read_text())
        self.assertEqual(jobs,set(gl['native:full']['parallel']['matrix'][0]['NATIVE_JOB']))
        self.assertIn('reference-driver-all',jobs);self.assertIn('lumo-nextgen-fleet-review',jobs)


if __name__ == '__main__':unittest.main()
