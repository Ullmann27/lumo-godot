# R5: continuous seat-surface authoring experiment

Status: **INACTIVE RESEARCH; NO MODEL, CONTACT OR FLEET ACCEPTANCE.**

Base production commit: `9616e292c468cea6022351d0eae527248b30d3bf`.
This checkpoint adds evidence only. It changes no production resource, runtime, original driver pose, mechanical control point, verifier or quality threshold. The separately accepted seven-reed LOD2 repair remains distinct. The visually rejected R3/V2 and R4 seat models remain rejected and preserved.

## Implemented form and measured result

The current `author_seat_surface.py` creates a closed, continuous, padded cushion with a lowered rear channel, rather than subtracting a hole through a seat. It authors each distance level separately (2496 / 1376 / 816 triangles) and retains the local support triangulation in all three levels. This is raw Float32 geometry in JSON, not an exported GLB.

The authoring calculation consumes all 34,320 original skin triangles in each of the nine pinned poses. It uses the original 25 mm body side reserve, 8 mm downward reserve, 55 mm tail reserve and an additional 0.1 mm rounding allowance. The full tail transition triangles remain included. Source triangles are clipped against the exact projected candidate face expanded by the original octagonal side-support projection. A disjoint projection separates surfaces laterally; an overlapping projection bounds the entire candidate face below the exact clipped minimum skin height.

Actual source data, script bytes, vertices, indices, normals, UVs, material labels, every measured contact sample and every experimental version are preserved. Twenty-six small analytic/topology fixtures passed with exit 0. These include original support offsets, triangle clipping, correct early exit after clipping, unchanged source coverage, Float32 topology after seven-decimal welding, edge winding and positive closed volume. This is not a run of the canonical Blender BVH.

The proposed low Root/Thigh anatomical sample selection is measured against actual authored seat triangles, rather than the old SeatAnchor height or an impossible Pelvis-weight threshold. It is still a proposal requiring independent anatomical review and runtime binding. It does not filter the complete collision mesh.

For the current v6 form, the ordinary seated pose has two measured nearby points on each side. The minimum vertical gap is 15.1785 mm; the independently computed minimum Euclidean triangle distance is 14.7513 mm. These fall within the existing 8 mm target plus 12 mm error band for those four points. They do not establish a satisfactory contact area or full seat acceptance.

The original celebration pose remains explicitly problematic: minimum vertical gap 37.9753 mm, minimum Euclidean distance 36.9153 mm, and no nearby point under the same band. Its recorded `driver_airborne` is false. The pose was not changed or silently excluded.

## Preserved iterations and limits

- v1/v2: coarse closed cushions; insufficient left/right contact.
- v3/v4: denser/adaptive cushions, but the experimental XZ expansion incorrectly reused the 8 mm downward distance. These versions do **not** satisfy the original 25 mm lateral authoring reserve and are superseded. Their raw results and code remain present.
- v5: correct 25/8/55 mm reserves; rectangular footprint bounds were overly conservative and produced nearby points only on the left.
- v6: same correct reserves, exact expanded triangular projection; nearby samples on both sides. The celebration gap remains.

No version has been activated. The current result has no GLB export, Godot import, full 27-pose canonical BVH, visual comparison, new backrest/hood repair, 24-design repair, double-provider QA or complete-game acceptance. The source inputs remain immutable. A complete ergonomic repair must preserve untouched original geometry and attributes, assemble and test each changed component, resolve the actual contact and back/tail geometry, and pass model review.

## Reproduction

Run the scripts outside a production checkout, with NumPy installed and a fresh output filename. The programs never activate a GLB. Gzip files contain complete original JSON bytes; decompress before use.

Original input archive at commit `4083bb8492bffca150d8fce1f66bbf36fdecb7b6`:

`docs/evidence/kart-driver-clearance-round3-20261130/evidence-v2/runtime-red-green.tar.xz`

Archive SHA256: `b42eaada8255a673e696ae772277c16a12551054f764b23b5052104c582a9075`.

Use its `original27-renderarrays/captures.json` and the nine corresponding `kupferpfeil_*_lod0_skin.bin` members. The capture SHA256 is `955fbe1687a05b5e091f7355bf39ab1829acfbfa68364b29226a459fa4dc1aa7`. Use `assets/kart/production/tail_passage/r03_driver_clearance.json` at the same commit, with SHA256 `1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00`; each skin hash is enforced against it.

```sh
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 python author_seat_surface.py --captures /absolute/original27-renderarrays --spec /absolute/r03_driver_clearance.json --output /fresh/cushion.json
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 python test_seat_surface_math.py --cushion /fresh/cushion.json --output /fresh/math.json
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 python measure_seat_triangle_contact.py --captures /absolute/original27-renderarrays --spec /absolute/r03_driver_clearance.json --cushion /fresh/cushion.json --output /fresh/contact.json
```

The v6 authoring JSON was actually produced and subsequently source-bound by the 26-check run. Its original launcher completion receipt is not available after context resumption, so no exact authoring-process duration or exit status is reconstructed. The analytic fixture run and Euclidean measurement run both have observed exit 0. Large JSON files are stored losslessly with deterministic gzip, not summarized in place of their raw contents.
