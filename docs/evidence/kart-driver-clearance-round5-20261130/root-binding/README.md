# Actual celebration Root movement and the seat-contact conflict

This is a read-only diagnosis of native commit `9616e292c468cea6022351d0eae527248b30d3bf` and previously recorded original skins. No model, threshold, original animation resource or production geometry is changed by this evidence checkpoint.

## What the current code and actual original GLB show

The kart adapter selects the existing standalone `celebrate` clip. It restores the seated leg **rotations**, while the clip's Root translation remains active. The subsequent seat adapter corrects the feet to the fixed pedal targets; it does not restore the seated Root position. The old seat-height routine is also gated behind a missing `is_r02()` method and selects Pelvis weights that the original model does not provide at its threshold. These are separate issues.

The actual unchanged facial GLB was read directly, without Blender or Godot. Its SHA256 is `e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524`. At the recorded capture time **0.6 seconds**, the real LINEAR Root channel moves upward **26.903805266 mm in model space**, or **30.939376056 mm** after the existing uniform actor scale of 1.15. The actual Pelvis translation, Root rotation and Root scale channels are constant. The lower hierarchy inherits Root's movement; the phrase “pelvis animation” in the older source comment is not evidence of a changing local Pelvis channel.

The generator's analytic formula evaluated naively at 0.6 s gives a different number (35.128364 mm after scaling). Its source keys begin at frame 1 and are exported/sampled. That formula is retained in the prior analysis as a declared source calculation, and is superseded for the actual displacement by the directly decoded original GLB keys. No matching numeric result was invented.

## Actual previously captured skin measurements

The complete retained contact JSON was decoded and verified against its original uncompressed SHA256. Matching source vertex IDs gives 352 paired low Root/Thigh samples:

| Dominant bone | Paired vertices | Upward displacement |
| --- | ---: | --- |
| Root | 26 | 28.336–28.915 mm |
| Thigh.L | 214 | 13.462–30.048 mm |
| Thigh.R | 112 | 13.330–29.584 mm |

These are actual weighted skin positions. The foot IK and skin weights remain active, so these values are not equated to the pure Root-channel displacement.

## A concrete static-contact contradiction

For each paired original seated skin vertex, the analysis constructs its offset polytope using all 26 original R03 directions and the original group's margins. Both ends of the desired vertical contact band below the celebration point are tested. Because the polytope is convex, containment of both endpoints contains the entire band. Because that source vertex belongs to the original measured group, its offset polytope is contained in the original support-offset hull.

All 26 Root pairs conflict under the original 25 mm side / 8 mm downward reserve and the existing 8 mm target / 12 mm error limit. The complete 8–20 mm contact interval lies inside the original seated point's protected space.

The four currently measured v6 supporting points (6629, 6635, 13293, 13295) also conflict, even using the original smaller leg margins of 20 mm side / 6 mm downward. Their complete 6–20 mm contact intervals remain inside the original seated clearance space, with 2.865–4.266 mm inward plane slack. Simply raising these same static supports would violate the other pose.

This is a pointwise necessary-condition witness. It does **not** prove that every possible alternative contact point or all conceivable static seat geometry is impossible. It also does not declare the tentative anatomical sample selection to be an accepted seat-contact contract.

## Narrow next correction and remaining gates

A separate, not-yet-engine-validated adapter candidate is at `53efecd1f41f7ee4ee3e76d3e1332d5f23cffbc1`, branch `fix/lumo-kart-seated-root-binding-20261130`. It caches the Root position from the real initial kart-seated sample and restores only that translation in the kart adapter, before the existing limb IK. It preserves the original standalone actor/GLB/clip, Root rotation and scale, upper-body gesture, mechanical targets and all geometry thresholds.

The actual-model regression and original channel fixture are prepared, but at this checkpoint **no Godot RED/GREEN execution is claimed**. The fixture covers the original standalone cheer, 30/60/120 Hz, moving/parked celebration, menus, reduced motion, pause and direct visual updates. Any later pose-specific geometry work must bind fresh captures after a confirmed adapter correction. Old rejected models, old captures and old numerical limits remain preserved; no historical result is reclassified as a new pass.

The unchanged full body/seat/tail BVH, material/LOD provenance, visual model review, all 24 designs and independent provider gates remain required.

## Reproduction and execution scope

`analyse_recorded_seat_contact.mjs` contains the actual pure analysis function. That function was executed again in the orchestration JavaScript environment and reproduced the original paired statistics and 26/111/63 pointwise witness counts exactly. Its Node filesystem wrapper was not executed at this checkpoint. It consumes the retained sibling `cushion-v6/contact-distances-v6.json.gz` and the original R03 specification; both raw hashes are checked.

`inspect_original_root_channels.py` was actually executed with exit 0, reading only the fixed original GLB and prior capture metadata. The complete original channel arrays and the exact interpolation calculation are preserved. It ran no engine, changed no model and does not constitute a game test. `sources.json` binds the six actual current source files to their Git blob and SHA256 hashes.
