# Independent Glider thin-skin geometry diagnosis

This directory records measured prototype failures and a bounded local repair check. No entry accepts a release, a whole vehicle fleet, Android performance, or a 3,000-triangle LOD.

## Inputs and exact witnesses

The unchanged original is SHA256 `7bfd4d5358f84d9648dd920c3ff30bbdb2655814f91b67ce9f70fe5aff888000`. All distances below use its original GLB coordinates; its maximum axis extent is 0.9521490037441254. They are not asserted to be world metres.

The rejected 3,000-triangle candidate is `bfe0abe74401fef8c3c40158a21271906b26a650227175702046f5b5c3bbf26f`. Its vertices are all exact original positions. Nevertheless, the interiors of triangles 270/1865 and 1912/110 intersect. Exact rational plane cuts and strictly positive barycentric coordinates certify those intersections. The corresponding two original hit-face pairs are disjoint. The original positive outer-to-inner gaps of 0.0015291771498027185 and 0.0019149611213531426 become negative: -0.003220081664601304 and -0.0009157562239836547. This is a geometric skin-order failure, independent of texture baking.

## Same local probe, unchanged inputs and thresholds

The geometric camera rays reproduce the existing CPU-review framing without generating images. Every candidate receives the same 578 ray positions. Exactly 569 rays have an eligible original front-facing first hit followed by a back-facing hit with a positive thin-wall gap. Each surface-distance direction uses 512 deterministic area-weighted samples and actual point-to-triangle distances.

| Candidate | Triangles | New backface-first rays | Positive gaps below half original | Largest sampled candidate-to-source / source-to-candidate distance |
| --- | ---: | ---: | ---: | --- |
| Rejected original-UV 3k | 3000 | 164 | 56 | 0.007718256 / 0.007048362 |
| Pure spatial QEM 0.001 | 8986 | 4 | 4 | 0.001015480 / 0.001297871 |
| Pure spatial QEM 0.002 | 4758 | 6 | 8 | 0.003449325 / 0.002408486 |
| Strict original-chart stopping point | 6972 | 5 | 13 | 0.009289512 / 0.014833884 |
| One local lock correction, QEM 0.001 | 9054 | 0 | 3 | 0.001009229 / 0.001297871 |
| One local lock correction, QEM 0.002 | 4864 | 0 | 0 | 0.002327710 / 0.002408486 |

The local-lock 4864 specimen retains at least 0.5972475466202328 times the source signed gap on every eligible tested ray. The local-lock 9054 specimen retains only 0.03919246270317108 times the source gap at its narrowest tested location. Zero new reversals is a local regression result. It does not certify all viewing directions or the whole surface.

The half-gap count is an explicitly proposed conservative diagnostic, not a previously accepted product tolerance. Reported distance maxima are lower bounds on the continuous surface maximum; random/finite samples do not certify a Hausdorff bound. Unoriented nearest-surface distance may select the wrong skin, so it cannot replace signed-layer checks.

## Existing source intersections matter

The unchanged source itself contains proper intersections. The floating all-pairs scan, excluding shared-vertex pairs, finds 3389 such pairs in the source, 1990 in the rejected 3k, 2381 in spatial0.001 and 1980 in spatial0.002. Six representative source witnesses were additionally confirmed with exact rational arithmetic. A lower total intersection count therefore cannot establish a repair. The scan excludes coplanar overlaps, tangential contact and crossings between triangles sharing a geometric vertex; those limits are explicit in its report.

The spatial-prototype witness classifier distinguishes actual interior intersections from changed visibility between edge-adjacent triangles. It does not label every backface-first ray as an intersection of its first two hit faces.

## Proposed repair contract

1. Keep original GLB hashes and the supplied source manifest fixed. Every derivative, simplifier source, setting and optional texture must have its own recorded identity.
2. For a newly baked atlas, use geometry-only simplification; original UV costs are unnecessary. This does not relax geometry, topology, material isolation, texture provenance, or the triangle-budget contract.
3. Evaluate error on triangle interiors and both source-to-result directions. A vertex-only distance test is insufficient, as the rejected3k demonstrates. The meshoptimizer QEM number is not a certified geometric envelope.
4. Preserve positive separation and exterior/interior order on known sound source patches. The unchanged578-ray regression must have zero new backface-first hits and zero missing pairs. A proposed conservative local clearance budget is one quarter of the measured source gap per sheet, leaving at least half the original gap if both move toward each other. This requires correspondence to the same sheets, not an unoriented nearest-surface substitution.
5. Reject new intersections between previously separate source patches. A collapse guard must test its changed faces against spatially nearby nonadjacent surfaces, including swept changes or an equivalent conservative bound. A topological link condition and local triangle-flip test do not do this. Existing source intersections need location/provenance tracking or a frozen local neighborhood; a global count threshold can hide new defects.
6. Preserve boundaries, component identity, nonmanifold/duplicate-face contracts, final-normal validity, fit transforms and material/tuning behavior. Check coplanar overlap and vertex-adjacent interior overlap separately rather than silently excluding them from a claimed full certificate.
7. Keep the requested triangle target hard. All higher-count specimens here remain over the3k target. If acceptable geometric accuracy cannot meet it, fail explicitly and obtain a documented budget/architecture decision; never weaken tests or call a larger mesh a3k success.
8. Local578-ray success must be followed by wider geometric validation and the existing source-bound renderer/runtime/PCK gates before product use. These artifacts make no such wider acceptance claim.

## Evidence handling

The full diagnostic rays are included. Their canonical hashes are checked against the reports. The large crossing report was serialized compactly without changing values; `capture-bindings.json` preserves both observed and stored byte identities. All scripts and reports are evidence, and were created without changing product files or native/host refs. The two input-override wrappers replace only candidate lists and output basenames; the common test algorithm, source eligibility, ray coordinates, sample seed/count and thresholds stay unchanged.
