# Native preparation: complete source restored, production still pending

Observation date: 1 December 2026. Product commit remains `a21a8b3013bd5b114dc1bf81823d93bb8013fd1a`, tree `160d98d121087a8d193ca628890f404bc6d27fb4`, Draft PR251. This separate evidence checkpoint changes no runtime source, asset, policy, CI gate, production pin, or protected branch.

## Actually completed

- Fresh GitHub ref/tree readbacks and a metadata-only Git clone agree. All 10,293 tracked paths and modes match the complete, non-truncated remote tree.
- The original saved Godot 4.6.3 tool archive was independently downloaded, checked at 81,668,815 bytes / SHA-256 `4669b7d30bb5007025075d61d892fbc6ff17297a21ef3ee922e990637c52c90a`, and safely restored. All 904 regular files and 4 allowed links were compared to the archive. Engine SHA-256 is `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`, observed version `4.6.3.stable.official.7d41c59c4`; Python dependency PyYAML 6.0.3 is available.
- 25 unchanged `tools/cloud/test_candidate.py` contract tests executed successfully. The raw log is included. This is not a game-runtime result.
- Existing LUMO Git objects were reused read-only. Missing objects were downloaded once into two bounded private pools. Actual pool sizes were 580,304,726 and 261,776,898 bytes. All 9,649 unique current blobs are now present.
- All own pools, source metadata, and tools were copied to a new root-authorized private ext4 staging directory. Every copied file was compared by full SHA-256 and mode, and every link by target. Only after successful readback and renewed object availability were the four own obsolete copies removed. Existing LUMO repositories and their references were untouched.
- A complete original input checkout was materialized on that disk. Every one of its 10,293 files / 1,327,374,622 bytes was verified against its exact Git blob, SHA-256, size and mode. HEAD/tree are exact, the source is clean, and no Godot import cache exists. This uses recorded external object alternates and shallow history; it is not an independent full-history backup.

## Genuine pending boundary

The unmodified original doctor ran on the final ext4 locations with default 8 GiB total disk and 4 GiB process-memory reservations. Disk passed; observed 3,159,330,816 bytes available memory were below 4,294,967,296, so it returned exit 2 before any engine/import/export. This dated observation is preserved. No PCK, Android APK/AAB, device pass, or 49-cell GitHub/GitLab acceptance is claimed here.

The next authorized producer attempt may use the existing explicit process reservation `--memory-budget-mib 2048` with its recorded reason, while keeping the default disk reservation and all product gates unchanged. The earlier real 9616 producer logged maximum RSS 1,087,420 KiB; current assets, scenes, art, evidence, project, export and CI trees/blobs are identical, and all 61 changed/added files together contain only 1,431,045 bytes. This evidence supports a planning budget; it is not a measured peak for the new candidate.

The exact next production path remains `tools/cloud/lumo_candidate.py pck --commit a21a8b3013bd5b114dc1bf81823d93bb8013fd1a`, using the fully materialized source and separate new work/output paths. It calls the original fresh-worktree importer, Android PCK export and actual pack startup probe. No engine has been started during this preparation checkpoint; the coordinator has now assigned the following production slot. An external monitor may terminate only this attempt if available memory falls below 900 MiB; original logs and failure status must survive.

Current private staging root: `/workspace/library-files/lumo-build-staging-20261201-dpsfccii/native-agent`. This is authorized local temporary storage. No Library item or stored identity was created or replaced by the move. Render remains the preferred external production/delivery path; this is the already established local candidate adapter. Final full provider acceptance and Android integration remain separately required.

The included restoration helpers record the actually used temporary paths and procedures; they do not replace the original production pipeline. Full byte inventory hash is preserved in `full-input-verified.json`; the eventual original candidate package must carry its own full source manifest and runtime evidence. Historical 2110/9616 statements are not current release approval.
