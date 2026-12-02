#!/usr/bin/env python3
"""Reproduce the bounded diagnostic search, checking full independently logged CI SHA256s.
Reconstructed buffers are witnesses, never represented as downloaded CI artifact bytes.
"""
from __future__ import annotations
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import struct

FORMAT = 34896613399
DESIGNS = ("comet", "boru_rally", "noa_tide", "turbo")

def sha(data):
    return hashlib.sha256(data).hexdigest()

def allowed(old, new):
    return (0 <= new <= 65535 and old != 32767 and new != 32767
            and old & 32768 == new & 32768 and abs(new - old) == 1)

def search(data, count, target):
    assert len(data) == count * 12
    candidate = bytearray(data)
    for vertex in range(count):
        offset = vertex * 8 + 6
        old = struct.unpack_from("<H", data, offset)[0]
        for step in (-1, 1):
            new = old + step
            if not allowed(old, new):
                continue
            struct.pack_into("<H", candidate, offset, new)
            if sha(candidate) == target:
                return bytes(candidate), [(vertex, old, new)], "single angle"
        candidate[offset:offset + 2] = data[offset:offset + 2]
    groups = defaultdict(list)
    for vertex in range(count):
        offset = vertex * 8 + 6
        old = struct.unpack_from("<H", data, offset)[0]
        axis = data[count * 8 + vertex * 4:count * 8 + vertex * 4 + 4]
        groups[(old, axis)].append(vertex)
    for (old, _axis), vertices in groups.items():
        if len(vertices) < 2:
            continue
        for step in (-1, 1):
            new = old + step
            if not allowed(old, new):
                continue
            for vertex in vertices:
                struct.pack_into("<H", candidate, vertex * 8 + 6, new)
            if sha(candidate) == target:
                return bytes(candidate), [(vertex, old, new) for vertex in vertices], "identical angle/axis group"
        for vertex in vertices:
            candidate[vertex * 8 + 6:vertex * 8 + 8] = data[vertex * 8 + 6:vertex * 8 + 8]
    raise AssertionError("No witness within the explicitly bounded diagnostic search")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--captured", type=Path, required=True)
    parser.add_argument("--ci-records", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    rows = []
    for design in DESIGNS:
        local = json.loads((args.captured / (design + ".json")).read_text())
        ci = json.loads((args.ci_records / (design + "-record.json")).read_text())
        for index, (before, after) in enumerate(zip(local["surfaces"], ci["observations"]["source"]["surfaces"])):
            path = args.captured / f"{design}_surface{index}_vertex_data.bin"
            data = path.read_bytes()
            assert sha(data) == before["buffers"]["vertex_data"]["sha256"]
            target = after["raw_buffers"]["vertex_data"]["sha256"]
            if sha(data) == target:
                continue
            assert before["format"] == after["format"] == FORMAT
            assert before["vertex_count"] == after["vertex_count"]
            for channel in ("attribute_data", "index_data", "skin_data"):
                assert before["buffers"][channel]["sha256"] == after["raw_buffers"][channel]["sha256"]
            witness, changes, method = search(data, before["vertex_count"], target)
            saved = args.captured / f"{design}_surface{index}_ci_hash_reconstructed_vertex_data.bin"
            assert witness == saved.read_bytes(), "Previously recorded reconstruction differs"
            rows.append({"design": design, "surface": index, "method": method,
                         "local_sha256": sha(data), "actual_ci_sha256": target,
                         "matches": [{"vertex": vertex, "byte_offset": vertex * 8 + 6,
                                      "stored": old, "ci": new, "delta": new - old}
                                     for vertex, old, new in changes]})
    assert len(rows) == 3 and sum(len(r["matches"]) for r in rows) == 4
    report = {"passed": True, "scope": "Full SHA256-verified reconstruction of actual CI raw vertex buffers",
              "surfaces": len(rows), "changed_angle_codes": 4, "records": rows}
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"passed": True, "surfaces": 3, "changed_angle_codes": 4}))
if __name__ == "__main__":
    main()
