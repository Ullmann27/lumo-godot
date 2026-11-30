# Kupferpfeil geometry investigation, second checkpoint

**Status: blocked. No vehicle asset is replaced or registered. The unchanged strict full-skin BVH check still fails.**

This checkpoint preserves the actual tested authoring tools, the corrected isolated candidate capture,12 targeted unit tests, and the measurements retained from completed executions. Its base is `96a1a23f8668c93e38c54cfd34d831c9b3dc17f3`. The test workspace contained this geometry overlay and separately owned uncommitted LUMO changes. It must not be described as a clean run of the base commit or as a complete native acceptance commit.

## Completed work

The48 original assets bound by the R03 specification were verified before authoring. The current seat, tail and body runtime sources and all 27 complete Kupferpfeil skin captures matched the measured envelope source. The parallel native commit `fcf371340b027d232197c82fdc7765d93cc39575` had the same relevant runtime and geometry-tool blobs. The newer R02/R03 review branches were inspected; their weaker optional verifier was not adopted.

Kupferpfeil LOD2 contains 7 genuine original open grille panels. The earlier solid-only Boolean failed on them. The checkpointed generator separates originally closed components from open panels and gives the latter a bounded 4 mm physical inner wall. It preserves the original asset bytes, scene nodes, materials and embedded images.

The first real export then failed on one collinear Float32 lip triangle. A constrained diagonal rotation repaired that concrete triangle without changing its vertex positions or crossing a material boundary. The helper uses numerical collinearity tolerance of1e-9 source units and rejects unrepaired triangles; it does not promise mathematically identical surfaces for every arbitrary input within that tolerance. The12 targeted tests include the actual 7-panel source, preserved input arrays, closed/fully removed components, bounded unchanged outer extents, invalid input rejection, and the diagonal/UV/material-boundary cases.

The separate V1 GLB was actually exported:2,016,456 bytes, SHA-256 `e8c021b1f56bd0817afc9d76ba2828610d1667511174bae2aad2829b824bd875`. Its body counts were18,740/7,164/3,616 triangles and 736 showroom triangles. These are measured counts, not a performance approval. The showroom was substantially cut within the measured clearance envelope and still requires visual review.

## Actual RED and candidate results

Godot 4.6.3 performed a fresh import into an empty cache, reported 2,188 asset steps and exited0. The real original capture passed acquisition of 27 poses. The unchanged BVH verifier then failed all 27, with 117 violations.

The new candidate wrapper initially reparsed JSON and thereby converted integer topology indices to floats. The strict verifier rejected that malformed input. The wrapper was repaired to retain the actual original in-memory arrays and explicitly check integer indices. No index was truncated, and the verifier was not modified.

The corrected candidate capture passed all 27 poses. Its full34,320-triangle skin topology was identical to the original; all 27 skin binaries matched the original and the R03 digests. Brake and neon materials remained present and bound at all three LODs.

The candidate BVH run still failed:27 violations, solely open hull components, with 59/55/61 open components by LOD. Surface intersection counts were 0. Because those hulls remain open, zero contained-point counts do **not** certify their complete interior volumes.

## Separated causes and next repair

The exported GLB itself already has 40 open geometric groups per LOD. Nineteen new cap pairs are exactly coincident and face the same direction. They result from independently cutting overlapping original closed parts. They must not be deleted as opposing internal interfaces. The diagnostic that would remove only proven opposing new caps correctly removed 0 faces.

Godot's default import further changes the delivered Float32 triangles:449/4/8 triangles collapse, with hundreds of boundary edges. The canonical7-decimal welding alone does not explain this difference. The exact Godot 4.6.3 source confirms the force-disable-mesh-compression import bit 64. Its controlled runtime A/B test remains pending. Any final product repair must also bind the specific new GLB's import settings and retest the actual ResourceLoader scene.

A separate real Blender prototype jointly cut the originally closed bodies, leaving the open panels separate. It produced 0 open source components for LOD0 and LOD1. LOD2 still failed at two original paint-face junctions outside the central cut. This is incomplete research, not a passing candidate. The next conservative step is to preserve provably untouched original closed components exactly, jointly cut only affected closed solids, close the original panels, and repeat export/import/full-skin checks.

## Evidence availability

The environment disconnected after all those processes had ended. The cause is unconfirmed. The source workspace survived; the separate RAM filesystem did not. The attempted archive had not started. Consequently, the V1 GLB, raw skin/geometry BINs, complete capture/BVH JSON files and full import log are **not available in this checkpoint**. Their previously observed hashes and results are retained honestly in the JSON summaries. The tools and original source remain available to reproduce them.

The canonical verifier remains SHA-256 `2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c`. No threshold, bone, contact target, production GLB or release gate was changed. Full fleet geometry, rendered appearance, both provider matrices, device performance and Android release remain unaccepted.
