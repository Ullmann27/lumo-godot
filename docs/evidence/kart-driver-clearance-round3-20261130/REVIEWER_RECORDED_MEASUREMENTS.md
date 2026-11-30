# Preserved read-only component measurements

These three JSON files preserve the exact stdout of three small NumPy analysis commands actually executed with exit0 during the 2026-11-30 component review, before the subsequent runtime loss. Their outputs survived in the tool session and are saved here unchanged. This checkpoint does not claim a repeat execution after that loss. The original inline analysis program was not separately preserved as a script; these records are diagnostic measurements rather than a standalone reproducible acceptance test.

## Inputs and scope

- Product parameter/source baseline: `ca9fbef59cbb78fd245a9044cca7bc1f84954f7e`; the relevant cockpit, adapter and R03 source files were identical to e38f94d.
- Original Kupferpfeil mesh SHA256: `87cc667ba9049fc58132876f34762d793447d8e2b2864ce45cfafb8365ec92ee`.
- Exact original 27-sample render-array capture JSON SHA256: `955fbe1687a05b5e091f7355bf39ab1829acfbfa68364b29226a459fa4dc1aa7`.
- Original R03 operand JSON SHA256: `1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00`.
- Analysis sampled the nine LOD0 poses with all34,320 original skin triangles. All nine original skin hashes matched the R03 input hashes.
- Raw GLB accessor positions were decoded and transformed into the captured vehicle coordinates. Connected original components were classified within their original material. Seven-decimal position grouping was used only for this diagnostic component labelling, not as a changed collision tolerance.

`reviewer-operand-vertices.json` compares original R03 hull membership against a union of45 original-margin per-pose anatomical groups. `reviewer-anatomical-vertices.json` further separates57 dominant-bone groups over nine poses (513 diagnostic hulls), retaining every triangle and all original reserves. It also records actual tail-group bounds before clearance margins. `reviewer-axis-separation.json` computes sufficient single-axis whole-component separations from the original reserve hulls using supporting planes.

## Interpretation limits

Vertex counts measure membership in diagnostic authoring operands; they are not surface-area loss, penetration depths, physical contacts, BVH results or an approved mesh transformation. The reported axis translations are conservative sufficient supporting-plane separations, not minimum required physical moves. `largest_covered_vertex_plane_violation_m=0.0` means that no positive violation was observed by that accumulator; it is not a measured zero clearance margin. Bone names in the dominant-group list do not prove the absence of other skeleton joints.

The padded back remains271/312 vertices inside the finer bone/pose hull union, and the cushion120/323. Splitting pose aggregation alone therefore does not establish a visually acceptable repaired seat. These data support a new component-shaped design review; they do not approve the visibly rejected V2 cutout.

The source-level seat adapter also remains a separate open issue: `scripts/games/kart_production_lumo_seat.gd` conditionally invokes `_fit_seat_surface` behind an `is_r02()` method check, while the examined production vehicle has no such method. That fitting routine compares selected `Pelvis`-weighted skin points with a `SeatAnchor` height, not actual cushion triangles. Enabling the conditional would not itself prove visible seat contact; the actual joint identity and the real cushion/skin geometry must be verified before any connection.

No authored geometry, driver, runtime gate, clearance threshold, product registration or production resource was changed by these analysis commands or this evidence checkpoint.
