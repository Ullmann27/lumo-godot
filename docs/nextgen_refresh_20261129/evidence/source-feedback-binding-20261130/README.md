# Ordered authored-source binding, 2026-11-30

## Observed failure and scope

This change fixes the actual source-binding rejection observed on native commit
`67ba1b0e516bb685dbbb84350f180715a0213077`, tree
`c024d3dda9eaa544533066826fdef3d4319f159e`.

GitLab diagnostic pipeline **3130277667**, job **18473672523**, successfully
collected evidence. That diagnostic success was not a fleet QA pass.
Boru Rally, Noa Tide and Turbo failed only the complete imported authored-source
fingerprint. All twelve body bindings for those three designs and the Comet
control passed. The original complete trace and four records are preserved in
`original-source-witnesses.zip`.

A fresh import using the exact pinned Godot 4.6.3 binary reproduced the original
stored source fingerprints. Comparing that capture with the independently logged
CI hashes isolated these changes:

| Design | Surface | Vertex | Original uint16 | CI uint16 |
| --- | ---: | ---: | ---: | ---: |
| Boru Rally | 2 | 2405 | 45950 | 45949 |
| Noa Tide | 5 | 285 | 56092 | 56091 |
| Turbo | 0 | 344 | 62659 | 62658 |
| Turbo | 0 | 800 | 62659 | 62658 |

These are four TBN-angle codes in format `34896613399`. The entire CI raw-buffer
SHA256s, complete source fingerprints and all decoded array hashes were reproduced
by changing only those codes in copies of the recorded local buffers. These copies
are explicitly hash-verified reconstructions, not downloaded CI artifact bytes.
The two observed uncompressed surfaces in format `34359742487` were unchanged.

The evidence establishes a machine-to-machine import quantization difference.
It does not establish a CPU-vendor, renderer, threading or libm defect.

## Product contract

The new `ordered_surface_tbn_angle_u16_v1` source reference records every authored
surface in order. For the already known compressed triangle format, it keeps the
original angle codes. A current code may differ by at most one uint16 step,
must keep the same handedness band, and must not use reserved code 32767.
There is no circular wraparound.

Only those bounded codes are replaced in a temporary copy before hashing.
The reconstructed **complete original source hash must match**. Position bytes,
TBN axes, UVs, indices, skin bytes, surface order/count and all previously hashed
header fields retain their exact binding. Unknown and uncompressed surfaces pass
unchanged into that same full hash. Invalid metadata fails closed.

The exact raw fingerprint function, every existing body helper/constant and the
complete geometry preparation code are byte-identical to the previous version.
Cached source checks run once per immutable prepared/source pair, never per frame.
There is no stored-hash whitelist.

Feedback schema 3 adds only `feedback_source_reference`. The 42 existing resources
were refreshed without regenerating geometry. The only allowed metadata changes
are `feedback_schema`, `feedback_source_reference` and
`feedback_generator_sha256`. Original source hashes, body hashes/references,
prepared geometry hashes, mounting plans, both frames, material names and GLB
source bindings are unchanged. The manifest explicitly records this metadata-only
refresh and the old manifest hash.

The native fingerprint diagnostic retains historical raw source/hash fields and
adds `source_binding_matches`. The separate GitLab diagnostic delta uses that
actual contract when reporting the first rejection. Neither prints full angle
reference streams.

The existing four-cell body import runner changes only the four exact pins for
the refreshed helper and three Comet resources, plus schema labels. All seven
geometry/import/UID pins, engine hash, error detection and acceptance functions
remain unchanged.

## Actual verification

- **53 source-contract checks, zero failures**: positive one-step cases; two-step,
  handedness, sentinel and wraparound rejection; concurrent position, axis, UV,
  index, bounds and unknown-format corruption; malformed/missing references;
  surface add/remove/reordering; forged references; raw-cache isolation.
  The two functions are byte-identical to the block added to the production
  regression script.
- **3,771 metadata/identity checks, all 42 resources, zero failures**:
  exact raw surface fields, decoded arrays, geometry hashes, existing metadata,
  old source fingerprints, body references and manifest input/output hashes.
- **32,138 CI-witness checks, zero failures**: all four complete actual CI records,
  twelve refreshed references, complete CI raw source hashes and decoded channels.
  The previous exact source test reproduces RED for Boru/Noa/Turbo and GREEN for
  Comet; the new bounded source contract is GREEN for all twelve references.
- All **28 authored GLB/import files** remain byte-identical after the fresh import
  and targeted runs.
- The changed diagnostic block ran with the actual Comet source and refreshed
  resource, returning the eight-surface summary and a positive bounded match.
- Matrix pin verification: four exact new object pins, seven unchanged pins,
  one positive and fifteen negative report fixtures; Python parsing/import succeeds.
- The independent review checks code, original tree bindings, all 42 file hashes
  and the actual identity/witness reports. No additional engine run is claimed.

The 42 compressed resources grow from 1,629,266 to 2,081,922 bytes, an increase of
452,656 bytes. The recorded local pass loaded all 42 refreshed files in 7,939 µs,
checked all source pairs for the first time in 47,559 µs, and reused those cached
checks in 52 µs. These are narrow local measurements, not Android frame-time or
complete vehicle-startup measurements.

## Evidence and reproduction

`metadata-refresh-report.json`, `actual-ci-source-contract.json` and their original
logs contain the measured results. `source-integrity.json` holds every authored
input hash. `downloaded-inputs.json` binds inputs to the immutable native commit.
`original-source-witnesses.zip` contains the original trace/records, original
capture buffers and original comparison records, plus the old helper and capture
scripts. The archive contains no generated fleet screenshots.

Archived GDScript uses the `.gd.txt` suffix so the documentation does not generate
new Godot UID/import files in the product checkout. Copy a script into a temporary
probe project before executing it. Use only the verified engine binary SHA256
`f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`;
its actual version is `4.6.3.stable.official.7d41c59c4`.

For the source tests, a small project needs the exact authored GLBs/import profiles,
the current helper as `candidate_feedback.gd`, and the original helper as
`kart_meshy_feedback.gd`. The source-contract script uses the imported Comet LOD0.
The CI-witness script takes four user arguments: extracted `captured` directory,
extracted `original-ci` directory, output JSON path and the new resource root.
The metadata refresher takes the original resource root, new source/resource root
and report directory. It intentionally requires an imported source that
reproduces the old complete stored hash; it never changes that original hash.

The bounded witness search is reproducible with:

```sh
python3 search_ci_angle_witnesses.py --captured captured --ci-records original-ci --output repeated-search.json
```

The existing native Meshy regression retains its PASS marker and all previous
checks, and adds the source-contract block. Production/Fleet/PCK test paths,
PASS markers and runtime_contract.json fields are unchanged. No authored GLB,
original import profile, LOD geometry, material, export preset or notice changed.

## Remaining acceptance

The complete native runtime, Production, Fleet, Cinema and rendered fleet gates
must run on the final fixed commit. This local evidence does not claim a new
full-project, APK, Android-device or 288-frame rendered fleet pass. GitLab transfer
completion is a separate repository/import outcome.

Rejected development attempts remain in `rejected-development-attempts.zip`:
an initial diagnostic hashed an empty buffer, a negative fixture tried inserting
a String into a typed Dictionary array, and an initial refresher compared a parsed
JSON map's insertion order against a stored map. They were rejected, corrected,
and not counted as successful runs. The last attempt wrote zero refreshed files;
final provenance compares exact keys and values, while old/new resource metadata
still receives the byte-level comparison.
