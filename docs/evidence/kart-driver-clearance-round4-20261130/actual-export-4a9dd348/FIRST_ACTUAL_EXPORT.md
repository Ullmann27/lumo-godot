# First actual component-profile export — 4a9dd348

## Decision

**Development evidence only. The candidate is not accepted for production.**
The opt-in source at `4a9dd3485c441fbeb14559d53f904078d9eebedf` was actually run with Blender 4.3.2. The isolated GLB was exported, measured, and rendered. No production asset, shell directory, driver, mechanical anchor, verifier, or threshold was changed.

The visible seat still has a broad polygonal opening; the original tall padded back has become two narrow lateral supports. The lowered rear cover changes the silhouette substantially. The eight images were inspected individually. This is a negative model review requiring another component-form iteration. It is not a Godot render acceptance.

## Actual execution and limits

- Candidate export: exit 0, 2.609895 seconds, observed peak RSS 339,300,352 bytes.
- Unmodified-default control rebuild: exit 0, 1.855008 seconds, observed peak RSS 240,984,064 bytes.
- Raw GLB diagnostic using the unchanged canonical `components()`: exit 0 for the diagnostic process, with failing LOD2 results below. Exit 0 does not mean a geometry acceptance.
- Configured Blender worker threads: 2; CPU affinity: CPUs 0 and 1. Observed total OS thread peak: 13, including internal helper threads.
- Actual system Blender binary SHA256: `0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4`.
- No Godot import, ResourceLoader round trip, complete skin BVH, seat-contact measurement, or 27-pose matrix was executed for this candidate.
- All actual export logs retain the missing optional Draco-library error and the `Sphere.008` validity warning. The exported GLBs contain no Draco extension. The warning is not suppressed.

The initial workspace-output preflight failed its disk reserve before Blender started. The actual fresh output was placed in `/run` after a separate successful RAM/disk preflight.

The image monitor later failed with ENOSPC. Its wrapper exit is 1; its numeric Blender child exit was not persisted and is unknown. All eight PNGs and the renderer manifest nevertheless exist and their hashes were verified. The truncated stdout and empty original monitor receipt are preserved. See `render-recovery.json`. No successful wrapper exit is reconstructed.

## Strict topology diagnostic

The actual canonical verifier source hash is
`2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c`.
Its existing positional welding and component logic were imported without modification. Every original GLB POSITION and index array was supplied. This is a raw export check, not an engine import or a full collision check.

| Model | Level | Triangles | Components | Open components |
| --- | --- | ---: | ---: | ---: |
| Stored original | LOD0 | 15,112 | 45 | 0 |
| Stored original | LOD1 | 6,498 | 45 | 0 |
| Stored original | LOD2 | 2,554 | 47 | **7** |
| Default control | LOD0 | 15,112 | 45 | 0 |
| Default control | LOD1 | 6,498 | 45 | 0 |
| Default control | LOD2 | 2,554 | 47 | **7** |
| Component candidate | LOD0 | 18,448 | 47 | 0 |
| Component candidate | LOD1 | 7,932 | 47 | 0 |
| Component candidate | LOD2 | 3,122 | 49 | **7** |

All three ShowroomDetail meshes contain 960 triangles and 22 closed components. The seven inherited open LOD2 components remain failures; their presence in the original is not a waiver.

## Source and material preservation

| Artifact | Bytes | SHA256 |
| --- | ---: | --- |
| Stored original Kupferpfeil | 644,596 | `87cc667ba9049fc58132876f34762d793447d8e2b2864ce45cfafb8365ec92ee` |
| Default control GLB | 644,528 | `04f91279ce47ada61cbea8bff4abb0bcd25fa2491f75bd7608781d770a8081fb` |
| Component candidate GLB | 770,680 | `ff2ac63750eeda9eea1fea7d50c910176e38a871dc64bcfeec7e30b7f6ba68b7` |

The original is pinned in native source `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf` at `assets/kart/production/fleet/kupferpfeil.glb`; its bytes were not edited.

All 12 glTF material definitions and the image definitions match the stored original exactly. These facts do not alone establish runtime material visibility or LOD consistency.

A separate exact triangle comparison canonicalizes cyclic triangle order only, keeps winding, and compares all original per-vertex attribute bytes as a multiset. It applies no tolerances and drops no triangles:
- Every default-control LOD0 and ShowroomDetail triangle, including its normal and UV attributes, equals the stored original.
- Default-control LOD1 and LOD2 contain real position/normal/UV differences in some surfaces. Reordering alone does not explain them. Their cause remains unproven.
- Candidate LOD0 paint, RearBrakeLens, InsetCyanLens, and CeramicPearl triangle positions are unchanged. The designated seat, carbon, accent, and rib surfaces change.
- Candidate lower LODs also change previously untouched material surfaces because the existing generator decimates the joined body globally. A component-preserving LOD authoring step is still needed before any production replacement.
- Candidate ShowroomDetail retains its triangles and components; the SatinAccent mount geometry is repositioned by the original cosmetic ray-projection step. It is not claimed byte-identical.

The baseline generator default remains unchanged at source level; a reconstructed binary is explicitly not declared identical to the previously stored GLB.

## What the images show

The existing renderer uses Cycles CPU, 640 × 480, 16 samples, fixed views and lighting, and two configured render threads. It displays body LOD0 plus ShowroomDetail. The original and candidate omit Lumo, wheels, and the mechanical platform in the same way. Apparent floating fenders therefore are not a new candidate defect established by these images.

The front and side views show preserved recognizable outer coachwork but a major reduction of the seat back. The seat close-up shows a wide central cut through the cushion with a visibly polygonal rim. The rear view shows the substantially lowered engine cover. These defects block visual acceptance, independently of the unclosed LOD2 components.

## Next constrained repair

1. Trace the seven open LOD2 components to their original authored parts and decimation output; preserve material boundaries and all surfaces. Repair those parts or their simplification, then run the unchanged strict check again.
2. Replace the large central cushion subtraction with an authored seat support profile tied to an actual non-mutating skin-to-seat-surface contact measurement. The present Pelvis-weight selector cannot represent the original model's contact patch; simply enabling it is insufficient.
3. Restore a coherent padded seat silhouette around the unchanged conservative tail envelope, with genuinely closed side bolsters and a smooth, limited tail channel. Do not reduce the 55-mm reserve or change the original driver to make the check pass.
4. Preserve unchanged outer surfaces per component when constructing lower LODs, rather than letting one global ratio redistribute their detail after seat changes.
5. Only after model review and strict raw geometry pass, run the exact Godot ResourceLoader representation and the complete 27-pose Kupferpfeil matrix with the unchanged full-skin verifier.

The repaired fleet, all 24 designs, and overall LUMO acceptance remain open.

