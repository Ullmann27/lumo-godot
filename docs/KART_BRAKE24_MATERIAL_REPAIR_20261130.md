# Brake material ownership across all 24 production designs

## Repair and measured result

The source-bound Nala repair recovered from GitLab establishes a dark red lens
(`520c0c`) and red emission (`ff0804`) on the vehicle-owned brake material. The
production energy curve remains `0.35 + brake * 2.25`. Its initial product port
applied the palette inside the prepared Meshy feedback installation path. That
path covers fourteen designs; ten authored-only vehicle bodies never enter it.

This change assigns the same palette when `_apply_appearance()` creates the
private `RearBrakeLens` material. Both production families and all three manual
LODs use that owner. Imported materials, geometry, seat/mechanical transforms,
neon colours and the braking curve remain unchanged.

A real engine regression now builds two instances of every production design,
with stock appearance and custom neon. It checks the active visible light
carriers, exact original material names, private brake ownership, shared state
across LODs, custom neon binding, unchanged shared source materials, the brake
curve at 0/0.5/1/release, and isolation between two identical vehicles. The
expected material inventory comes from the actual imported authored source;
neon geometry is not invented for designs whose original source has none.

The regression reproduced **60 failures before the change**: ten authored-only
designs × three LODs × two appearances. Every failure was the missing brake
palette. With the centralized assignment it passes **2,479 assertions across
24 designs, three LODs and two appearances**, with no engine errors.

| Check | Result |
| --- | --- |
| New 24-design regression, before repair | Expected FAIL; 60 palette errors |
| New 24-design regression, after repair | PASS; 2,479 assertions |
| Existing production vehicle regression | PASS; 581 assertions |
| Combined Meshy asset and negative-contract regression | PASS; 3,201 checks |
| Existing cinema material regression | PASS |
| Raster-source and binary-provenance Python contracts | PASS; 12 tests |

The actual runs used Godot `4.6.3.stable.official.7d41c59c4` on Linux in
headless mode after the integration task completed a fresh import. The logs,
per-design results, exact input hashes and the expected failure are retained in
[`evidence/kart-brake24-material-20261130/`](evidence/kart-brake24-material-20261130/).

## Source and resource bindings

The candidate also includes the retained #234 material lifetime ownership
change. Consequently its production source hash differs from both Native-76
and the recovered fourteen-design candidate. The 42 prepared feedback resources
and their manifest must bind the exact integrated source.

| Source | SHA-256 of `kart_production_vehicle.gd` |
| --- | --- |
| Native-76 | `ea6d24d8875c354facdebb8898c836834a43cc79b882ca2edb9c618faa49d4d7` |
| Recovered fourteen-design candidate, f237d298 | `4c11b020c41e7e9408f9af4f475f2420202e3ec6b977a11946e4ca4e00b1279b` |
| Combined pre-repair source used by the expected failure | `ea57e6099ec32cfe2b58b027ab7654e392119baa0974ef5aef6a812105bde711` |
| Integrated 24-design candidate | `f1b37b83c5d9b028880d65344b98505f89fd33dccf7277b676b145d330ecf61a` |

For each prepared resource an independent decompressed comparison against both
Native-76 and f237d298 confirms that only the typed, fixed-width, 64-byte runtime
digest changed. All other decompressed bytes remain exact, including mesh
arrays, bindings, mounts, frames and resource identifiers. Only the one or two
compression blocks containing that digest were recompressed. These files have
changed byte hashes and are explicitly reported as changed resources.

The manifest updates one generator-source digest and 42 resource hashes. The
fresh-import matrix updates only the three Comet resource blob pins. The
offline provenance refresh tool pins the reviewed new runtime digest, preserving
its existing strict Native-76 input checks. The full field-level report is
[`provenance-refresh.json`](evidence/kart-brake24-material-20261130/provenance-refresh.json).

## Repeatable gate and limits

After a normal project import, run:

```sh
godot --headless --single-threaded-scene --path . \
  --script res://scripts/tests/kart_fleet_feedback_regression.gd \
  -- --output-dir=/absolute/proof-directory
```

Require exit code zero, absence of engine errors, the
`[FleetFeedback] PASS designs=24 lods=3 variants=2 assertions=` marker, and a
passing `fleet-feedback-runtime.json` report. This probe adds coverage to the
existing gates; it does not replace them.

These results establish runtime material ownership and active visible carrier
nodes. They do not establish all-design pixel visibility, human image approval,
driver clearance, driving/audio behaviour, Android integration, frame rate,
complete native acceptance or successful fresh builds on both providers. Those
remain separate required checks on the final identical source tree. No PCK or
release approval is issued by this repair report.
