# Actual Kupferpfeil runtime result — geometry passes, appearance fails

The exact same corrected acquisition was used on the original and V2. In Godot 4.6.3, both captured all 27 combinations of nine real poses and three LODs. The unchanged canonical Blender BVH verifier then reports:

| Candidate | Poses | Failed poses | Violations | Result |
| --- | ---: | ---: | ---: | --- |
| Original Kupferpfeil | 27 | 27 | 117 | FAIL |
| Separate V2 via fresh ResourceLoader import | 27 | 0 | 0 | Geometry PASS |

Every pose retains all 34,320 original driver triangles. All 27 complete skin buffers and their topology are byte-identical to the original capture and the pinned R03 skin data. Actual ResourceLoader mesh triangles exactly match the V2 GLB at each LOD: 16,920 / 6,880 / 3,452. The same actual brake and neon material surfaces are connected at every LOD. Maximum contact errors are recorded in exact-runtime-proof.json.

This is **not production acceptance**. Separate CPU-rendered original/V2 comparison rejects the visible raw Boolean seat and rear-body loss. The next repair must preserve a coherent seat, body details and vehicle identity. No production model or loader is replaced, and no full 24-design, rendered, provider or device acceptance is claimed.

The complete 292-file evidence archive retains the earlier rounded-method captures and reports, the new exact-method RED/GREEN captures, full original skins, actual vehicle buffers, import logs and candidate import profile. It is losslessly compressed with XZ; every restored member was checked against archive-index.json. Archive SHA256: b42eaada8255a673e696ae772277c16a12551054f764b23b5052104c582a9075. Source geometry is preserved separately in candidate-v2/kupferpfeil.glb, SHA256 22954b4ed58c9925542dc1255a46cda91a21dbaee445df89022fc46c6969191b.

The full fresh import used base e38f94dd00ae93eeb2323dd77e3e4c43d9d1d41e plus explicitly hashed authoring/capture overlays and the separate candidate; it is not described as a clean e38 source run. The leading capture fix is 2c35597d8c0bf4c85ac7f78e814c4922efdf1c7d. Engine SHA256 f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3; canonical verifier SHA256 2c2db7e02479581a8c5c9514d9c07ed1d02a55deb276392687b6da2e895fe72c.
