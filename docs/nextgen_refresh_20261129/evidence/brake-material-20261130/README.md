# Brake feedback material and source-bound raster contract

This delta starts from Native `76d7f0ab8996728e294665ef2c9dc3f8b84c6bed`, tree `71200bffce7a30b10d68324aa4ccd37858854e51`. The targeted Nala correction has passed a real isolated Godot4.6.3 render comparison and Root's six-image rear-view inspection. The complete updated fleet and APK have not yet been accepted.

## Product change

The kart-private `RearBrakeLens` feedback material now uses albedo `#520c0c` and emission `#ff0804`. The original off/on emission-energy curve `0.35 + brake * 2.25` is unchanged. The adjustment is made after the existing appearance application to the already-instanced feedback material. Original GLBs, baked source materials, feedback geometry, mount placement, driver pose, LOD selection and all UIDs remain unchanged.

The raster validator now derives its exact feedback-material set from the hash-verified authored LOD0 GLB for each design. All designs must retain their actual `RearBrakeLens`. `InsetCyanLens` is required wherever the original model has it; Glider, Iva Aurora and Blitz genuinely do not. No rear pixel threshold, triangle-mask construction, source-image hash check or original image reader was weakened.

## Actual targeted render evidence

GitLab pipeline3130720450 / job18475959723, harness3159f32b18d34bdcd0d54a2b79d20b8130005993, rendered the exact baseline and then the declared one-file overlay. Both processes used the original garage stage, camera, pose, geometry, driver, brake-state control, exact Godot binary and real OpenGL Compatibility rasterizer under Xvfb/Mesa. Each variant produced five base views, twelve feedback views and three backgrounds. Import/source gates and all targeted assertions passed.

The original rear gate requires at least16 changed pixels and8 pixels with red increased by at least8, inside actual projected brake triangles with the header excluded. The same gate is used below:

| LOD | Original changed / brighter-red | Candidate changed / brighter-red |
| --- | --- | --- |
| 0 | 747 /3 — fails | 722 /673 — passes |
| 1 | 737 /12 | 708 /666 — passes |
| 2 | 736 /13 | 706 /667 — passes |

For LOD0 the mean masked off/on RGB changes from baseline `(254.81,138.36,139.49)`→`(254.91,221.91,218.08)` to candidate `(218.47,24.05,18.53)`→`(254.93,48.05,26.56)`. This removes the saturated off-state and visible white washout while retaining bright red feedback. All three side pairs were also rendered and measured; their attachment appearance still needs the later full-fleet visual review.

Root actually inspected all six original Nala rear PNGs on2026-11-30 at06:04:52UTC. The separate `targeted-ci-root-visual-review.json` records that later event. The unchanged extraction report intentionally still retains its earlier `visual_review_completed:false` flag. No original event record was rewritten.

The full2,774,327-byte trace and six original PNGs stay in the CI artifact/trace rather than this source tree. `targeted-ci-source-bindings.json` gives exact authenticated retrieval endpoints and source hashes. `targeted-ci-extracted-proof.json` contains all six image hashes and both variants' measurements. The selected JSONL contains only explicitly selected original log lines with their original line numbers; it is an excerpt, not the complete trace. The actual extraction script is included unchanged.

## Prepared-resource provenance

All42 feedback resources and their manifest must name the final Runtime SHA. The narrow offline refresh changes only that typed64-byte String value in each compressed RSCC resource. The entire decompressed stream outside this range remains byteidentical. Only the one or two affected compression blocks are recompressed; every other compressed block is copied unchanged. This preserves all mesh arrays, materials, transforms, mounts, body/source references, fingerprints and UIDs. No geometry is rebaked or reserialized.

Actual output size is2,081,943 bytes versus2,081,922 (+21). The manifest remains24,653 bytes, with only its Runtime SHA and42 resulting file hashes replaced. The independent reviewer additionally parsed the property-name index and dictionary type/count to establish the changed value belongs specifically to `feedback_generator_sha256`. Exact original report, script and independent review are included.

## Verification and remaining gates

Six raster-material contract tests, eight targeted CI-adapter tests, and six provenance boundary/negative tests passed. The actual Nala CI run passed and the six rear images received the limited visual review described above. The local two-GLB import attempt had earlier been terminated withSIGKILL; its original log is preserved as a failure, and no local Godot retry was treated as a success.

The next required run must load these exact new resources and perform all original Meshy, Production and Fleet regressions, all288 vehicle captures, and all42 rear pixel gates plus42 side-pair checks. The workflow commands, budgets, renderer requirements, thresholds and protected branches are unchanged. The generated-import policy must bind the existing Production `.gd.uid` output to Runtime blob `6b145e63507ac6b44cc6e070eacc4bbe1a3218c3`; every other paired source blob stays exact. Full-fleet visual acceptance, final APK/PCK validation and actual Android/device performance remain pending.

Reproduction: `python3 tools/art/test_verify_meshy_feedback_rasters.py`; `python3 tools/art/test_refresh_meshy_feedback_provenance.py` (requires Python `zstandard`, actual preparation version0.25.0). The refresh tool requires the exact verified Native76 archive, final Runtime file, and a new output directory; it refuses other input hashes and does not modify a checkout. The original GitLab candidate harness remains permanently bound to the commit in the source-binding report.
