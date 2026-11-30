# Authored feedback-material contract and actual Medium raster diagnosis

The original GitLab Medium job `18474844259`, pipeline `3130509028`, rendered the
unchanged product commit `76d7f0ab8996728e294665ef2c9dc3f8b84c6bed` and tree
`71200bffce7a30b10d68324aa4ccd37858854e51`. All 120 base and 168 feedback captures
completed in **551.362242 seconds**, within the unchanged 600-second limit. The
original coverage/source gate also passed. The complete downloaded artifact has
291 PNGs, including the three empty-stage references.

The original raster verifier then rejected Glider because it required both
`RearBrakeLens` and `InsetCyanLens` on every design. The exact authored LOD0 meshes
of Glider, Iva Aurora and Blitz contain `RearBrakeLens` but no `InsetCyanLens`.
The production loader intentionally uses the feedback materials present on that
authored LOD0. The original verifier therefore falsely rejects 36 records across
these three families. The other eleven original families do contain the neon
material and must continue to provide its mounts.

The verifier now reads the LOD0 material slots from each original authored GLB,
after checking its exact byte count and SHA256 against the actual capture's
source record. The mounted material set must equal that source-derived set.
`RearBrakeLens` remains mandatory in every original, and missing, added, swapped
or unbound material/source data remains a failure. The existing CI command is
unchanged; `--source-root` is an optional argument for inspecting a downloaded
artifact against its exact extracted sources.

## Actual verification and remaining failure

- Six Python unit tests passed, including missing neon where the source has it,
  missing brakes, unexpected mounts, wrong source hash/size/path, unsafe IDs and
  invalid/ambiguous LOD0 material slots.
- The original verifier was rerun against the original capture and failed at
  `Missing brake or neon mount`, as the original CI job did.
- The corrected material contract passes all 14 exact original sources and all
  168 original feedback records.
- The complete existing projected-triangle pixel block and `read_image` function
  are byte-identical to the original verifier. No image, threshold, mask, source
  GLB, production material, feedback geometry or runtime code was changed.
- The corrected full verifier still **fails** at Nala Comet LOD0:
  `changed=747`, `brighter_red=3`, against the unchanged requirements of 16
  changed pixels and 8 brighter red pixels.
- A separate diagnostic measurement covers all 84 unchanged pairs. Exactly one
  of the 42 rear pairs fails. In Nala LOD0, 753 of the 760 masked pixels already
  have red values of at least 248 before braking. Mean RGB changes from
  `(254.812, 138.363, 139.493)` to `(254.909, 221.912, 218.082)`. The observed color
  change is predominantly in green and blue; the red channel is already nearly
  saturated in the off state.

**This evidence is not a complete raster QA pass.** The material-contract bug is
fixed, while the measured Nala off-state saturation remains open for a separately
reviewed production/render correction. No new renderer or CI pipeline was run
to produce these measurements. All 168 inputs were taken unmodified from the
hash-verified Medium artifact.

## Files and reproduction

`inputs.json` binds the original proof archive, capture report and fourteen raw
authored GLBs. `authored-material-contract.json` records the exact expected sets.
`all-feedback-pair-measurements.json` contains all 84 numerical comparisons and
their original PNG hashes. `medium-execution-summary.json` records actual step
durations and the separate 234-untracked-output source-integrity failure; those
paths exactly match the separately corrected import policy.

Run the unit tests with `python3 tools/art/test_verify_meshy_feedback_rasters.py`.
Run the corrected complete verifier with its existing `--proof-dir` and
`--source-sha` arguments, optionally adding `--source-root` for a separately
extracted exact source tree. The `measure_all_feedback_pairs.py` file is an
isolated diagnostic for this local downloaded fixture and explicitly reports
the remaining rear-gate failure; it never supplies a product QA pass.
