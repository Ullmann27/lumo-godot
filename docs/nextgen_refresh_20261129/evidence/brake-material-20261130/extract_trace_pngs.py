from pathlib import Path
import base64
import hashlib
import json
import re

from PIL import Image

ROOT = Path(__file__).resolve().parent
BASE = '76d7f0ab8996728e294665ef2c9dc3f8b84c6bed'
OVERLAY = '4c11b020c41e7e9408f9af4f475f2420202e3ec6b977a11946e4ca4e00b1279b'
source = json.loads((ROOT / 'raw-trace-envelope.json').read_text())['content']
raw = source.encode('utf-8')
(ROOT / 'job-18475959723-complete.trace').write_bytes(raw)

# GitLab inserts timestamped 01O+ continuation fragments into long stdout lines.
# Reassemble those exact fragments before interpreting any payload markers.
logical = []
for physical in source.splitlines():
    match = re.match(r'^\d{4}-\d{2}-\d{2}T[0-9:.]+Z 01O([ +])(.*)$', physical)
    if match is None:
        continue
    marker, body = match.groups()
    if marker == '+':
        assert logical, 'Orphan stdout continuation'
        logical[-1] += body
    else:
        logical.append(body)

expected = {f'nala_comet_lod{lod}_rear_three_quarter_brake_{state}.png'
            for lod in range(3) for state in ('off', 'on')}
records = []
metrics = {}
current = None
chunks = []
for line in logical:
    if line.startswith('[BrakeMaterialCandidate] MEASUREMENTS '):
        value = json.loads(line.split('MEASUREMENTS ', 1)[1])
        assert value['variant'] not in metrics
        metrics[value['variant']] = value['pairs']
    elif line.startswith('BRAKE_PROOF_PAYLOAD_BEGIN '):
        assert current is None
        current = json.loads(line.split('BEGIN ', 1)[1])
        chunks = []
        assert current['file'] in expected
        assert current['kind'] == 'proof_payload'
        assert current['variant'] == 'unpublished_material_candidate'
        assert current['base_commit'] == BASE
        assert current['production_overlay_sha256'] == OVERLAY
        assert current['mime_type'] == 'image/png' and current['reencoded'] is False
    elif line.startswith('BRAKE_PROOF_PAYLOAD_DATA '):
        assert current is not None
        chunk = line.split('DATA ', 1)[1]
        assert 0 < len(chunk) <= 12000
        chunks.append(chunk)
    elif line == 'BRAKE_PROOF_PAYLOAD_END':
        assert current is not None
        data = base64.b64decode(''.join(chunks), validate=True)
        assert len(data) == current['bytes']
        assert hashlib.sha256(data).hexdigest() == current['sha256']
        assert current['file'] not in {record['file'] for record in records}
        path = ROOT / current['file']
        path.write_bytes(data)
        with Image.open(path) as image:
            assert image.format == 'PNG' and image.size == (1280, 960)
            image.verify()
        records.append(current)
        current = None
        chunks = []

assert current is None and len(records) == 6
assert {record['file'] for record in records} == expected
assert sum(record['bytes'] for record in records) <= 2300000
assert set(metrics) == {'baseline', 'candidate'}
assert all(len(pairs) == 6 for pairs in metrics.values())
rear = {variant: [pair for pair in pairs if pair['view'] == 'rear_three_quarter']
        for variant, pairs in metrics.items()}
assert [pair for pair in rear['baseline'] if pair['lod'] == 0][0]['original_rear_pixel_gate_met'] is False
assert len(rear['candidate']) == 3
assert all(pair['original_rear_pixel_gate_met'] for pair in rear['candidate'])
report = {
    'status': 'ACTUAL_NALA_CI_PASSED_ORIGINAL_BYTES_EXTRACTED_VISUAL_REVIEW_PENDING',
    'pipeline_id': 3130720450, 'job_id': 18475959723,
    'harness_commit': '3159f32b18d34bdcd0d54a2b79d20b8130005993',
    'product_base_commit': BASE, 'production_overlay_sha256': OVERLAY,
    'trace_bytes': len(raw), 'trace_sha256': hashlib.sha256(raw).hexdigest(),
    'payload_bytes': sum(record['bytes'] for record in records),
    'images': records, 'measurements': metrics,
    'full_fleet_acceptance': False, 'visual_review_completed': False,
    'apk_includes_material_fix': False,
}
(ROOT / 'EXTRACTED-PROOF.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({key: value for key, value in report.items()
                  if key not in ('images', 'measurements')}))
print(json.dumps({'images': records, 'rear_measurements': {
    variant: [{'lod': pair['lod'], 'changed': pair['changed_pixels'],
               'brighter_red': pair['brighter_red_pixels'],
               'pass': pair['original_rear_pixel_gate_met']} for pair in pairs]
    for variant, pairs in rear.items()}}))
