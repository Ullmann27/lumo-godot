# Portable LUMO candidates and actual cloud capacity

This adapter provides an additional place to execute the **existing** native PCK
export and startup minimum. It creates a downloadable test candidate without
claiming complete game acceptance. The only complete native acceptance producer
remains `ci/dual_native`: 48 original executable cells followed by the actual PCK
export/startup cell. GitHub must complete first; the independent GitLab run must
use the exact canonical product commit, tree, resources and reviewed dependencies.
The later existing publish gate still requires both real provider records.

`tools/cloud/lumo_candidate.py` calls `ci/dual_native/aggregate.py`'s
`export_and_boot()` directly. It does not forge either provider's environment or
produce a `game.dual-ci-provenance/v1` acceptance record. The distinct
`game.native-candidate/v1` record always has `release_accepted: false`, includes the
complete committed policy roster with both provider proofs marked `not_supplied`,
and records the exact pack bytes that passed the native minimum. Passing a
candidate to the existing release verifier cannot satisfy its schema or checks.

## One source and one host builder

Use a clean, complete, committed Linux x86_64 checkout with actual Git LFS objects,
Python 3.11 or later, and Git. The requested commit must be its full 40-character
SHA. The adapter refuses an existing import cache, modified source, a missing LFS
resource, an existing export worktree or a reused output directory. It never
deletes an earlier candidate. Immutable engine downloads may be reused after
checksum verification; imported Godot resources may not.

Run these commands from the native checkout after selecting an already authorized
execution environment:

    python3 tools/cloud/lumo_candidate.py doctor
    python3 tools/cloud/install_tools.py
    .native-tools/python/bin/python tools/cloud/lumo_candidate.py pck \
      --commit "$(git rev-parse HEAD)" --output dist/lumo-native-candidate

The installer uses the same reviewed Godot 4.6.3 archive, executable hash and full
version as `ci/dual_native/bootstrap.sh`; it installs no system packages, Android
toolchain or renderer. Missing native libraries remain an infrastructure blocker.
The candidate minimum uses a fresh detached source worktree, real fresh import,
actual Android PCK export and the existing external pack startup probe. That
probe observes the real Hub, usable 65-bone Lumo and controlled audio shutdown.
Engine errors and leaked resources remain failures. The complete driver, track,
render, World, learning, persistence and Android-device checks are not implied.

Successful output contains `lumo3d.pck`, `lumo_game_source.json`, `candidate.json`,
`SHA256SUMS`, and `runtime-proof.zip`. The proof ZIP contains the source inventory,
environment observations, original import/export/boot logs, boot assertions,
actually installed Python/system dependencies and the PCK's checksum.
The large PCK is a separate file. The static index labels the
artifact as a test candidate and explicitly says it is not an APK or a release.

The Android host remains `Ullmann27/lumo-lernen`. Its existing single build path,
reviewed at host commit `485e0cd2634899e494359b5d9bf22f9e018b1b6f`, is:

    LUMO_SPLIT_PER_ABI=1 bash scripts/build_unified_apk.sh \
      --repo "${LUMO_NATIVE_CHECKOUT:?Set the absolute path to the exact native checkout}"

Run that command in a clean host checkout whose native configuration names the
same final native commit. It preserves the existing LUMO package/signing checks
and ARM64/x86_64 outputs. `scripts/portable-android.sh` in that host already offers
`doctor`, `tests`, `godot-tests` and `preview-apk`; do not invent GitLab variables
to invoke its actual-CI-only wrapper. No host signing key or other project's
resource is copied into this repository. A PCK must be validated against the
actual APK member after packaging; a separate earlier export does not establish
the APK's embedded bytes. This native adapter does not authorize APK publication.

## Failure routing and resource evidence

The read-only doctor reports Linux architecture, CPU count, actual filesystem
capacity, available memory and cgroup memory limits when visible. It performs no
cloud API call and no build. The default native reservation is 8 GiB of additional
disk capacity and 4 GiB of process memory. Disk capacity is allocated across
tools/work/output with the committed 1:5:2 weights, then summed once per actual
filesystem device. Already present engine/Python files do not reserve a second
installation footprint. The exact engine hash and version remain mandatory at
execution; file presence in the doctor is not engine verification.

These are conservative reservations, not measured minimum requirements or a
promise that the build fits. A previously successful smaller build must not be
declared impossible solely from a conservative default. The doctor, installer
and PCK command therefore accept explicit positive integer
`--disk-budget-mib` / `--memory-budget-mib` values with a mandatory specific
`--budget-reason`. The report retains both defaults and the selected values. The
candidate binds that environment file by SHA256 and bytes and repeats the
selection in `resource_reservation`. This changes no source, engine, import,
runtime, geometry, signing or full-acceptance requirement. An actual exhaustion,
missing dependency or failed engine test still stops the candidate.

`--work-directory` selects a new unused absolute directory for the existing
exporter's detached worktree and isolated profile. `--tools-directory` selects
the policy-verified engine/Python directory, including its download cache.
`--output` on the PCK command selects the artifact directory; the doctor and
installer use `--candidate-output-directory` to inspect that same location.
These three roots must be separate and may reside on different filesystems.
The doctor follows the actual mount/device for each location and never counts
one filesystem's free bytes twice. It explicitly reports `tmpfs`/`ramfs` storage
and its planned growth because those files consume available RAM during the
build. The additional growth of all RAM-backed filesystems is added once per
actual device to the process memory reservation, then compared with effective
available RAM. Several tmpfs mounts cannot each reuse the same free memory.
The report and candidate retain the process, storage and combined requirement.
Capacities are observed, not preallocated; rerun the doctor after other
jobs or downloads have changed them. The Android toolchain footprint is separate.

The two provider manifests retain their original fixed directories. The existing
exporter rejects candidate-only root overrides on a `github` or `gitlab`
acceptance manifest. In every mode it keeps the same exact engine check, fresh
detached source, rejection of an existing import cache, original source integrity
verification and actual PCK boot. The invoking source checkout must itself be
fresh and clean; relocating build work does not waive that source prerequisite.

For a relocated run, use the same selected options on all three commands. For
example, an operator can choose new sibling paths under an already authorized
build volume, set a reviewed budget and a factual reason, and run:

    python3 tools/cloud/lumo_candidate.py doctor \
      --work-directory "$LUMO_WORK_DIRECTORY" --tools-directory "$LUMO_TOOLS_DIRECTORY" \
      --candidate-output-directory "$LUMO_CANDIDATE_OUTPUT" \
      --disk-budget-mib "$LUMO_DISK_BUDGET_MIB" --memory-budget-mib "$LUMO_MEMORY_BUDGET_MIB" \
      --budget-reason "$LUMO_BUDGET_REASON"
    python3 tools/cloud/install_tools.py \
      --work-directory "$LUMO_WORK_DIRECTORY" --tools-directory "$LUMO_TOOLS_DIRECTORY" \
      --candidate-output-directory "$LUMO_CANDIDATE_OUTPUT" \
      --disk-budget-mib "$LUMO_DISK_BUDGET_MIB" --memory-budget-mib "$LUMO_MEMORY_BUDGET_MIB" \
      --budget-reason "$LUMO_BUDGET_REASON"
    "$LUMO_TOOLS_DIRECTORY/python/bin/python" tools/cloud/lumo_candidate.py pck \
      --commit "$(git rev-parse HEAD)" --output "$LUMO_CANDIDATE_OUTPUT" \
      --work-directory "$LUMO_WORK_DIRECTORY" --tools-directory "$LUMO_TOOLS_DIRECTORY" \
      --disk-budget-mib "$LUMO_DISK_BUDGET_MIB" --memory-budget-mib "$LUMO_MEMORY_BUDGET_MIB" \
      --budget-reason "$LUMO_BUDGET_REASON"

`local-environment-observation.json` is an actual observation from this session.
The doctor returned exit 2 before any engine execution because free disk was below
the configured reservation. The report is a dated snapshot, not a permanent claim
about available workspace capacity.

`relocated-environment-observation.json` records a later read-only probe of
explicitly selected sibling paths under `/run`, with a reasoned 3 GiB disk
reservation. It created no build directory and ran no engine. Its success, if
recorded, means only that the observed capacities met that reservation.

`relocated-memory-observation.json` preserves a subsequent probe with the combined
RAM calculation. It correctly blocked before a build when the selected tmpfs
capacity fit but available memory did not cover process reserve plus file growth.
`memory-test-observation.json` and its original log record the 24 contract tests,
including this failure case and duplicate-device rejection. No engine was run.

Failures preserve their logs and remain separate: disk/memory evidence is a
resource blocker; quota and billing diagnostics are quota blockers; observed
401/403 or credential errors are authentication blockers; DNS and connectivity
errors are network blockers; missing libraries/display permissions are
infrastructure blockers; source mutations are integrity blockers; native script
errors, failed real startup assertions and retained resources are product
failures. Mixed causes are retained; an explicit native or source-integrity
failure takes precedence over an accompanying infrastructure symptom and cannot
be hidden by switching platforms. An unexplained exit 137 stays unclassified instead of being asserted to
be an out-of-memory kill. An alternate environment may address only a demonstrated
environment blocker. It does not turn an existing product failure green.

No command automatically schedules a remote fallback, calls a paid API, modifies
an account plan or spends an unknown budget. A successful resource probe alone
does not establish free provider entitlement. A new runner must execute the
actual minimum; failed or absent evidence is never relabeled as a successful run.

## Render: connected, capacity known, free allowance unverified

The actual read-only account observation is in
`render-account-observation.json`. The accessible workspace has 74 visible
services, of which one is clearly LUMO: `lumo-ai-proxy`, connected to
`Ullmann27/lumo-lernen` on `main`, on a free web instance and Starter build tier.
Its most recent deployment was created and finished on 16 October 2026; a later
metadata update does not prove a new build. This proxy was not changed or reused.
No workflow or clearly identified LUMO build service was present. The other
projects' services and credentials are outside this task.

Official Render documentation checked on 30 November 2026 distinguishes runtime
from build capacity:

| Facility | Documented capacity/cost | Consequence for LUMO |
| --- | --- | --- |
| Free web runtime | 0.1 CPU, 512 MB; 750 free instance hours per workspace/month | Existing proxy is not an Android build machine. |
| Starter build pipeline | 2 CPU, 8 GB RAM; 16 GB build disk; 120-minute build limit | Native PCK candidate is a plausible workload, but its actual peak has not been measured on Render. |
| Included build minutes | Hobby 500/month, Pro 1,000, Scale 5,000; extra minutes can be billed | The actual workspace subscription, remaining minutes, payment method and spend limit are unknown. |
| Render Workflows | Usage billed; even Flex has CPU/memory charges | No Workflow is created or run for the zero-spend task. |

The LUMO host doctor warns of roughly 8 GiB RAM and 20 GiB free build storage.
That is a planning estimate rather than a measured hard minimum. Render's 16 GB
limit therefore requires an actual capacity measurement; it does not by itself
prove either that a full fresh Flutter/NDK/Gradle build fits or that it cannot fit.
The native-only Blueprint does not promise an APK build.

The connected MCP exposes no read endpoint for account billing, remaining build
allowance or spending limits. Browser fallback failed with `Browser runtime
unavailable`. An empty quota-event list is not a remaining-budget certificate.
Accordingly no build, paid Workflow, service deployment or existing resource
mutation was performed by this adapter work.

The root `render.yaml` describes one **new static candidate service**. It has no
paid runtime plan, persistent disk, database, background worker or Workflow;
automatic deployments and previews are off. It uses the common candidate command
and publishes only its output directory. It does not adopt the existing proxy or
the separately documented paid Kart relay under `server/kart_online`.

Blueprint planning is separate from activation. Read the remote committed file,
use `existingResources: create_new` and `autoSync: false`, and keep the first sync
unapproved until actual included quota and a zero-spend boundary have been
verified. Approving the first sync starts a build that can consume metered minutes
despite the static runtime being free. This repository contains no fabricated
account approval or environment flag that claims such verification.

A real unapplied Blueprint plan was subsequently created from the tested
checkpoint `68931cf0a7f379f45558bcf609850c15b6203fb8`:
`exs-dc6ja3u7bikc73el1mog`, sync `exe-dc6ja3u7bikc73el1n7g`.
The provider readback reported `created`, `autoSync: false`, and `resources: []`;
the service inventory stayed at 74 with only the original LUMO proxy. The exact
response is preserved in `render-blueprint-plan.json`. This is configuration
planning, not a deployed service or a build. Before any activation, replan the
reviewed final integration branch and verify account quota and zero-spend limits;
the earlier checkpoint plan is not a current product pin.

## Claude Code cloud compatibility

No authenticated Claude CLI, account entitlement or cloud environment was
available in this session. No Claude run or connection is claimed. Official
documentation describes cloud execution under eligible existing subscriptions,
with usage charged against that subscription rather than a separate VM fee; this
does not establish a free entitlement for this account.

The documented cloud environment has approximate ceilings of 4 vCPU, 16 GB RAM
and 30 GB disk, uses Ubuntu 24.04, and currently includes JDK 21. These are not a
substitute for the doctor result in an actual instance. LUMO's Android host pins
JDK 17, Flutter 3.44.9, Android API/build-tools 36 and NDK 28.2.13676358, so the
default environment is not an already validated Android toolchain.

When an existing, authorized Claude cloud environment is available, push the
reviewed source first, run the same doctor and candidate commands, and use the
existing host builder for an APK. `CLAUDE_CODE_REMOTE=true` is only an environment
label. It supplies no provider acceptance, subscription or cost proof. Configure
dependency network access through the documented environment settings as needed;
do not bypass the sandbox or add a paid AI API dependency. Large toolchain setup
may exceed the recommended short setup-script budget and must be checked before
the build. No separate release pipeline or cloud-specific source fork is needed.

## Required GitHub completion context

`dual-platform-acceptance.yml` now finishes with `acceptance-gate`, using
`if: always()` and all three required predecessors: `plan`, `native`, and
`acceptance-proof`. Only three actual `success` results produce exit 0. Failure,
cancellation, skipped jobs or missing predecessor records explicitly fail. This
prevents a skipped proof job from masquerading as a successful required check.
The separate contract workflow executes small negative tests for this gate and
the adapter. Neither `contract` nor any candidate output substitutes for native
acceptance. Actual branch/ruleset protection must also be applied with the
required administrative permission; committing configuration does not enable it.

## Official references

- [Render build pipeline: compute, disk, timeout and billing](https://render.com/docs/build-pipeline)
- [Render free instances and usage limits](https://render.com/docs/free)
- [Render Workflow limits and usage charges](https://render.com/docs/workflows-limits)
- [Render Blueprint specification](https://render.com/docs/blueprint-spec)
- [Render MCP capabilities and authentication](https://render.com/docs/mcp-server)
- [Render documented build-time environment variables](https://render.com/docs/environment-variables)
- [Claude Code on the web: access and usage](https://code.claude.com/docs/en/claude-code-on-the-web)
- [Claude cloud environment resources and setup](https://code.claude.com/docs/en/cloud-environments)

Read the current docs and actual account observations before activating a cloud
resource. See also `docs/DUAL_PLATFORM_STANDARD.md` and
`docs/engineering/SOURCE_PROVENANCE_CHECKS.md`; source transport must retain the distinction between
the GitLab execution commit and the freshly fetched canonical product commit.
