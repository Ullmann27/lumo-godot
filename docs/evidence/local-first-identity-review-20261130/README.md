# Local-first Git identity guard evidence

This is a helper-tool review and isolated local Git validation. No native engine, APK build, provider push, product model or release acceptance is claimed. The source copies below are the exact tested staging files; this evidence commit does not install or activate them. The parent integration owns their publication as one reviewed tool change.

## Actual findings before the fix

The initial temporary Git fixtures reproduced two real problems:

1. The LUMO handoff exporter accepted both `--assume-unchanged` and `--skip-worktree` while the actual tracked file contained unsaved changes. The produced bundle held the committed original bytes. The transport's own local identity check already rejected these flags.
2. A real `refs/replace` changed commit interpretation: HEAD remained commit A while a clean working tree contained B and `local_identity` reported A together with B's tree. The original A tree and returned replacement tree are recorded in `before-fix-reproduction.json`.

The same initial probe also found that a normal full bundle from a real shared clone using alternates could be verified in an empty repository. Alternates alone were therefore not treated as corruption.

Actual reviewed source hashes before changes:
- `git_transport.py`: `8efff996567ea4f438904d52d1ca706334b12ed6a12c501449a75095c6baeaf4`.
- `local_first_handoff.py`: `9260fd084187be4e1e6bf76afddf9d856ec45451786b5ec5f5b668c3763a5b3f`.
- unchanged vendor `git_bridge.py`: `1293a1d252de5a909dfdeee2b976425b9c2b5e9a62635d91696457fb02849148`.

## Narrow correction

A shared LUMO identity guard rejects local replace refs, graft metadata and direct repository/index/object/history environment overrides. Environment-injected Git configuration is restricted to authentication settings; existing authentication variables and ordinary credentials configuration remain inherited. Error messages identify variable names without copying sensitive values.

The handoff export also checks hidden index flags before and after the original vendor export. Import intentionally preserves an existing dirty or hidden working tree and index: it checks interpretation identity, fetches immutable objects and creates only a fresh review ref with the original compare-and-swap creation rule.

Full bundles, including exports from alternate-backed sources, are actually fetched into a fresh empty bare repository without a template. `fsck --full --strict` and the reconstructed commit/tree are checked. The transport backup likewise reconstructs every saved target head and tag in an independent empty bare repository. Incremental bundles remain explicitly dependent on their existing base; they are not labeled self-contained.

The vendored bridge and its tests are byte-for-byte unchanged. The added safeguards live in the LUMO wrapper, transport and shared guard.

## Actual checks

- 30 transport/wrapper test methods: PASS, exit 0, 2.461 seconds reported by unittest.
- 9 unchanged vendor test methods: PASS, exit 0, 0.697 seconds reported by unittest.
- Total: **39 helper checks across two recorded invocations**. Environment tests contain additional subcases; these are not added to the method count.

The real negative fixtures include replace-tree confusion, graft files, both hidden index flags, fourteen direct identity environment overrides, injected `core.worktree`, shallow export and manifest/commit/project mismatches. Positive cases cover retained authentication configuration, untouched dirty/hidden import files and index, existing destination refs, complete and incremental transfers, and a real shared-clone full-bundle reconstruction. Existing fast-forward/divergence behavior and preservation of main remain covered.

The process receipts bind all actual tested files and logs by SHA256. No live GitHub/GitLab transfer was run for these helper tests. These checks do not replace product QA, resource validation, signer verification or the two provider acceptance gates.
