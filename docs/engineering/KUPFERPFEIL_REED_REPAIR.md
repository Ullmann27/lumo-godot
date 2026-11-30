# Kupferpfeil LOD2 radiator-reed repair

The original far-distance mesh reduced seven radiator reeds to open two-triangle sheets. This patch replaces exactly those fourteen triangles with the eighty-four already authored, closed triangles from the same model's original LOD1. It copies the complete original positions, normals and UVs; no new global decimation or geometry approximation is introduced.

Only Kupferpfeil LOD2's BrushedAluminium surface changes. LOD0, LOD1, ShowroomDetail, all other LOD2 surfaces, all material definitions, scene nodes, transforms and the original import profile remain byte-identical in their geometry/attribute contents. LOD2 contains 2,624 triangles instead of 2,554. This explicit increase of seventy triangles does not change a quality threshold.

| Model | SHA256 |
| --- | --- |
| Original, bd7f66bc / ba6fd0dc | `87cc667ba9049fc58132876f34762d793447d8e2b2864ce45cfafb8365ec92ee` |
| Repaired, 665,324 bytes | `7a2b9d0343240685a0ea6bf2fef2b88be75fff5baa7e01fd70f69af2d8a95b71` |

## Reproduce the exact binary

Retain the original asset from commit `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf` in an external scratch directory. Run:

```sh
python tools/lumo_kart_art/review/repair_kupferpfeil_reed_lod.py \
  --source /absolute/external/kupferpfeil-original.glb \
  --output-root /absolute/external/fresh-reed-candidate
```

The tool hard-checks the original source SHA and the exact seven-part selection manifest. The output root must not already exist and must not traverse symlinks or lie inside the source directory/repository. It writes a separate GLB and provenance receipt. It verifies all unaffected triangle attribute multisets, the original binary buffer prefix, nodes and materials. No production write is performed by the authoring tool.

The three Python modules and selection JSON alongside it are the complete stdlib-only authoring dependency set. The scalar attribution check is explicitly not the canonical production verifier.

## Executed verification

Full raw proof is retained separately at commit [ec7ee0dd43fffc6f594d23733bd195816bec9c72](https://github.com/Ullmann27/lumo-godot/tree/ec7ee0dd43fffc6f594d23733bd195816bec9c72/docs/evidence/kart-reed-repair-20261130), including scripts, logs, monitor receipts, exact source selection, lossless raw render arrays and their hashes.

- Six actual source/output negative controls passed.
- Thirteen actual checks using the unchanged canonical raw component verifier passed.
- Two independent empty-cache imports with exact Godot 4.6.3 succeeded, using the unchanged original profile, including `meshes/force_disable_compression=false`.
- Seventy-six checks of actual ResourceLoader render arrays, material properties, scene transforms and canonical closure passed. The original reproduced seven open LOD2 components; the repaired version has zero in all four meshes.
- The original profile hash before and after both imports is `68751bf27a0afc2f792648b45af199a4747168e19cd18a8ad9b1db6ccc4684a8`. Canonical verifier hash is `2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c`.

The import harness retained the original editor/rendering sections and resource paths, omitted gameplay autoloads, and limited the worker pool to two. This is a narrow actual engine import proof.

## Remaining scope

The visually rejected seat candidate is absent from this patch. The original seat, original driver and control points remain unchanged; known seat/tail/body intersections still require repair. Historical R01/R02/R03 evidence and before-repair source pins are retained. This change is not a complete 24-design geometry, Godot gameplay, Android, or dual-provider acceptance.
