#!/usr/bin/env python3
"""Validate renderer evidence identity without claiming aesthetic acceptance."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageStat


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(directory: Path, assets: Path) -> dict[str, object]:
    report = json.loads((directory / 'material-capture.json').read_text())
    if report['engine'] != '4.6.3-stable (official)':
        raise ValueError('Renderer evidence uses another engine')
    if report['renderer'] != 'gl_compatibility':
        raise ValueError('Expected the declared GL software renderer')
    if report['size'] != [1200, 800] or not report['adapter']:
        raise ValueError('Missing viewport or renderer adapter evidence')
    captures = report['captures']
    expected = {(asset, mode) for asset in ('comet', 'glider', 'phantom')
                for mode in ('before', 'factory_finish', 'red_paint')}
    actual = {(item['id'], item['mode']) for item in captures}
    if actual != expected or len(captures) != len(expected):
        raise ValueError('Missing or duplicated comparison frame')
    cameras: dict[str, tuple[str, float]] = {}
    for item in captures:
        image_path = directory / item['file']
        if image_path.name != f"{item['id']}_{item['mode']}.png":
            raise ValueError('Unexpected output image path')
        if digest(image_path) != item['image_sha256']:
            raise ValueError('Image hash mismatch')
        if digest(assets / f"{item['id']}.glb") != item['source_sha256']:
            raise ValueError('Source asset hash mismatch')
        camera = (item['camera_transform'], item['camera_size'])
        if item['id'] in cameras and cameras[item['id']] != camera:
            raise ValueError('Comparison camera changed between material modes')
        cameras[item['id']] = camera
        with Image.open(image_path) as image:
            if image.size != (1200, 800):
                raise ValueError('Unexpected image dimensions')
            # Exclude the caption and image edge: a caption-only black frame
            # cannot satisfy the source visibility check.
            crop = image.convert('RGB').crop((250, 170, 950, 690))
            if max(ImageStat.Stat(crop).stddev) < 4:
                raise ValueError('No visible rendered geometry in center crop')
    return {'frames': len(captures), 'sources': len(cameras),
            'scope': 'image identity and visible geometry; human visual review still required',
            'engine': report['engine'], 'renderer': report['renderer'],
            'adapter': report['adapter']}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('capture_directory', type=Path)
    parser.add_argument('source_directory', type=Path)
    args = parser.parse_args()
    result = verify(args.capture_directory, args.source_directory)
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
