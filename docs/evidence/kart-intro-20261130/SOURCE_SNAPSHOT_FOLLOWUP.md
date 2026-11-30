# Intro: actual source and CPU snapshot follow-up

The immutable product was native `9616e292c468cea6022351d0eae527248b30d3bf`, PCK SHA256 `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db` (479,107,220 bytes). The isolated working sources were based on intro checkpoint `90385f13a4a71db8fc0d4bba991a05da17bda419`; their complete byte hashes appear in the preflight receipt. No shared product ref or asset was changed.

## Actual execution

The external source probe returned exit 0 and `[KartIntroSource] PASS checks=33` in 2.3698 seconds, maximum child RSS 367,776 KiB. It compiled all 14 current script targets and exercised the existing sequence-clock checks. The four newly expanded regression scripts were compiled, not executed. This is not a video, pixel, Android, or full-game acceptance.

The single snapshot of Windwerk frame 66 returned process exit 0 in 12.4486 seconds, maximum child RSS 646,544 KiB, but emitted nine real errors: three failed TextMesh triangulations and six failed convex decompositions. The external supervisor therefore rejected it. Its explicit GDScript failures array remained empty because these native engine errors do not throw a script exception. This demonstrates why both the real process log and explicit checks must be inspected.

No Blender process, rendered frame, or completed film was produced. The 42,001,688-byte GLB is rejected; only its size/hash is retained in this source checkpoint. Full snapshot/capture JSON is losslessly stored as gzip alongside the original logs and execution receipts. The current render handoff still needs an explicit supervising-error receipt before it can safely accept a snapshot on its own.

## Narrow source follow-up

The original complete KartIsland source is preserved; its readiness callback additionally requires the actual garage to be visible in the tree. The original intro regression keeps its real movie/contact-sheet obligations and now covers the black/logo/three-second black/action sequence, four actual decoded images across all three planned sections, six-second skip gate, pause, actual menu readiness, error preservation and cleanup. Missing new media remains a failure. The rig-only regression explicitly selects the live-stage fixture. Loading regression retains the existing hero/layout checks in their original non-film mode and adds full-viewport black/error/retry checks for film mode.

A separate sequence regression and the existing full-native additional-checks cell are connected without removing any original cell or PCK gate. Their full execution remains pending. The 48+PCK provider acceptance is unchanged.

The reviewed CPU transfer also now binds unskinned mesh caches to the actual Float32 blend mix, rejects additional material passes explicitly, and uses atlas alpha alone for the original decal emission equation. The snapshot reported no material/custom-data errors; this is not a Blender material or native-raster comparison.

The remaining immediate authoring fault is the TextMesh conversion of real Label3D text. It must be replaced with a faithful font/raster transfer rather than ignored or omitted. No render should consume this rejected snapshot.
