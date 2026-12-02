# LUMO native consolidation and independent QA — 2026-11-30

## Release status

**PARTIAL VALIDATION — NOT A NATIVE OR ANDROID RELEASE.** This integration preserves the reviewed GitHub sources and confirmed GitLab repairs, implements the dual-platform execution and release gates, and retains both successful and failing evidence. The full driver/body geometry gate fails. Rendered acceptance and two completed provider runs are absent. No APK signer, device performance, or overall functional approval is asserted.

The final source identity is the Git commit containing this document. A candidate PCK, if exported, must carry that actual commit/tree, the engine binary hash, its byte count and SHA-256 in a separate manifest. The PCK digest must not be embedded into its own payload. A local export and boot do not satisfy either provider's full acceptance gate.

## Repository inventory and preservation

The full captured branch-name/SHA lists and comparisons are in `docs/evidence/repository-consolidation-20261130/branch-inventory.json`. Counts describe captured inventories, not a claim that other collaborators stopped working afterwards.

| Repository | Captured baseline | Result |
|---|---:|---|
| `Ullmann27/lumo-godot` | 376 original branches | All 376 names and heads were present identically in the fuller GitLab import. A later capture contains 381 branches including integration work. |
| GitLab project `89650561` | 377 branches | Original GitHub set plus the import verification branch at `143ab4be265c4a22b0be5d0fcedc7de276f0ea9e`. |
| GitLab project `88341388` | 139 branches | Five unique migration branches; 134 names shared with the import. One shared name has an older head, with verified fast-forward ancestry. |

The differing shared branch is `claude/kart-2027-track-kit-20261029`: old head `0225d00e86f9072867fc95f44070116249243826` is the direct parent of import/GitHub head `dcce2a2df9fe8c128711484f1c1c3b2ceb8ae820`. The import has 243 branch names absent from the old repository. This is not evidence that every historical feature branch should be merged: source, asset, dependency and functional conflicts require review.

All five original migration branches remain. Additional `archive/20261130/` refs in the original project were read back and verified against their original commits; identities are recorded in `archive-identity.json`:

| Migration branch suffix | Preserved SHA |
|---|---|
| `lumo-brake-material-candidate-20261130` | `3159f32b18d34bdcd0d54a2b79d20b8130005993` |
| `lumo-feedback-binding-diagnosis-20261130` | `66f715dd6065271b00968922977615455d9db57a` |
| `lumo-fleet-artifact-recovery-20261130` | `f7cfad20f4b24429f87b26f9b8fd42c43fc95b40` |
| `lumo-gitlab-fleet-bootstrap-20261130` | `1c0da7b0e49f30a439105ea3b8ec3a06fe4a698b` |
| `lumo-gitlab-port-20261130` | `835f1d787b9f57f0233e76c2688e624b92820242` |

These archive refs preserve reachability in the existing project. They are not a complete independent offline backup of repository content, LFS, artifacts, issues, secrets or dependencies. **No repository or valuable branch is cleared for deletion.** No existing main branch was overwritten; the changes use additional integration branches, ordinary merges and expected-head checks.

## Integrated source and concurrent work

The integrated graph retains the four requested GitHub heads:

| PR | Exact head | Reviewed integration |
|---|---|---|
| #234 | `7f6c33517f842bb45875c7f04bf6cbf0a6208744` | Apex r3 and physical-loop mine r2 |
| #235 | `6c500991b13e0da993d1d496102a9cf1e46aeb92` | 24 distinct engine voices |
| #236 | `76d7f0ab8996728e294665ef2c9dc3f8b84c6bed` | Production vehicle baseline |
| #237 | `37774696643024204770224b3216c0363b02060a` | Native four-chat integration |

The published integration checkpoint `45f9d4c81e0ccf8a973050c53dac14437af3f36f` has tree `ff0e654f6bd957a8180acc8d62969deda8180678`. It preserves the independent combined branch at `ef7465c350293509194be4f1f747a4dc7ce2f677` and the parallel brake-repair checkpoint `a47b73928f46265ba3e365f7da1089c313d4b20c`, whose complete tree equals the returned repair at `f237d298d5513b1f9bfa56bf0d1d37aad0d43b15`.

Subsequent source-parity work at `c8dd3043cd38568ce7f2692d9eea91e8dbe30e94` was reviewed and merged without discarding either set of developer instructions. Its 24 negative tests passed locally. The inactive geometry investigation and full failing proof at `a62236a4483ee7d919ff8ca8cdf1be1b9020cf2a` were also preserved as history and documentation. Unfinished authoring scripts are inert `.txt` snapshots, not executable product modifications.

Newer unapproved mine r3 and visual experiment branches remain available but were not presented as verified replacements for the exercised r2 physical loop. Historical-source comparisons and shader/visual proposals are not blanket acceptance of all outstanding work.

## Confirmed repairs

### Brake and neon material binding

The original GitLab job [18474844259](https://gitlab.com/continuum-devicce-ai-group1/lumo-godot/-/jobs/18474844259) passed 14 original bodies, 28 LOD assets and 581 production checks, then failed the visible-material verifier with `ValueError: Missing brake or neon mount`. The isolated Nala repair `3159f32b18d34bdcd0d54a2b79d20b8130005993` and [pipeline 3130720450](https://gitlab.com/continuum-devicce-ai-group1/lumo-godot/-/pipelines/3130720450) were reviewed as limited evidence, not fleet acceptance.

The confirmed principle is applied to all 24 designs: use a vehicle-owned brake material with a dark unlit state and a distinct red emissive lit state, while preserving the expected emission energies. A red phase produced 60 failures in ten authored-only designs; the repaired matrix passed 2,479 checks across 24 designs, three LODs and both brake states.

Expected material mounts come from the actual original GLB and its hash. `glider`, `iva_aurora` and `blitz` have a brake lens but no `InsetCyanLens`; the verifier must not invent a nonexistent source neon surface. Existing neon surfaces remain subject to their checks. The 42 prepared Meshy resources received provenance updates without a geometry alteration. The production checks passed 581; Meshy runtime checks passed 3,201.

The rendered review contract now requires schema 4 with 288 feedback images, 144 paired comparisons and 72 rear checks, in addition to the existing 120 standard views. Thirteen verifier tests and the non-rendering plan check passed. **The full image matrix has not been rendered and accepted in this environment.**

### Race-world lifetime

An actual restart/graphics-quality test reproduced ten failures out of 46 checks: the previous race world, vehicle and camera survived into the next entry, and the HUD retained a camera binding. The repair unbinds race services, stops the old motor, removes and frees the old world synchronously and clears the references before constructing the next world.

The same test then passed all 46 checks. Both red and green evidence are retained under `docs/evidence/race-world-lifetime-20261130/`; see `RACE_WORLD_LIFETIME_INTEGRATION_20261130.md`. This establishes the exercised lifecycle behavior, not a device RAM or leak measurement.

## Native validation actually executed

All local runs used Godot `4.6.3.stable.official.7d41c59c4`, binary SHA-256 `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`. Fresh resource import completed without engine errors, including a fresh repetition after the execution environment restarted. The log inventory, hashes, success markers and limitations are retained in `docs/evidence/native-integration-20261130/summary.json`.

| Area | Observed result |
|---|---|
| All 20 courses | Two full completed passes, two laps each, zero resets; second pass after the lifetime repair |
| Apex / Tiefenrausch | Apex r3 exercised; physical-loop mine r2 completed two loops; target x5 span measured within 4.97–5.03 |
| Course contract / record revisions | 1,087 / 324 checks passed |
| Vehicle material matrix | 2,479 checks passed |
| Driver contact positions | Hand, pedal and sole contact tolerances passed; geometry intersections fail separately below |
| Engine samples / music | 302 / 276 checks passed, plus distinct voice and workshop routing checks |
| Engine loop bounds | 80 loops, 240 pitch runs, 720 observed wraps, 82,184 checks with no failures |
| Bauwelt | Actual sandbox tools, fill/copy/mirror/undo/save; Build Defense 162 checks; campaign map 54 |
| LUMO World | World regression 207; Sonnenhafen save 92; Waldheim 223; Sternenstadt 55 |
| Open-world routes | 183 checks of dialogs, missions, cards, saving and re-entry |
| Learning and continuity | Learning world 5,351 checks; profile 24; garage-to-race/PCM/profile persistence 37 |
| Opponent presentation/reference | Reference-rival checks 172; the complete 20-course/three-level driving attempt did not finish |

Counts are scopes of individual tests; they are not summed into a fabricated overall coverage score. Menu/intro routing was inspected through the normal boot and garage paths, including reduced-motion behavior; actual intro frames and full visual quality remain pending. Local tests do not prove Android input dimensions, device thermal behavior, 60 FPS, signing, or the complete UI experience.

### Actual PCK export and corrected start probe

Checkpoint `163efaf251ae962275ad9fa40e7419edb17793fd` produced an actual Android-preset PCK: 479,059,752 bytes, SHA-256 `9a25df7d0f2520e98a3d30048fe0800aa7fa5789f254631d6a8a577a86b8f678`. Export returned zero with no engine errors. All 5,707 native input files (599,166,401 bytes) were subsequently checked against their tracked blob identities and SHA-256 hashes; the complete source tree lists 10,197 tracked files.

The original start harness required `[Lumo] character_ready`, a message emitted by a different controller from the current hub's actual rig adapter. Both an immediate 360-frame exit and a paced 600-frame exit also left the two active Ogg playback streams referenced during forced process shutdown. The red logs are retained; the engine error parser was not relaxed.

The replacement external probe loads the PCK's unchanged configured production main scene, waits for the real router/hub, checks the actual original Lumo through `is_usable()`, all 65 bones, nine required animations and real mesh surfaces. It observes the hub's two actual audio playbacks, calls the already existing soundscape release API, and verifies scene and audio release with weak references before quitting. On the same unchanged PCK it passed 28 checks, reached the hub after 718 ms, and observed complete playback/stream release after eight frames (132 ms), with zero engine errors or leak warnings. The test script lives under the existing excluded `tools/` export scope. This establishes a controlled pack startup and shutdown, not all production exit paths, the full native matrix or Android acceptance.

## Failing and blocked gates

### Product defect: full driver/body geometry

All 648 captures were acquired: 24 designs × nine poses × three LODs. The BVH verifier used the full original 34,320 driver skin triangles against actual visible vehicle geometry. **648 samples and all 24 designs failed, with 2,457 individual violations.** The failures include driver/body and tail/body intersections.

Contact limits passed (maximum hand offset 0.980442 mm, foot offset 0.000537 mm, sole offset 0.004566 mm), and free-tail self-contact counts were zero. These narrower successes do not cancel the body-intersection failures. Source/asset hashes, the compressed full failing log, and per-design/LOD results are in `docs/evidence/kart-driver-clearance-20261130/`.

An isolated authored-hull repair investigation was interrupted before a final GLB, full pose revalidation and rendered comparison. Its partial unit results are not a repaired fleet. No unvalidated hull changes are active in this integration.

### Infrastructure and permissions

* The display server could not bind its local X11 socket (`EPERM`). The attempted sandbox escalation was automatically rejected because sandbox approvals are disabled. Raster feedback, intro images and visual acceptance therefore remain blocked, not passed or classified as product failures.
* The full opponent-driving process received signal 9. The execution environment disconnected shortly afterwards. The cause is unconfirmed; no memory-exhaustion or product-crash diagnosis is asserted.
* GitHub's checkpoint contract run [46370832404](https://github.com/Ullmann27/lumo-godot/actions/runs/46370832404) failed without test steps or logs. It is not a product test result. A previous inspected run had explicit billing/runner non-start evidence; that message is not imputed to every later run without inspection.
* The actual complete-native workflow was subsequently triggered at checkpoint `163efaf251ae962275ad9fa40e7419edb17793fd`: [run 46372950384](https://github.com/Ullmann27/lumo-godot/actions/runs/46372950384). Its plan job `141693795332` failed with `runner_id: 0` and `steps: []`; native execution and acceptance aggregation were skipped. No native product cell ran.
* Authenticated Git connector operations work. Shell Git push credentials are unavailable. Cross-project GitLab commit import was rejected as outside a fork network. Consequently, GitLab's execution commit and the canonical GitHub product commit must be recorded separately; a fresh verified product checkout is required.

The initial course-contract wrapper used the wrong success-marker argument. The underlying test already reported 1,087 checks/zero failures; correcting the invocation passed without changing product code. This was a local harness issue.

## Permanent two-platform standard

`AGENTS.md`, existing developer guidance, `docs/DUAL_PLATFORM_STANDARD.md`, `ci/dual-platform-policy.json` and CI gates enforce GitHub as the source of product development. `.github/workflows/dual-platform-acceptance.yml` executes 48 real native cells extracted from the committed original workflows. A separate mandatory export and isolated PCK boot completes the 49th check. Original logs, source/resource manifests, dependencies, engine identity, provider run IDs and artifact hashes are retained. Tests are not replaced with acceptance-file generation.

`.gitlab/ci/dual-native.yml` prepares an independent fresh checkout/import and the same complete matrix with additional checks. It requires the canonical GitHub SHA and a successful complete GitHub acceptance run. `ci/dual_native/canonical_checkout.py` preserves the distinction between GitLab transport/execution identity and the product checkout identity. The older metadata-only source-parity workflow remains a separate check; its assumption that `CI_COMMIT_SHA` equals the product SHA must not be silently reused for a bootstrap execution commit.

The standby configuration was actually installed in GitLab project `89650561`, additional branch `ci/lumo-native-dual-bootstrap-20261130`, execution commit `bfbfdad302079ef0ed7b91c9f86318b75ed81cc0`, [draft MR !1](https://gitlab.com/continuum-devicce-ai-group1/lumo-godot-import-20261130/-/merge_requests/1). All 16 initial CI/policy/tool files were read back and matched GitHub `4038bb8e3d53d5e823e3016959724150811c075e` by blob identity and SHA-256. The existing main head was unchanged and no second acceptance pipeline was started without the successful first acceptance. A canonical product checkout is still required for actual second-platform execution.

The final native handoff gate requires original, live-verifiable evidence from both providers. Android publishing additionally checks the actual embedded PCK, committed native pin, APK signature identity and build provenance. Missing, altered, replayed or incomplete evidence fails closed. Unit and contract tests exercise these rejection paths. The producer's 42 local contract tests and static review of 48 cells/203 original shell blocks passed; these results do not substitute for running those cells on both providers.

No new paid service or extension was enabled. Build cost limits and runner permissions remain external requirements; this work does not silently purchase capacity or weaken release gates to work around them.

## Other repositories and Android coordination

The permanent standard was actually merged through ordinary non-main integration PRs:

| Project | PR | Merge commit |
|---|---:|---|
| Lumo-Lernen | [561](https://github.com/Ullmann27/lumo-lernen/pull/561) | `ee0fb1d3c5c785d6450e21f26b2d81f03dc1dab5` |
| Imperathen | [225](https://github.com/Ullmann27/imperathen/pull/225) | `75b2eed6e233e38282d21e6da80cfe8a16733b08` |
| device-ai | [878](https://github.com/Ullmann27/device-ai/pull/878) | `bb3870a1373931c007389d41a5365265c56b31c4` |

All 42 changed remote files were read back and matched the reviewed contents. The corresponding provider attempts had no runner steps; no provider acceptance is claimed. Lumo-Lernen's [draft handoff PR 564](https://github.com/Ullmann27/lumo-lernen/pull/564) receives the actual native source/PCK identity and its blocked status. It does not promote an outdated pin or mark an unaccepted PCK as releasable. Its final proof adapter passed 58 local gate tests.

The independent newer Lumo-Lernen GitLab work at `549b9259608bb7b04cacccd65dcbab979bb2467d` remains protected. There is no direct tool for sending messages into another ChatGPT conversation; coordination is recorded in the actual repository handoff. No message to an unseen chat is claimed.

## Required completion before release

Repair the recorded driver/body intersections and re-run all 648 cases and rendered views. Complete opponent-driving, rendered fleet and intro checks. Obtain a successful complete GitHub native run, then execute and verify the exact product SHA in a fresh GitLab environment. Return any newly confirmed GitLab repairs to GitHub and repeat both suites on the corrected shared SHA. Only then may the native handoff and Android signature/provenance gates permit an APK delivery.

The branch inventory and source manifest support ongoing consolidation. They do not constitute an exhaustive functional/dependency sign-off of every historical branch or permission to delete any repository.
