# Independent preservation check: prepared feedback schema 1 -> 2

This review compares all 42 prepared light resources (14 families x LOD0/1/2). It is a read-only resource load and file-hash comparison. It performs no asset import, no geometry bake, and no product mutation.

## Observed result

- The actual Godot 4.6.3 loader emitted **2362 checks, 42 resources, 0 failures** and its explicit PASS marker.
- The separate Python binding pass completed with exit 0, **535 checks and no failures**.
- All 42 original resources and their manifest are byte-bound to the published native commit **72cd124f37d7bca04bcb4d772718176cf0baacc2**, tree **434d36f03d19c57b299b0b5e7db3241fc5977bf2**.
- The final manifest is Git blob **85fd6fb16516bdc50f2b374249db72f977c23d95**, SHA256 **9219a5892eb6b5c4e41efe42dff4284de245319616ad318bf5d77f3bc86b30c0**.
- The actual loader version is 4.6.3.stable.official.7d41c59c4, full revision **7d41c59c457bd5a245092b4e7eb2d833e3b3f8c3**. This is the same version recorded by both bake manifests.
- The loader shell exit code was not independently retained by the original invocation. Its original log, complete report, and explicit PASS marker are retained. No missing exit code is fabricated.

## What was compared

The GDScript loads the original and new resources as distinct ArrayMesh objects with CACHE_MODE_IGNORE. It compares each actual RenderingServer surface dictionary field using exact Variant serialization, including all raw vertex, attribute and index buffers, format, counts, AABB and UV scale. It also compares decoded arrays, surface names, materials, mesh properties, blend-shape properties and shadow-mesh state.

The complete original geometry-fingerprint algorithm is independently reimplemented in the probe. Each of the 42 recomputed original and final fingerprints is identical and agrees with both stored metadata fingerprints. This does not merely compare two claimed metadata values.

Every resource metadata key must be byte-identical except these three declared changes:

1. feedback_schema: 1 -> 2.
2. feedback_body_reference: the new typed original packed-angle reference.
3. feedback_generator_sha256: the two modified generator/helper source hashes; the production builder hash remains unchanged.

Consequently the original complete body fingerprint, source fingerprint, source GLB hash map, body/source transforms, material map, mount arrays, skin offset and unmounted flags remain exactly identical across all 42 resources.

The Python check binds every original file to its actual 72cd Git blob, every loader-read file to its actual SHA256, and every new resource to the final manifest. It checks the real source GLBs against the unchanged manifest hashes. All 14 families retain the same three canonical output paths, triangle counts and mount counts. The only manifest changes are schema 2, the declared fixed body-binding contract, the modified helper/generator hashes and the resulting output file SHA256 values.

## Body binding reviewed separately

This preservation result accompanies the narrow body matcher reviewed in helper blob c6905e0ee458e3b5db65f6d8f09ba60e56b556a2 and generator blob a786b48aff550e22dee9b3e59ab611f3f888fd7f.

The new contract permits at most one uint16 count in the known packed TBN angle lane while retaining tangent handedness and rejecting the reserved code. The matcher restores only those reference angle bytes before checking the original complete raw fingerprint. All other bytes and header fields remain exact; unknown formats retain exact raw-fingerprint matching. This report does not replace the matcher regression suite or the actual CI comparisons.

## Files

- compare_feedback_resources.gd.txt: byte-identical archived source of the external loader. The text suffix prevents a project import from treating this evidence file as a new GDScript source.
- engine.log: unchanged actual loader output.
- resource-identity.json.gz: lossless gzip of the complete original JSON report, with gzip timestamp 0 for stable packaging.
- schema1-tree-entries.json: exact relevant entries from the non-truncated published 72cd recursive Git tree.
- bind_feedback_identity.py: the separate file, manifest and source binding checks.
- source-and-manifest-binding.json: actual binding-pass report, including every original and final file hash.
- This README: interpretation and scope.

The decompressed original report is 352423 bytes with SHA256 **3d05039c1e43c4077f15c9123dd43e9156f4bf3e04c080487ad5ca3254a9ad3a**. The raw engine log is 245 bytes with SHA256 **c4a519960579396f7b553db77f99b16caf63cf08a36f55ee5461b0e5454f6a51**.

## Reproduction

The repository archives the loader as `compare_feedback_resources.gd.txt`. Copy it to a `.gd` file under `RUNNER_TEMP` before execution, outside the project source tree. Run it with the verified engine and an already imported unchanged project. Its three user arguments are the original-resource directory, final-resource directory, and destination JSON path:

```bash
FEEDBACK_IDENTITY_DIRECTORY="${RUNNER_TEMP:?}/lumo-feedback-identity-review"
mkdir -p "$FEEDBACK_IDENTITY_DIRECTORY"
cp "$FIXTURE_PROJECT/docs/nextgen_refresh_20261129/evidence/feedback-schema2-identity/compare_feedback_resources.gd.txt" \
  "$FEEDBACK_IDENTITY_DIRECTORY/compare_feedback_resources.gd"
godot --headless --path "$FIXTURE_PROJECT" \
  --script "$FEEDBACK_IDENTITY_DIRECTORY/compare_feedback_resources.gd" -- \
  "$ORIGINAL_RESOURCE_DIRECTORY" \
  "$FIXTURE_PROJECT/assets/kart/production/meshy_feedback" \
  "$FEEDBACK_IDENTITY_DIRECTORY/resource-identity.json"
```

### Archive name and original execution evidence

Only the repository filename changes. The archived `compare_feedback_resources.gd.txt` and the executed `compare_feedback_resources.gd` have exactly the same 8667 bytes, Git blob **0791e8c202ff3aeeeabe0e199c4c9014d4896913** and SHA256 **cc11ecf4bc0c4019e33e181aff6b3f1ef0267db2aef59d5ed538596143110c2a**.

The original run used `/tmp/lumo-feedback-identity-review-20261129/compare_feedback_resources.gd`. The unchanged `bind_feedback_identity.py` intentionally retains that executed filename and the other exact paths of the completed run. The original binding report refers to the same source bytes by hash. Neither the script, log nor report is relabelled as a newly executed test.

For another environment, the loader copy above creates the executable filename under `RUNNER_TEMP`; reproducing the separate original Python binding pass requires explicitly adapting its directory constants to that environment. Do not run an editor import or regenerate either resource set as part of this comparison. No new engine run was performed for this archive-name correction.

## Scope

This proves preservation of the prepared light geometry and its mounting/source metadata across this schema upgrade. It does not assert new visual acceptance, Android acceptance, frame-rate performance or complete product acceptance. The remaining installation, cold-start, Cinema and fresh CI checks are separate.
