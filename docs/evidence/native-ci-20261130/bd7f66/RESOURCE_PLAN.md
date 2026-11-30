# Measured resource plan before the candidate build

These are small read-only local observations on2026-11-30, made while no Godot, Blender, Java, Flutter or Gradle process appeared in the inspected process list. They are not a successful export, build or a reserved capacity grant. Memory and free space vary; the actual producer doctor must recheck them after placement is complete.

## Existing Git object pools

The exact bd7f66 source checkout's two Git packs contain10,940 objects in992,846,925bytes. Local v2 pack indexes were read without decoding asset blobs, repacking, deleting, fetching or changing references. The two existing earlier LUMO-Godot repositories at a7f281d and85b0b6 jointly share4,800 of those object identities. The corresponding compressed object extents in the new packs total145,612,083bytes (about139MiB). That is not evidence that the full approximately950MiB current Git database can be removed. These extent sums are not a verified repack result, and omitted delta dependencies can change repack size.

A normal fresh detached worktree can share the existing current Git object database without another database copy. It still requires a fresh materialized worktree and fresh import; it cannot use the old projects' imported caches. No alternate database, repack, checkout, worktree, old repository or branch was changed during this review.

## Native phase

The parent's concrete preflight reservation is1.875GiB new RAM-backed working files plus2GiB process memory, totaling4,160,749,568bytes. The prior observed import peak around946MiB does not by itself measure export or packed-runtime peak. No retained export/boot peak was found in the searched small local logs. There is therefore no measured basis in this review to lower the process reservation to1536MiB.

The new private NDK's `toolchains/llvm/prebuilt/linux-x86_64/lib/clang` subtree occupies392,900KiB (402,329,600bytes). The host agent was given this exact whole-resource-subtree candidate for the authorized verified RAM-to-disk relocation. This review itself moved nothing. Its top-level NDK directory must remain real, and content, file modes and symlink semantics must be verified before a private source copy is removed. The whole resource subtree is preferable to relocating individual shared libraries: readelf shows origin-relative RUNPATHs in libclang-cpp.so and liblldb.so, including LLDB's private Python dependencies.

At the later component observation, disk-backed /workspace had1,215,762,432bytes free and MemAvailable was4,139,413,504bytes. Arithmetic alone suggests that a402,329,600byte tool relocation would leave about813MB disk before the roughly479MB PCK output and could release about402MB from tmpfs. These are placement estimates: actual allocation and reclaimed memory must be measured after the verified relocation. The existing doctor must still pass the unchanged combined process-plus-tmpfs reservation with suitable headroom. No repeated speculative starts or product-gate bypass is proposed.

## Sequential APK phase

After a successful exact-source PCK candidate and preserved boot/source/pack proofs, the producer-owned temporary native worktree and import data can be reclaimed only through its recorded cleanup path. This releases RAM-backed native working files before Flutter/Gradle use. Keep the verified PCK and proofs; the host importer must still copy and hash exactly those bytes through the one existing build entrypoint.

Re-run the host resource inventory after native cleanup. The universal APK needs the unchanged ARM64+x86_64 build and exact signer/package/version/native-pin/PCK checks. Its additional Gradle caches, copied PCK, intermediates, final APK and verification outputs need a separate measured placement plan. This read-only audit has no current full-build peak or complete output-size measurement for that new universal candidate and does not claim that the APK phase already fits. The native producer's successful budget would not prove the later Flutter/Gradle budget.
