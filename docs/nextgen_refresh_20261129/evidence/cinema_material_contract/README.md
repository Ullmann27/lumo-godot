# Cinema material contract: exact-helper CI probe

## Status and source binding

**The new probe is not executed yet.** The executor became unavailable before the requested Godot check-only and RED/GREEN run. This package contains executable probe sources, a static review and an original CI log excerpt. It contains no invented new execution log or claimed new PASS.

The frozen patched test is Git blob `2d371de58b56eda589d9f3bce5dde7d8d11c505f`:
`scripts/tests/kart_cinema_kart_regression.gd`.

Its basis is blob `f63a2ebf9094925af36b9ee544ce198efa7fed64` on product commit `994ae4750cd2ddb051ee2399b744538df696b631`. The unchanged material adapter is blob `52ee560c3e88f6d2c1c2d4aabe0ced65b8455bfa`.

Static comparison confirmed:

- Removing only the new preload, inserted helper and replacement call reconstructs the complete old test byte for byte. The existing quality/resource-identity checks, fallback checks, workshop checks and remaining test branches are preserved.
- The helper distinguishes actual installed members of `production.meshy_lod_meshes`. Authored non-Meshy surfaces still require `StandardMaterial3D`.
- A Meshy shader must be the exact existing `MESHY_FINISH.PAINT_SHADER` resource. Source eligibility matches the existing adapter's `_supports_finish` conditions.
- Original atlas resource, albedo factor, UV scale/offset and roughness/metallic/specular values remain checked. Rich PBR source features and maps remain outside the albedo-only adapter.
- No product shader or production runtime code is changed by this package.

## Existing independently retrieved RED evidence

The actual new-product Darkride run [46309271146](https://github.com/Ullmann27/lumo-godot/actions/runs/46309271146/job/141491707899), job `141491707899`, failed the step **Check original asset buffers and actual material integration**.

The original job log contains, at 2026-11-29T21:00:11Z:

> SCRIPT ERROR: Assertion failed: Imported authored PBR remains active

Its exact backtrace identifies `kart_cinema_kart_regression.gd:27` in `_check_imported_finish`, called by `_run` at line 37. The runner then exited with failure. The accompanying short log file is a contiguous verbatim excerpt of that retrieved original log, with separate source metadata. It is not a newly run probe.

The old assertion does not distinguish the existing Meshy paint adapter from imported authored PBR. The new probe will reproduce this RED with the actual installed Comet shader and then exercise the frozen helper, rather than assume a new successful runtime result.

## Probe scope

The external GDScript instantiates the unchanged production builder with the real fleet entries and their stock looks. It does not instantiate the full KartDriver/world.

The positive case requires all 24 fleet entries, all 14 actual Meshy families and their 42 installed shell levels. It selects LOD 0/1/2 during each high/low/high quality profile, calls the exact copied helper on every imported surface and checks unchanged material and geometry resource identities. Missing feedback/shell installation is an explicit prerequisite failure.

Each negative case uses a separate real-engine process and actual imported Comet resources. Only in-memory cloned resources or instance overrides are changed:

1. Foreign shader.
2. Wrong original atlas.
3. Wrong original albedo factor.
4. Wrong UV scale.
5. Wrong UV offset.
6. Wrong roughness.
7. Wrong metallic value.
8. Wrong specular value.
9. A newly enabled rich source normal feature.
10. Missing installed-Meshy metadata.
11. Applying the Meshy shader to an actual authored non-Meshy surface.

The runner requires exactly the intended assertion and its exact generated source line. Parse failures, unrelated runtime errors, timeouts, missing completion, or silently accepted bad inputs fail the runner. The legacy RED additionally proves that assertions are active.

## Run after the real existing import

Keep the GDScript evidence as `.gd.txt`. The runner copies it to a temporary external `.gd` file and never invokes the editor or an import. The candidate test and copied helper are bound byte for byte before execution.

From the actual native checkout, with the verified Godot 4.6.3 executable available:

```sh
python3 docs/nextgen_refresh_20261129/evidence/cinema_material_contract/run_cinema_material_contract_probe.py \
  --godot "$(command -v godot)" \
  --project "$PWD" \
  --test-file "$PWD/scripts/tests/kart_cinema_kart_regression.gd" \
  --output "$RUNNER_TEMP/cinema-material-contract"
```

For an already imported minimal production fixture, pass that directory as `--project`; an already prepared parser fixture can be supplied separately with `--parser-project`. No fixture is built or modified by the runner. The default renderer is the actual project's default; any explicit rendering-method override is recorded.

The output directory must be new or empty. The runner records the actual engine executable hash/version, checkout identity when available, exact helper/probe hashes, commands and exit codes, raw original process output, family counts, exact expected rejection locations, and before/after source/import-buffer fingerprints.

**The negative logs intentionally contain expected assertion errors.** The runner's complete semantic result and exit status gate this probe. Do not treat a blanket grep over these intentional negative logs as the positive-run gate. The positive and parse logs independently require clean exits and no error markers.

Until this command completes successfully against the actual intended product/import snapshot, the package remains an unexecuted validation candidate. It does not establish Fleet-renderer, Android or full-world acceptance.

## Rebinding, 03.12.2026

Integration commit `45f9d4c8` added two assertions to the product-test helper
(vehicle-owned material, `_supports_finish` on the source); the test became blob
`a8644be8d9edc4b2d38aab25dbebf42874d3cbca`, while this runner still bound
`2d371de5…`. The runner now binds `a8644be8…`, the probe carries the identical
helper, registers its substituted finish as vehicle-owned, and expects
`rich_source_normal` at the `_supports_finish` assertion. The statements above
describe the earlier blob and remain as history. Local run on Godot 4.6.3:
legacy RED, positive on 24 vehicles, all 11 negative cases at their intended
assertion, sources unchanged.
