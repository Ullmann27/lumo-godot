# Actual a21 native candidate and independently verified delivery

Observed 1 December 2026. This is a separate evidence checkpoint. The product source remains a21a8b3013bd5b114dc1bf81823d93bb8013fd1a, tree 160d98d121087a8d193ca628890f404bc6d27fb4. No product, pin, version, main, CI gate, signing identity or production configuration changes are included here.

## Executed original producer

The unchanged tools/cloud/lumo_candidate.py pck producer used the full exact GitHub source and its own fresh worktree, Godot 4.6.3.stable.official.7d41c59c4 (binary SHA-256 f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3), full original resources, the default 8 GiB disk reservation and the explicitly approved 2048 MiB process reservation. Assets, project, export, scene and CI trees match the previously measured 9616 input; the budget reason and exact command are retained in native-producer-result.json. No resources or checks were omitted.

Original producer exit 0, 04:25:10–04:28:48 UTC, 218.342 seconds. Fresh import, actual Android PCK export and actual pack startup passed. The original boot verifier recorded 28 successful checks and no failures. The full source integrity report has no changes. Observer minimum MemAvailable was 1,805,688,832 bytes; maximum child RSS was 1,028,604 KiB. No external abort occurred. This is a process observation, not an Android performance claim.

The PCK is 479,120,216 bytes, SHA-256 931ad8149f1f3ff1fc3d20970999726588dddd65bc4dd3b03e3895b045643dea. All original SHA256SUMS files were fully checked; runtime-proof.zip passed CRC and its embedded candidate agrees with the final candidate record. The original 10,293-file full source inventory matches the independently materialized input.

## Durable files and full back-download

Both following files were saved successfully and then independently downloaded through the supported file transfer helper. The complete downloaded byte counts and SHA-256 values match the originals. The exact identities/version/path/digests are retained in native-candidate-library-backdownload.json.

- [LUMO-native-candidate-a21a8b30-20261201.pck](https://chatgpt.com/library?file_id=libfile_fde3_f-9602e9dae0208191b00b70389fbd2208_6ebd937ff63881919793f20afab4b8a6&account_id=personal)
- [LUMO-native-candidate-a21a8b30-20261201-metadata.zip](https://chatgpt.com/library?file_id=libfile_fde3_f-d3ac3a518e5881919853481999160296_6ebd937ff63881919793f20afab4b8a6&account_id=personal)

The metadata archive contains all 15 other original candidate files at their original relative paths, including the complete source inventory, original import/export/boot logs, runtime-proof.zip, sidecar and checksums. Every archive member was compared to its original bytes. To reconstruct the candidate directory, extract this ZIP and place the independently checked PCK there as lumo3d.pck; then verify the original SHA256SUMS. The PCK delivery path was a hardlink to the original, not another 479 MB local source copy. Back-download is a separate full transfer.

## Explicit limits and subsequent investigation

candidate.json correctly retains release_accepted=false and candidate_available. All 49 complete provider cells remain unaccepted; no GitHub/GitLab identity was fabricated. No Android APK/AAB, device, visual, 60 FPS, hearing, store or full-product approval follows from this export. The source checkout has complete current objects but shallow history and explicit external alternates; it is not an independent full-history backup.

Subsequent unchanged local validation is a separate investigation and is not included in the 28 startup passes. Its structural validator reports 116 PASS, 4 documentation warnings, 0 FAIL. The original 221-case Python suite reports one real source-helper identity mismatch (220 pass, 1 error); the original 17 producer contract cases pass. The original native shell suite later receives SIGKILL/exit 137 during RaceBridge; neither its 120-second inner deadline nor the observer timeout/memory abort fired. A subsequent isolated run of the same original RaceBridge test, same 120-second limit and fresh private user data passes in 22.651 seconds, with no error/leak markers, max child RSS 2,299,092 KiB and minimum available memory 2,508,681,216 bytes. The earlier SIGKILL cause remains unproven; cgroup memory events are unavailable and the observer has unlimited AS/data rlimits. This narrow rerun does not turn the failed full shell run into a pass. The first regular GLX attempt lacked the command alias; after resolving the already installed official binary, the regular attempt reports that it cannot open the display. Those tests are not approved or silently skipped.

The separate corrections for the stale helper pin and fixed offline candidate policy require their own source revision and fresh affected tests/export. This a21 PCK must never be relabelled as containing those later changes.
