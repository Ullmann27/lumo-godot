# Kupferpfeil: seven collapsed LOD2 radiator reeds

This is a narrowly verified repair of the original model. It does not include the visually rejected component-seat candidate and does not solve the remaining driver, seat or tail intersections.

The original GLB at native bd7f66bc / audio-fix base ba6fd0dc contains seven radiator reeds which are closed in LOD1 but collapse to two open triangles each in LOD2. The repair replaces exactly those 14 LOD2 triangles with the 84 original LOD1 reed triangles, including their original positions, normals and UVs. LOD2 changes from 2,554 to 2,624 triangles. No global simplification or invented closure geometry is used.

Source GLB SHA256: `87cc667ba9049fc58132876f34762d793447d8e2b2864ce45cfafb8365ec92ee`.

Repaired GLB SHA256: `7a2b9d0343240685a0ea6bf2fef2b88be75fff5baa7e01fd70f69af2d8a95b71` (665,324 bytes).

The actual unchanged canonical verifier SHA256 is `2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c`.

## Executed evidence

1. Six authoring negative controls passed: altered source, altered selection, existing output, symlink parent, source-directory output and native-repository output are rejected.
2. The unchanged canonical raw Float32 component test passed 13 checks. Original LOD2 has seven open components; the repaired model has zero across all four original meshes.
3. Original and repaired models were each imported in a separate initially empty project cache by exact Godot 4.6.3, binary SHA256 `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`.
4. The original import profile stayed byte-identical before and after both imports: SHA256 `68751bf27a0afc2f792648b45af199a4747168e19cd18a8ad9b1db6ccc4684a8`, including `meshes/force_disable_compression=false`.
5. The actual ResourceLoader scenes were captured through the unchanged `surface_get_arrays` helper. All original surfaces and original indices were retained. No `get_faces()` acquisition was used.
6. The unchanged canonical component checker then passed 76 imported-geometry and preservation checks. The original reproduced seven open LOD2 components; the candidate has zero. LOD0, LOD1, Showroom and the seven untouched LOD2 material surfaces retain byte-identical actual engine vertex attributes. Runtime nodes/transforms and material properties are unchanged.

The minimal import harness preserved the original editor and rendering sections, used the same original asset path/profile and limited the worker pool to two. Gameplay autoloads were absent. Each process ran with two-CPU affinity, a 120-second deadline and resource monitoring. The largest observed RSS was 708,972,544 bytes. This was an isolated import proof, not full gameplay or provider acceptance.

The complete original binary buffer prefix is retained in the authored output. The GLB adds new attribute/index buffers only for the affected material surface. All unaffected triangle attribute multisets are exactly preserved. Both independent authoring executions generated the same repaired GLB hash.

## Scope and retained failures

No full original-driver BVH matrix, seat-contact acceptance, 24-design clearance acceptance, Android device test, or complete dual-provider gate is claimed. The original seat and all original driver/control points remain unchanged and their known faults remain open. Historical R01/R02/R03 source pins describe the original before-repair material and are preserved.

Raw render-array binaries are stored as lossless deterministic gzip, with compressed file hashes in MANIFEST.json and decompressed hashes in each ResourceLoader capture. Logs, monitoring receipts, exact scripts, source selection, source/candidate diagnostic records and the repaired GLB are included. The earlier rejected-seat evidence remains on its previous checkpoint; it is not part of the narrow production patch.

