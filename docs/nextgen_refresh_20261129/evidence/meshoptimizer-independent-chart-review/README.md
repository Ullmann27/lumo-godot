# Independent chart-guard and original-UV review

These are observed local results from 29 November 2026. They do not accept any LOD candidate, renderer capture, APK, or device performance.

## Observed results

The source-UV test inspected all 14 original hulls in the unchanged manifest (SHA256 `763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31`). Every source byte count and SHA256 matches that manifest. It checked 264,988 source triangles and 824,391 bounding-box-relevant triangle pairs within their respective source UV charts.

Thirteen sources had no overlap above the documented numerical threshold. Phantom has one tiny existing overlap: exact rational UV area `3720267182243979 / 23944522731345305812336640`, approximately `1.5537027920685385e-10`. This is verified with rational clipping, so it must not be described as floating-point noise or as zero. Summing clipped source triangle areas can over-count that region. Positive uncovered area remains evidence of a real uncovered region; a general exact-zero-coverage claim requires a union-aware measure or a separately bounded treatment of source overlaps.

The boundary helper from patched meshoptimizer blob `a998181212f12711f1ef6100ea6bbfe2ab02b6ab` passed nine actual compiled synthetic cases. They cover convex shrinkage, concave expansion, both orientations, collinearity, a boundary neighbor remapped earlier in the same pass, absent/collapsed boundaries, and fully degenerate incident orientation. They do not establish global mesh validity.

## Static review

The UV-index adjacency stays separate from position-welded adjacency. Both seam wedges are checked. Boundary neighbors and incident neighbors are remapped through `collapse_remap`, and legality is checked both during ranking and immediately before commit. This addresses changes made to adjacent vertices earlier in the same pass. The boundary turn test is conservative for the verified uniformly oriented source charts.

The experimental final-normal function uses angle-weighted connected manifold fans of the final triangles, crossing only edges with exactly two incident faces and accepting neighbors only within 45 degrees of the seed face. It separately checks the resulting normal against each final corner. Its source is explicitly an experiment, not a released generator. An over-budget result or missing derivative must remain a failure in any production pipeline; successful process exit of an experimental report generator is not product acceptance.

## Evidence files

- `source-uv-overlap.json`: the complete first fourteen-source output, unaltered.
- `source-uv-overlap-bound.json`: the same observed measurements plus manifest verification, dependency identities, and exact Phantom confirmation.
- `source_uv_overlap.py`: the exact overlap scan.
- `chart_boundary_fixture.cpp`: the nine synthetic helper cases.
- `chart-boundary-fixtures.json`: actual compiler/run results and exact source identities.
- `bind_review_evidence.py`: the exact binding and rational-confirmation procedure.

The scripts record the actual local observation layout. Reproduction requires restoring their hash-identified dependencies and original manifest assets to that layout (or explicitly adapting paths without changing the algorithm). No network request is part of the helper compilation or measurement. No native or host ref was changed by this review.
