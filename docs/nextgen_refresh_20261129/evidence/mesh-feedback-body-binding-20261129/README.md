# Meshy feedback: bounded body integrity after fresh import

## Implemented change

The prepared light loader keeps the original complete body SHA256 as its target. Schema 2 adds a reference stream containing the exact original uint16 TBN-angle codes. Only the measured single-surface format `34896613399` may use the bounded path: each code may differ by at most one integer step, its handedness bit must agree, code 32767 is rejected, and no circular wrap is permitted. Replacing only that angle lane with the stored reference must reproduce the original complete raw-surface digest.

Positions, TBN axes, UVs, indices, skin data, primitive, counts, AABB, UV scale and format therefore remain exact. Unknown, uncompressed, 2D or multi-surface layouts receive only the existing exact raw comparison. Source and prepared-geometry fingerprints remain strict. The bounded result is cached per immutable prepared/body pair during construction; driving updates perform none of this work.

The offline generator emits the typed reference and schema-2 provenance. All 42 prepared resources and their manifest were regenerated together. The geometry preparation code beginning at `bake_family` is byte-identical to the prior helper. Production vehicle code, original GLBs, derived LOD GLBs, import profiles, material ownership, triangle limits, source paths, existing PASS markers and `runtime_contract.json` fields are unchanged.

## Measured failure

The published 72cd CI artifacts rejected complete prepared families solely because their exact body fingerprints differed. All other recorded criteria passed. Four fresh local imports isolate two headless renderer settings and two importer-thread settings using the same three Comet GLBs and import profiles. All four reproduce the original expected hashes and leave their sources unchanged.

The direct comparison with the original PR artifact identifies:

| Body | LOD0 | LOD1 | LOD2 |
| --- | ---: | ---: | ---: |
| Comet: changed angle codes | 5 | 4 | 2 |
| Glider: changed angle codes | 3 | 1 | 1 |

Every changed code differs by exactly one uint16 step. Position lanes, TBN-axis lanes, UV/index buffers, AABBs, geometry and faces remain exact. For Comet, the largest measured normal direction difference is 0.00545186 degrees and tangent difference is 0.00548370 degrees; the largest component difference is 0.0000798106194. These measurements justify the narrow encoded-angle allowance, rather than a broad normal-vector epsilon.

The local host reports AMD EPYC 9V45. The original PR artifact reports AMD EPYC 9V74, while the independent push records report Intel Xeon 6975P-C with the same CI body hashes. A particular CPU vendor or library defect is not established. Source reading at the currently resolved Godot tag supplied a layout hypothesis; the measured official binary remains pinned by SHA256 and version. No engine replacement or unproven source-revision attribution was made.

## Actual verification

- Four fresh isolated import cells completed, with no source mutations and identical body buffers between cells.
- The six original CI bodies preserve the historical exact-hash failures and pass the new matcher using the actual final stored schema-2 references.
- The 41 targeted contract cases pass, including angle changes of two steps, position/UV/index/axis changes, manipulated references, reserved/handedness boundaries, 0-to-65535 wraparound, different formats and cache integrity.
- The final Meshy regression completed with **3,046 checks, zero failures and no engine errors**. All 42 mounted outputs and the 11 pre-existing complete-family fallback cases remain checked.
- The targeted fixture imported successfully with 283 source files unchanged. Its final audit contains exactly the 46 intended changed files and no unrelated changes.
- Independent review separately performed 2,362 resource-identity checks and 535 source/manifest bindings. All 42 light buffers, decoded arrays, geometry hashes, mounts, transforms and source metadata remain identical. Its corrected handoff is `dfb5f57fda38312f179b9b9510c8406c7e100cb4`.
- The matrix workflow snippet parses as YAML and Bash; its Python runner compiles. Nine real subprocess/log fixtures confirm that exit-zero engine errors, explicit failures, nonzero exits and timeouts fail the runner. Seven additional report-gate cases require the real schema-2 binding: raw-hash false plus bounded true passes, while raw-hash true plus bounded false fails.

The complete native CI and later packaged APK/PCK acceptance remain required on the integrated commit. These local observations do not claim Android rendering or frame-rate performance.

## Size and construction cost

The 42 resources grow from 496,453 bytes to 1,629,266 bytes, a 1,132,813-byte increase for the explicit angle references.

Separate fresh engine processes measured every design before and after the change on the same local engine and CPU. The new feedback loader takes 6.051–13.987 ms per three-LOD vehicle; all 42 outputs across 14 processes total 113.201 ms. The legacy loader totals 53.055 ms. Repeated construction uses the cache and reaches at most 0.066 ms for feedback. Full new vehicle construction ranges from 100.793 to 193.870 ms. Both modes retain isolated brake material states.

“Cold” describes the in-process resource cache; the operating-system disk cache was not flushed. Legacy resources were preserved under a temporary directory and new resources loaded from the project. Timing results should be read with that scope, not as a controlled device benchmark. All original records and individual process output are preserved.

## Evidence and reproduction

The original checked PR artifact is run `46312257788`, artifact `15330711886`, 16,639,070 bytes, SHA256 `862a97daef7a761e296d85d13ee51fd83f1be8f3943d986c9b94e7a96634413c`. The additional archive retains its 32 original Comet/Glider report, raw-buffer and decoded-array files byte for byte; it is a new ZIP container, not a regenerated engine result. Its manifest lists every file hash.

`local-matrix-original.log` and the `matrix/` reports belong to the actual original 72cd experiment. The historical runner and probe are preserved as `run_meshy_fresh_import_matrix_72cd.py.txt` and `probe_meshy_fresh_import_72cd.gd.txt`. The active runner pins the final schema-2 helper/resources together with the same unchanged geometry/import files. Its input audit verifies all eleven final object IDs. The next native CI executes that final pinned matrix; a second local four-cell execution is not claimed.

Copy all `.gd.txt` probes into RUNNER_TEMP before running Godot. Do not rename them to `.gd` inside the repository: that would introduce import-generated UID sidecars into the source tree. The timing probe requires `legacy_feedback_helper.gd.txt` copied beside it as `legacy_feedback_helper.gd`. The raw CI comparator and six-body probe use the preserved artifact inputs.

The first timing-tool parser failure is retained separately and is not counted as a successful test. The final timing source and all successful process records are bound by their hashes. Source code, exact measurements and original logs are included; no lost engine logs were recreated.

## Integration

Use the supplied `fresh_import_ci_step.yml` after the existing production import step. The active probe and Python runner require all three real schema-2 body bindings and prepared-geometry fingerprints to pass; historical raw-body hash equality is never a positive gate. Keep all existing runtime, shader and engine-error gates. Add the two active matrix source paths to both push and pull-request path filters. The existing fingerprint diagnostic is updated separately to emit `body_binding_matches` and a small reference summary, while retaining the explicitly historical raw-body comparison. No angle arrays are printed into CI JSON.

The matrix is intentionally source-pinned. Future deliberate changes to its helper/resources require an explicit input update or retirement of this historical diagnostic, not a silent relaxation of the import contract.
