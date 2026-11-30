#!/usr/bin/env python3
"""Independently compare existing RSCC outputs with targeted original ZIP members.

No product writes, import, engine execution, regeneration, or network access.
"""
from pathlib import Path
import copy
import hashlib
import json
import struct
import zipfile
import zstandard

ROOT = Path('/tmp/lumo-gitlab-native-20261130/brake-material-provenance-refresh-20261130')
ARCHIVE = Path('/opt/codex/downloads/648cbd95-bf0a-4375-acaa-ab14a4f0a0ea/74e1ac13-166e-4746-9ac5-96a5950ccc0d')
RUNTIME_FILE = Path('/tmp/lumo-gitlab-native-20261130/brake-material-candidate-20261130/scripts/games/kart_production_vehicle.gd')
OLD = 'ea6d24d8875c354facdebb8898c836834a43cc79b882ca2edb9c618faa49d4d7'
NEW = '4c11b020c41e7e9408f9af4f475f2420202e3ec6b977a11946e4ca4e00b1279b'
BASE = '76d7f0ab8996728e294665ef2c9dc3f8b84c6bed'
TREE = '71200bffce7a30b10d68324aa4ccd37858854e51'
PREFIX = 'lumo-godot-import-20261130-integration-lumo-fleet-audio-20261129/'
MANIFEST = 'assets/kart/production/meshy_feedback/manifest.json'
RUNTIME = 'scripts/games/kart_production_vehicle.gd'


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def identity(raw):
    return {'bytes': len(raw), 'sha256': sha(raw),
            'git_blob': hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest()}


def decode(raw):
    assert raw[:4] == raw[-4:] == b'RSCC'
    mode, block_size, total = struct.unpack_from('<III', raw, 4)
    assert mode == 2 and block_size == 4096 and 0 < total < 8 * 1024 * 1024
    count = total // block_size + 1
    cursor = 16 + 4 * count
    lengths = struct.unpack_from('<' + str(count) + 'I', raw, 16)
    assert all(lengths) and cursor + sum(lengths) == len(raw) - 4
    blocks, parts = [], []
    for index, length in enumerate(lengths):
        block = raw[cursor:cursor + length]
        cursor += length
        assert zstandard.get_frame_parameters(block).dict_id == 0
        decoder = zstandard.ZstdDecompressor().decompressobj()
        part = decoder.decompress(block)
        assert decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail
        assert len(part) == (block_size if index < count - 1 else total % block_size)
        blocks.append(block)
        parts.append(part)
    assert cursor == len(raw) - 4
    body = b''.join(parts)
    assert len(body) == total
    return body, blocks, (mode, block_size, total)


def property_names(body):
    # This reader intentionally accepts only the observed, pinned ArrayMesh profile.
    assert struct.unpack_from('<5I', body, 0) == (0, 0, 4, 6, 6)
    length = struct.unpack_from('<I', body, 20)[0]
    assert body[24:24 + length] == b'ArrayMesh\0'
    at = 24 + length
    assert struct.unpack_from('<Q', body, at)[0] == 0
    at += 8
    assert struct.unpack_from('<I', body, at)[0] == 3
    at += 4 + 8
    assert body[at:at + 44] == b'\0' * 44
    at += 44
    count = struct.unpack_from('<I', body, at)[0]
    at += 4
    table = []
    for _ in range(count):
        length = struct.unpack_from('<I', body, at)[0]
        at += 4
        value = body[at:at + length]
        at += length
        assert value.endswith(b'\0')
        table.append(value[:-1].decode())
    return table


def string(value):
    raw = value.encode() + b'\0'
    return struct.pack('<II', 5, len(raw)) + raw


def main():
    prep = json.loads((ROOT / 'PREPARATION.json').read_text())
    report = json.loads((ROOT / 'candidate/provenance-refresh-report.json').read_text())
    for entry in prep['files']:
        actual = identity(Path(entry['local_path']).read_bytes())
        assert all(actual[key] == entry[key] for key in actual), entry['local_path']
    assert sha(RUNTIME_FILE.read_bytes()) == NEW
    assert report['base_commit'] == BASE and report['base_tree'] == TREE
    reports = {row['path']: row for row in report['resources']}
    assert len(reports) == 42
    rows, expected_paths, modes, block_hist, source_files = [], set(), set(), {}, []
    with zipfile.ZipFile(ARCHIVE) as source:
        assert source.comment.decode() == BASE
        all_names = source.namelist()

        def read(path):
            member = PREFIX + path
            assert all_names.count(member) == 1
            return source.read(member)

        old_manifest = read(MANIFEST)
        assert sha(old_manifest) == '375ffb84b3d0ad7d71de737d9d41c9e69c57ebd2bd874265c718d97a0ab4e284'
        original = json.loads(old_manifest)
        expected = copy.deepcopy(original)
        assert original['schema_version'] == 3 and original['complete'] and original['failures'] == []
        sources = original['generator_sources']
        assert list(sources) == ['scripts/games/kart_meshy_feedback.gd', RUNTIME, 'tools/art/build_meshy_feedback.gd']
        assert sources[RUNTIME] == OLD
        for path, digest in sources.items():
            raw = read(path)
            assert sha(raw) == digest
            source_files.append({'path': path, **identity(raw)})
        expected['generator_sources'][RUNTIME] = NEW
        assert old_manifest.count(OLD.encode()) == 1
        expected_manifest = old_manifest.replace(OLD.encode(), NEW.encode(), 1)
        families = set()
        for family, output_family in zip(original['vehicles'], expected['vehicles']):
            assert family['id'] not in families
            families.add(family['id'])
            assert len(family['outputs']) == 3 and {item['lod'] for item in family['outputs']} == {0, 1, 2}
            for item, output_item in zip(family['outputs'], output_family['outputs']):
                path = item['path']
                assert path == f"assets/kart/production/meshy_feedback/{family['id']}_lod{int(item['lod'])}.res"
                assert path not in expected_paths
                expected_paths.add(path)
                old, new = read(path), (ROOT / 'candidate' / path).read_bytes()
                assert sha(old) == item['sha256']
                modes.add(source.getinfo(PREFIX + path).external_attr >> 16)
                old_body, old_blocks, old_profile = decode(old)
                new_body, new_blocks, new_profile = decode(new)
                assert old_profile == new_profile and old[:16] == new[:16] and old[-4:] == new[-4:]
                table = property_names(old_body)
                assert table == property_names(new_body) and table.count('metadata/feedback_generator_sha256') == 1
                field_index = table.index('metadata/feedback_generator_sha256')
                pattern = b''.join(string(key) + string(value) for key, value in sources.items())
                assert old_body.count(pattern) == 1
                start = old_body.index(pattern)
                assert old_body[start - 12:start] == struct.pack('<III', field_index, 26, 3)
                assert old_body.count(OLD.encode()) == 1 and new_body.count(NEW.encode()) == 1
                assert old_body.count(NEW.encode()) == 0
                offset = old_body.index(OLD.encode())
                assert start < offset and offset + 64 < start + len(pattern)
                assert new_body == old_body[:offset] + NEW.encode() + old_body[offset + 64:]
                affected = set(range(offset // 4096, (offset + 63) // 4096 + 1))
                changed = [index for index, pair in enumerate(zip(old_blocks, new_blocks)) if pair[0] != pair[1]]
                assert len(old_blocks) == len(new_blocks) and set(changed) == affected
                for index in range(len(old_blocks)):
                    if index not in affected:
                        assert old_blocks[index] == new_blocks[index]
                    else:
                        a = zstandard.get_frame_parameters(old_blocks[index])
                        b = zstandard.get_frame_parameters(new_blocks[index])
                        assert a.dict_id == b.dict_id == 0 and a.has_checksum == b.has_checksum
                        assert a.content_size == b.content_size
                previous, current, record = identity(old), identity(new), reports[path]
                observed = {
                    'before_sha256': previous['sha256'], 'after_sha256': current['sha256'],
                    'before_blob': previous['git_blob'], 'after_blob': current['git_blob'],
                    'before_bytes': len(old), 'after_bytes': len(new), 'decompressed_bytes': len(old_body),
                    'digest_offset': offset, 'digest_bytes': 64,
                    'before_decompressed_sha256': sha(old_body), 'after_decompressed_sha256': sha(new_body),
                    'before_outside_digest_sha256': sha(old_body[:offset] + old_body[offset + 64:]),
                    'after_outside_digest_sha256': sha(new_body[:offset] + new_body[offset + 64:]),
                    'changed_decompressed_bytes': sum(a != b for a, b in zip(old_body, new_body)),
                    'compressed_blocks': len(old_blocks), 'recompressed_blocks': changed,
                }
                assert all(record[key] == value for key, value in observed.items()), path
                assert all(record[key] is True for key in ['outside_digest_bytes_exact', 'other_compressed_blocks_byte_identical', 'all_mesh_arrays_mounts_frames_bindings_uids_unchanged'])
                assert record['mode'] == record['original_mode'] == '100644'
                old_sha = item['sha256'].encode()
                assert expected_manifest.count(old_sha) == 1
                expected_manifest = expected_manifest.replace(old_sha, sha(new).encode(), 1)
                output_item['sha256'] = sha(new)
                rows.append({'path': path, 'before': previous, 'after': current,
                             'metadata_name_index': field_index, 'digest_offset': offset,
                             'affected_blocks': changed, 'unrelated_decompressed_bytes_exact': True})
                block_hist[str(len(changed))] = block_hist.get(str(len(changed)), 0) + 1
        assert len(families) == 14 and len(expected_paths) == 42
        new_manifest = (ROOT / 'candidate' / MANIFEST).read_bytes()
        assert new_manifest == expected_manifest and json.loads(new_manifest) == expected
        assert len(new_manifest) == len(old_manifest)
        for prefix_key, data in [('before', old_manifest), ('after', new_manifest)]:
            info = identity(data)
            assert report['manifest'][prefix_key + '_sha256'] == info['sha256']
            assert report['manifest'][prefix_key + '_blob'] == info['git_blob']
            assert report['manifest'][prefix_key + '_bytes'] == info['bytes']
        expected_paths.add(MANIFEST)
        actual_paths = {str(p.relative_to(ROOT / 'candidate')) for p in (ROOT / 'candidate/assets').rglob('*') if p.is_file()}
        assert expected_paths == actual_paths
    before_total = sum(row['before']['bytes'] for row in rows)
    after_total = sum(row['after']['bytes'] for row in rows)
    assert before_total == report['total_resource_bytes_before'] == 2081922
    assert after_total == report['total_resource_bytes_after'] == 2081943
    result = {
        'status': 'PASS_BYTE_PROVENANCE_REVIEW_ENGINE_AND_RASTER_PENDING',
        'base_commit': BASE, 'base_tree': TREE,
        'source_archive': {'path': str(ARCHIVE), 'bytes': ARCHIVE.stat().st_size, 'commit_comment': BASE,
                           'scope': 'Targeted ZIP-member reads; all relevant original member hashes independently verified. Whole archive/tree verification previously performed by Root and not repeated here.'},
        'preparation': identity((ROOT / 'PREPARATION.json').read_bytes()),
        'refresh_tool': identity((ROOT / 'tools/art/refresh_meshy_feedback_provenance.py').read_bytes()),
        'original_report': identity((ROOT / 'candidate/provenance-refresh-report.json').read_bytes()),
        'independent_review_script': identity(Path(__file__).read_bytes()),
        'candidate_runtime': {'path': str(RUNTIME_FILE), **identity(RUNTIME_FILE.read_bytes())},
        'verified_original_generator_sources': source_files,
        'resources': rows, 'resource_count': 42,
        'manifest': {'path': MANIFEST, 'before': identity(old_manifest), 'after': identity(new_manifest),
                     'all_other_bytes_and_semantics_unchanged': True},
        'output_count': 43, 'total_resource_bytes_before': before_total,
        'total_resource_bytes_after': after_total, 'resource_byte_delta': after_total - before_total,
        'affected_block_count_histogram': block_hist,
        'zip_unix_mode_values': [oct(value) for value in sorted(modes)],
        'mode_limit': 'The ZIP supplies no Unix mode bits. The intended100644 mode comes from the prior verified Git tree and integration manifest, not from ZIP attributes.',
        'semantic_binding': 'The existing field-name table identifies metadata/feedback_generator_sha256. The uniquely matched typed three-pair dictionary is preceded by that property index, dictionary type26 and pair count3. Only its Production path value changes. Originals are exact hash-bound inputs.',
        'engine_execution_performed': False, 'tests_rerun': False, 'runtime_or_fleet_acceptance_claimed': False,
        'verdict': 'No concrete blocker for subsequent isolated engine/runtime/raster CI with these exact43 outputs and candidate Production source.'
    }
    target = Path(__file__).with_name('review.json')
    target.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'status': result['status'], 'report_path': str(target), 'report_identity': identity(target.read_bytes()),
                      'resources': 42, 'outputs': 43, 'byte_delta': 21, 'affected_blocks': block_hist,
                      'tool': result['refresh_tool'], 'original_report': result['original_report'],
                      'manifest': result['manifest']}, indent=2))


if __name__ == '__main__':
    main()
