#!/usr/bin/env python3
"""Build a source-bound, asset-free geometry fixture; no full-world claim."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repo', type=Path, help='Existing checkout with the observed72 Git objects; never fetches or clones')
parser.add_argument('--originals', type=Path)
parser.add_argument('--candidate', type=Path)
parser.add_argument('--output-dir', type=Path, default=ROOT)
parser.add_argument('--reference-capture', type=Path, default=Path('/tmp/lumo-darkride72-visual-review/frames/sonnenhafen-darkride/capture.json'))
parser.add_argument('--probe-source', type=Path, default=ROOT / 'geometry_probe.gd')
args = parser.parse_args()
OUTPUT = args.output_dir.resolve()
ORIGINALS = (args.originals or (OUTPUT / 'originals')).resolve()
CANDIDATE = (args.candidate or args.repo or (ROOT / 'candidate')).resolve()
FIXTURE = OUTPUT / 'fixture'
EXPECTED = {
 'scripts/games/kart_world.gd': '265255f3c1fd5e16e82616614364abac1492d440',
 'scripts/games/kart_passage_gate_art.gd': '215a63c199c4320d361ae4b3f26b5bbbc3c04cce',
 'scripts/games/kart_passage_art.gd': '1388a65f522c649e0fe393e12b5f43b2e8ae99f0',
 'scripts/games/kart_passages.gd': 'ac3fd64911fd6d2a2465d06ce8ffd56fcc87a144',
 'scripts/games/kart_passage_specs.gd': '87a7ade8e5dcf0fdff543f6ccae181e84150c344',
 'scripts/games/kart_passage_mesh.gd': 'aaf3946177c9f17d184c3546b2f24884dede159b',
 'scripts/games/kart_sonnenhafen_long_course.gd': 'fa1fd0d34b4bd6d430e1f35cb0e528957515a1dc',
 'scripts/games/kart_track_thrills.gd': '72dd8a923efaa20ae6ab31b749fb05d511efd4a3',
 'scripts/games/kart_tracks.gd': '0b62b392867498023c8b16066c3275a305f6a8ed',
 'scripts/games/kart_adventure_routes.gd': 'df05f9020bc5d466271d6230645a6e7df6257ce5',
 'scripts/games/kart_sonnenhafen_stunt_sequence.gd': 'ff1f22a28ffd2b1a5614c9c36065a5b7905378fd',
 'scripts/games/vulkanexpress/vulkan_passages.gd': '751de466f3ed1e5d6d903cd450984db1485ca89a',
 'scripts/games/wolkensturm/wolken_passages.gd': '04c193a29678ac084aa6f832d1b01db83ee25ca0',
 'scripts/games/kristallflut/flut_passages.gd': '9b9f03f5f6c811b7c3366d5e9d14b2aa5788fd18',
 'scripts/tests/kart_sonnenhafen_darkride_capture.gd': '2e7d70538c6ff4f17beb95f476b725282ee15914',
 'project.godot': 'af44a1d48b5167b9743b70db943f1e5c42c98a19',
}

def git_blob(data):
 return hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()

def function(text, name):
 match = re.search(r'^(?:static )?func ' + re.escape(name) + r'\(', text, re.M)
 assert match, name
 rest = text[match.start():]
 end = re.search(r'\n(?:static )?func ', rest)
 return rest[:end.start() if end else len(rest)].rstrip() + '\n'

def write(path, text):
 path.parent.mkdir(parents=True, exist_ok=True)
 path.write_text(text, encoding='utf-8')

bindings = {}
for path, expected in EXPECTED.items():
 if args.repo is not None and not (ORIGINALS / path).is_file():
  result = subprocess.run(['git', '-C', str(args.repo), 'show', '72cd124f37d7bca04bcb4d772718176cf0baacc2:' + path], capture_output=True, check=True)
  destination = ORIGINALS / path
  destination.parent.mkdir(parents=True, exist_ok=True)
  destination.write_bytes(result.stdout)
 data = (ORIGINALS / path).read_bytes()
 assert git_blob(data) == expected, path
 bindings[path] = {'git_blob': expected, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
for path in EXPECTED:
 if path.endswith(('kart_passages.gd', 'kart_passage_specs.gd', 'kart_passage_mesh.gd', 'kart_passage_gate_art.gd', 'kart_sonnenhafen_long_course.gd', 'vulkan_passages.gd', 'wolken_passages.gd', 'flut_passages.gd')):
  target = FIXTURE / path
  target.parent.mkdir(parents=True, exist_ok=True)
  shutil.copyfile(ORIGINALS / path, target)

world_text = (ORIGINALS / 'scripts/games/kart_world.gd').read_text()
frame = function(world_text, 'frame')
special = '\tif track_id == GARDEN.ID:\n\t\treturn GARDEN.frame(self, distance)\n'
assert frame.count(special) == 1
frame = frame.replace(special, '')
world_prelude = '''extends Node3D
const COURSE = preload("res://scripts/games/kart_sonnenhafen_long_course.gd")
const THRILLS = {"BANK_GAIN": 13.0, "BANK_LIMIT": PI / 5.0, "BANK_STEP": 2.0}
var track_id: String = "sonnenhafen"
var definition: Dictionary = {"points": COURSE.points()}
var curve: Curve3D
var length: float = 0.0
var thrill_bank := PackedFloat32Array()
var props: Array[Dictionary] = []

func setup() -> void:
 _make_legacy_curve()
 length = curve.get_baked_length()

func road_width_at(_distance: float) -> float:
 return 10.8

func _prop(kind: String, at: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY, glow: bool = false) -> void:
 # Exact production batch transform; only records the board/portal geometry.
 props.append({"kind": kind, "transform": Transform3D(basis.scaled_local(size), at), "color": color, "glow": glow})

'''
world_prelude = re.sub(r'^ ', '\t', world_prelude, flags=re.M)
geometry = '\n'.join(function(world_text, name) for name in ['_make_legacy_curve', 'forward', 'bank_weight', 'position_at']) + '\n' + frame
for variant, source_root in [('before', ORIGINALS), ('after', CANDIDATE)]:
 selected_world = (source_root / 'scripts/games/kart_world.gd').read_text()
 write(FIXTURE / f'world_{variant}.gd', world_prelude + geometry + '\n' + function(selected_world, '_sign'))
 stunt = (source_root / 'scripts/games/kart_sonnenhafen_stunt_sequence.gd').read_text()
 constants = []
 for name in ['TUNNEL_FRACTION', 'PORTAL_SETBACK_M', 'PORTAL_RADIUS', 'PORTAL_BASE_HEIGHT', 'NAVY', 'CYAN', 'ORANGE', 'GOLD']:
  match = re.search(r'^const ' + name + r':[^\n]+', stunt, re.M)
  assert match, name
  constants.append(match.group())
 write(FIXTURE / f'portal_{variant}.gd', 'extends RefCounted\n' + '\n'.join(constants) + '\n\n' + function(stunt, 'tunnel_start') + '\n' + function(stunt, '_tunnel_portal'))
 art = (source_root / 'scripts/games/kart_passage_art.gd').read_text()
 write(FIXTURE / f'warning_{variant}.gd', art)

capture = (CANDIDATE / 'scripts/tests/kart_sonnenhafen_darkride_capture.gd').read_text()
write(FIXTURE / 'capture_lane.gd', 'extends RefCounted\nconst PASSAGES = preload("res://scripts/games/kart_passages.gd")\n\n' + function(capture, '_driver_capture_lane'))
write(FIXTURE / 'project.godot', 'config_version=5\n[application]\nconfig/name="Lumo bounded Darkride geometry proof"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
shutil.copyfile(args.probe_source, FIXTURE / 'geometry_probe.gd')
capture_path = args.reference_capture.resolve()
shutil.copyfile(capture_path, FIXTURE / 'reference_capture.json')
for path in ['scripts/games/kart_world.gd', 'scripts/games/kart_sonnenhafen_stunt_sequence.gd', 'scripts/games/kart_passage_art.gd', 'scripts/tests/kart_sonnenhafen_darkride_capture.gd']:
 data = (CANDIDATE / path).read_bytes()
 bindings['candidate/' + path] = {'git_blob': git_blob(data), 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
data = capture_path.read_bytes()
bindings['observed72/capture.json'] = {'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
write(OUTPUT / 'source_bindings.json', json.dumps({'source_commit': '72cd124f37d7bca04bcb4d772718176cf0baacc2', 'bindings': bindings, 'scope': 'Exact source-extracted Sonnenhafen curve/frame/sign/portal and full unchanged gate builder. Headless geometric and text-layout measurement; not a full-world render or gameplay acceptance.', 'fixture_specializations': ['Garden-only frame branch removed; selected track is Sonnenhafen.', 'Sonnenhafen road width 10.8 m is the unchanged non-bridge return in road_width_at.', 'Bank weight is zero in the passage-protected interval: thrill _base_blocked includes zone_start-40 to zone_end+25 and _bake_bank writes only inside the selected bank span.', '_prop records the unchanged Transform3D(basis.scaled_local(size), at) instead of building unrelated MultiMesh decoration.']}, indent=2) + '\n')
print('Prepared exact-bound fixture:', FIXTURE)
