# Actual packed rival-motor RED / GREEN / negative reproduction

All three serial engine runs used the unchanged **479,104,212-byte** PCK from native commit `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`, tree `878d95dc966481adec9500482b057a6ba2e3e234`. Its SHA256 before each admitted run and after all runs was **a155e1b96061db709e8ec14d89d1129b23244b7084675eb3e881e311ffed52d4**. The native checkout remained clean.

The exact subsequently published test correction is [ba6fd0dc9ab1e70015a8d240246ebee80f4caf2e](https://github.com/Ullmann27/lumo-godot/commit/ba6fd0dc9ab1e70015a8d240246ebee80f4caf2e). Its tested script SHA256 is `44e5029e52ea0382ce7586ba4dc5c69c5270387412188bd38dbce3235e4a36f3`. **That later source commit was not exported during this reproduction.**

## Actual executions

| Case | Engine exit | Seconds | Left RMS | Right RMS | Interpretation |
| --- | ---: | ---: | ---: | ---: | --- |
| Original behavior plus read-only state metrics | 1 | 16.661 | 0.000530265 | 0.001146082 | Original stereo assertion fails |
| Exact corrected external probe | 0 | 15.032 | 0.004309474 | 0.003762943 | All original assertions and new state checks pass |
| Only the settle-loop STEP replaced with 0.0 | 1 | 15.074 | 0.000530733 | 0.000757104 | Complete-fade gates fail on both sides; original stereo assertion also fails |

Every case produced the complete native mixer measurement set and a WAV. No case timed out or reported resource leaks. Before each admitted run, MemAvailable exceeded 4.08 GB. The observed child maximum RSS values were 1,824,228 / 1,826,520 / 1,828,680 KiB. The exact executable SHA is recorded; the actual log identifies Godot 4.6.3.stable.official.7d41c59c4. All runs used fresh empty cwd/profile, Dummy audio, 60 FPS pacing and a 120 s timeout.

An earlier resource preflight had only 1,415,540,736 bytes available against the required 2,147,483,648 bytes. It executed no engine. Its original unsuccessful result is retained under `attempt0-blocked-red`; it was not overwritten or counted as a test run.

## Observed mechanism

The original-behavior instrumentation records left fade 0.233333/load 0.075 and right fade 0.466667/load 0.15. Within each PCM capture, those controller values, RPM, gains and gearbox state remain unchanged while actual playback positions advance. This distinguishes a frozen controller startup from stopped native audio playback.

The corrected probe gives both positions the same positive simulation-time startup. Both snapshots reach fade 1, load 0.624, body gain −27.287874 dB and induction gain −28.872417 dB. Their entire 14-field controller snapshots match. The real PCM amplitudes need not be identical because recorded waveform phases continue naturally; both pass the unchanged RMS threshold and original directional panning test.

The negative variant changes exactly one argument inside `_settle_rival`: STEP to 0.0. It keeps both sides at fade 0.233333/load 0.075 and is rejected by both explicit startup checks. No runtime gain, fade rate, sample, mixer configuration, original RMS threshold, panning threshold or headroom threshold was changed.

The existing `kart_sample_motor_regression.gd` already asserts zero and negative step invariance. The corrected original stereo probe uses the same controller-state fields plus startup/clutch fields and also verifies the fresh-rival and PCM zero-step observations.

## Preserved originals

- `red`, `green`, `negative`: original result JSON, original full log, generated profile outputs and losslessly compressed original WAV.
- `initial-original`: the root operator's preceding unchanged-probe failure, with its exact log, result and original WAV.
- `probes`: original unchanged test, read-only instrumented test, exact corrected test and single-argument negative variant.
- `runner.py`, `preparation.json`: actual runner and source/PCK/engine bindings.
- `evidence-map.json`: exact mapping from original artifact paths to preserved paths, plus compressed and original WAV byte counts and hashes.
- `summary.json`: machine-readable comparison and explicit source-commit distinction.

WAV compression uses gzip without a timestamp; decompression was compared byte-for-byte with each original before publication. The three engine-profile log files are exact byte duplicates of their case's main log and are preserved once with that mapping recorded.

In raw runner records, `source_or_gain_modified:false` refers to the immutable packed product/runtime. The external probe does vary, and its exact SHA and command are recorded for every case. `original_product_probe_passed` records that case's complete regression PASS marker and exit; it does not relabel the unchanged original probe as passing.

This evidence establishes a regression-harness correction against the unchanged packed runtime. It supplies no Android device acceptance, visual approval, new-source PCK export or complete GitHub/GitLab acceptance. All release acceptance remains false.
