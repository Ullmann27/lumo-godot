# Original Comet review: 13b59020

## Scope and identity

This review covers four **actual Godot 4.6.3 Compatibility-renderer PNGs** from
`13b590208a1e588b2ee6808625ea4d914d45761a`, run `46310958944`,
artifact `15329659668`. The images were transported without rerendering or
editing and verified against their complete original byte hashes. All are
1280 × 720. They are fixed review cameras, not racing-camera footage or a
device-performance measurement.

The original artifact is 61,034,531 bytes with SHA-256
`dc4e4c9013f7b8ee5645f0eda2cab287324bcff637ba69a62216dcc3268f720f`.
The read-only relay is run `46314784435`, selection commit
`360483ed708777bd520d7991bff7647a23c954d1`.

| Original member under driver-authoring/current_engine_views/ | SHA-256 | Bytes |
| --- | --- | ---: |
| comet_seated_lod0_cockpit.png | 7bb9f33b7f9f640a67463742940994d8e56bd75d95d42e02816c5d067ab1a79d | 526523 |
| comet_seated_lod0_rear.png | 2bbb47ed344d91f18a5c8cbd7ae5064da516d0a70486d64ea353126b9733cb5e | 243392 |
| comet_seated_lod1_side.png | 1bfc469739bab0af8c1272d4a0dc29327067be73faf2aee32c6dd571c325fc2e | 299180 |
| comet_seated_lod2_side.png | 96bef49e64b819ce05fd11712032b2bbaf08188883052ed9b7aa3c3f5eb7da24 | 300115 |

## Direct observations

The cockpit image shows a genuinely open upper driver volume and leg space.
The torso is visible; both hands meet the steering wheel; both lower legs and
the forward foot area are visible. The image permits inspection of the open
cockpit rather than hiding the body inside the previous broad bodywork.
Precise pelvis/seat and sole/pedal distances are not inferred from a single
perspective image.

The rear image shows a continuous orange-and-white tail volume behind the
driver. The spoiler overlaps the tail in image projection. This perspective
overlap is not treated as a measured intersection; the independent current
surface checks reported no such crossing. The white tail tip is still very
bright and lacks clearly visible surface shading across a substantial area.
The lighting/material contribution has not yet been isolated, so no specific
material cause is asserted.

The two side images preserve the same Comet body silhouette, wheel layout,
cockpit opening and seated driver/tail placement across LOD1 and LOD2.
They do not switch to a different vehicle family. LOD2 visibly simplifies
the front wheel arch and lower side body, with larger planar patches and
sharper contour transitions than LOD1. It therefore requires assessment at
its actual racing-camera switch distance; a fixed close review camera is
intentionally stricter than its intended far-distance use.

## What these observations do not release

These four images show the seated pose only. They do not complete visual
review of turning, drifting, acceleration, flight, landing, hit or celebration,
nor of all 24 vehicle designs, equipment variants or continuous animation.

The 13b current engine report has 27 samples with zero reported body/tail
surface crossings and passing actual seat/pedal support checks. Its closed
primary-hull gate nevertheless fails for all 27 samples after import.
Consequently the candidate remains **not accepted**. Closed-solid containment
is not promoted to a reliable all-volume clearance claim while this import
topology discrepancy remains open.

The corresponding actual selected-hull triangle counts are 38,450 / 9,976 /
5,676 for near / middle / far. The far level meets the explicit 6,000 hard
ceiling, but misses the preferred 5,000 target. These are hull counts, not
total vehicle or frame counts, and establish no Android or Fold7 performance.

A separate source-identical compression-only A/B import experiment is running
on `df1ba481b298169b84b33748a157dc068e1c6f28`; its results must be read before
any import-setting cause or fix is claimed.
