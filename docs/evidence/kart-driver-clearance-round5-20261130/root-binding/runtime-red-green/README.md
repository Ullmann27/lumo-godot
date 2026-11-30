# Actual kart Root-binding RED/GREEN

This directory preserves the actual targeted Godot 4.6.3 test runs. The test was run in the existing imported worktree of native commit `9616e292c468cea6022351d0eae527248b30d3bf`, with its exact original actor model and import cache. It is not a fresh full-project import, an independent provider run, a vehicle-surface acceptance or an all-fleet result.

## Confirmed result

The final identical regression and fixture were used for both `red-confirmed` and `green-confirmed`. Only the kart adapter source changed.

| Measurement | Original adapter | Candidate adapter |
| --- | --- | --- |
| Process exit | 1 | 0 |
| Checks | 63 | 63 |
| Failed checks | 6, all seated Root-position invariants | 0 |
| Maximum Root world-position error | 0.0424058437347412 m | 0 m |
| Original standalone celebration Root displacement at 0.6 seconds | 0.0269038081169128 m in model Y | identical |
| Original upper-body head motion in non-reduced cases | 0.039649710059166 rad | identical |
| Maximum supporting-hand fixture error in the successful run | — | 0.00114359008148313 m |

The six original failures cover moving finish animation at 30/60/120 Hz, parked finish, menu celebration and direct visual advancement. Reduced Motion retains its existing held pose and gesture-rejection behavior. Pause, gesture clearing and immediate Reduced Motion sampling are also checked.

The candidate caches the actual seated Root pose translation after the existing initial `kart_seated` sample. It restores only that translation after kart animation sampling and before the existing contact IK. Original animation resources and model bytes, Root rotation/scale, upper-body gestures, vehicle geometry and mechanical anchors are unchanged.

## Exact source binding

- Godot executable SHA256: `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`.
- Original adapter SHA256: `e7ee9141f00e7db3e90c2af79b8c3841ac63127e927046fdc4de00a21f9d0e1a`.
- Candidate adapter SHA256: `a89b7709689d9589554880863c6750c867a0d64e3261a0ae1908b716b5aacff5`.
- Identical confirmed test SHA256: `fdc1b78cfcf77b457df225276c543431ea74a34e81fbefe46f2590884278acad`.
- Identical confirmed fixture SHA256: `41bd9d32488ae05a4f2cda9047508f765aaa45c31d174ac261c46abf3044a3b8`.
- Unchanged actual original actor GLB SHA256: `e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524`.

The applied patch, complete original/candidate adapter bytes, final regression and fixture are preserved here. The process receipts bind each run to its actual hashes, arguments, exit status, output hashes and sampled resource observations.

## Preserved initial harness findings

`red-initial` ran 49 checks and reported eight failures: the six real Root failures plus two wrong test assumptions about starting/animating decorative gestures under Reduced Motion. The production Reduced Motion guard was correct. Its test source is retained as `kart_seated_root_regression.initial.gd`.

`red-final` was an intermediate, historically named run: 63 checks with seven failures. One remaining test assumption incorrectly required head animation while Reduced Motion intentionally held the pose. Its test source is retained as `kart_seated_root_regression.guard-corrected.gd`.

The final test preserves the production accessibility behavior: start a gesture first, toggle Reduced Motion, require a held head pose and require rejection of a subsequent decorative gesture. Non-reduced cases continue to require real original upper-body motion. Only `red-confirmed` versus `green-confirmed` is the accepted matched comparison. No initial harness failure is counted as an additional product defect.

## Execution and restoration

The lightweight runner restricted the process to two CPUs, a 120-second timeout, a 900-MiB sampled RSS cap and a 1-GiB available-memory floor. Both actual confirmed processes finished in about 0.50 seconds with approximately 146.7/145.5 MB sampled peak RSS. These are sampled process observations, not an asserted exhaustive profiler.

`before-red.json` and `after-restore.json` preserve the actual worktree inspection. The original adapter was restored byte-for-byte and the two exclusively staged test files were removed. The existing imported derivatives were retained. The original native checkout and the already exported 9616 PCK were not changed by this test.

## Remaining work

This pass does not establish actual upholstery contact, body/tail clearance, visually acceptable geometry, the complete 27-pose matrix, all 24 vehicle designs, renderer quality, both provider gates or full game acceptance. The Root correction changes kart pose output; earlier pose-specific authoring assumptions need fresh captures and the unchanged strict BVH/contact/visual gates before any geometric candidate is activated. Historical rejected seat models remain inactive.
