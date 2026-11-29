#!/usr/bin/env python3
"""Run the real kart audio in a small, source-bound Godot project.

No renderer assets, mock audio implementation, network, or Android templates.
The fixture copies the production scripts and samples unchanged. Evidence
contains all source hashes, the exact engine version and native mixer logs.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SAMPLE_FILE_TEST = ROOT / 'tools/tests/test_kart_motor_samples.py'
SCRIPTS = {
    'scripts/tests/kart_motor_loop_bounds.gd': '[KartMotorLoopBounds] PASS',
    'scripts/tests/kart_sample_motor_regression.gd': '[KartSampleMotor] PASS',
    'scripts/tests/kart_music_refresh_regression.gd': '[KartMusicRefresh] PASS',
    'scripts/tests/kart_workshop_motor_voices.gd': '[WorkshopMotorVoices] PASS',
}
PRELOAD = re.compile(r'preload\(\s*[\"\']res://([^\"\']+)[\"\']\s*\)')
ERROR = re.compile(r'(?m)^(?:SCRIPT ERROR:|ERROR:|USER ERROR:|WARNING:)')


def sha(path: Path) -> str:
    return hashlib.file_digest(path.open('rb'), 'sha256').hexdigest()


def run(command: list[str], cwd: Path, log: Path, required: str = '') -> str:
    env = dict(os.environ, GODOT_SILENCE_ROOT_WARNING='1')
    with log.open('w', encoding='utf-8') as output:
        result = subprocess.run(command, cwd=cwd, stdout=output,
                                stderr=subprocess.STDOUT, env=env, timeout=150)
    text = log.read_text(encoding='utf-8')
    if result.returncode or ERROR.search(text) or (required and required not in text):
        raise RuntimeError(f'{log.name}: exit={result.returncode}\n{text[-12000:]}')
    return text


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--output', default='exports/kart-audio')
    args = parser.parse_args()
    if not SAMPLE_FILE_TEST.is_file():
        raise FileNotFoundError(f'Required sample-file test is missing: {SAMPLE_FILE_TEST}')
    executable = shutil.which(args.godot) or args.godot
    engine = str(Path(executable).resolve())
    version = subprocess.check_output([engine, '--version'], text=True).strip()
    if not version.startswith('4.6.3.stable.'):
        raise RuntimeError(f'Expected project target Godot 4.6.3, got {version}')
    out = Path(args.output).resolve()
    out.mkdir(parents=True, exist_ok=True)
    selected: set[str] = set(SCRIPTS)
    pending = list(selected)
    while pending:
        name = pending.pop()
        source = ROOT / name
        if not source.is_file():
            raise FileNotFoundError(source)
        if source.suffix != '.gd':
            continue
        for dependency in PRELOAD.findall(source.read_text(encoding='utf-8')):
            if dependency not in selected:
                selected.add(dependency)
                pending.append(dependency)
    for directory in ('motors', 'music_refresh', 'fx'):
        for path in (ROOT / 'assets/audio/kart' / directory).rglob('*'):
            if path.is_file() and path.suffix in ('.wav', '.ogg', '.import', '.json', '.md'):
                selected.add(path.relative_to(ROOT).as_posix())
    selected.add('assets/audio/kart/collision.ogg')
    import_file = ROOT / 'assets/audio/kart/collision.ogg.import'
    if import_file.is_file():
        selected.add(import_file.relative_to(ROOT).as_posix())
    bindings = {name: sha(ROOT / name) for name in sorted(selected)}
    (out / 'source-bindings.json').write_text(
        json.dumps(bindings, indent=2) + '\n', encoding='utf-8')
    (out / 'engine.txt').write_text(version + '\n', encoding='utf-8')
    sample_results = run(
        [shutil.which('python3') or 'python3', '-m', 'unittest', 'discover',
         '-s', 'tools/tests', '-p', SAMPLE_FILE_TEST.name, '-v'],
        ROOT, out / 'sample-files.log', 'OK')
    sample_count = re.search(r'(?m)^Ran ([1-9]\d*) tests? in ', sample_results)
    if sample_count is None:
        raise RuntimeError('sample-files.log: no sample-file tests were executed')
    with tempfile.TemporaryDirectory(prefix='lumo-audio-qa-') as temporary:
        fixture = Path(temporary)
        for name in sorted(selected):
            target = fixture / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, target)
        (fixture / 'project.godot').write_text(
            'config_version=5\n[application]\nconfig/name="Lumo audio source checks"\n'
            '[editor]\nimport/use_multiple_threads=false\n'
            '[threading]\nworker_pool/max_threads=2\n'
            '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding='utf-8')
        run([engine, '--headless', '--audio-driver', 'Dummy', '--path', str(fixture),
             '--editor', '--import', '--quit'], fixture, out / 'import.log')
        import_changes = [name for name, digest in bindings.items()
                          if sha(fixture / name) != digest]
        if import_changes:
            raise RuntimeError(f'Clean import modified versioned audio inputs: {import_changes}')
        for script, marker in SCRIPTS.items():
            run([engine, '--headless', '--verbose', '--audio-driver', 'Dummy', '--path', str(fixture),
                 '--script', 'res://' + script], fixture,
                out / (Path(script).stem + '.log'), marker)
        # Exercise imported sample remapping through an actual exported PCK.
        (fixture / 'export_presets.cfg').write_text(
            '[preset.0]\nname="AudioChecks"\nplatform="Linux"\nrunnable=true\n'
            'export_filter="all_resources"\ninclude_filter="*.json,*.md"\n'
            'exclude_filter=""\nexport_path=""\nscript_export_mode=2\n'
            '[preset.0.options]\nbinary_format/architecture="x86_64"\n', encoding='utf-8')
        pack = out / 'kart-audio-checks.pck'
        run([engine, '--headless', '--audio-driver', 'Dummy', '--path', str(fixture),
             '--export-pack', 'AudioChecks', str(pack)], fixture, out / 'pack-export.log')
        clean = fixture / 'empty-cwd'
        clean.mkdir()
        for script, marker in SCRIPTS.items():
            run([engine, '--headless', '--verbose', '--audio-driver', 'Dummy', '--main-pack', str(pack),
                 '--script', 'res://' + script], clean,
                out / (Path(script).stem + '-packed.log'), marker)
    changed = [name for name, digest in bindings.items() if sha(ROOT / name) != digest]
    if changed:
        raise RuntimeError(f'Production sources changed during validation: {changed}')
    summary = {'engine': version, 'source_files': len(bindings),
               'production_sources_unchanged': True, 'native_mixer': 'PASS',
               'imported_inputs_unchanged': True,
               'packed_mixer': 'PASS', 'sample_file_tests': 'PASS',
               'sample_file_test_count': int(sample_count.group(1)),
               'scope': 'Production audio scripts and samples; no full race, Android or subjective listening approval.'}
    (out / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n', encoding='utf-8')
    print('[KartAudioChecks] PASS: actual sources, PCM, music and exported PCK verified')


if __name__ == '__main__':
    main()
