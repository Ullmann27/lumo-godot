# Native QA on GitLab

## Current-source return to GitHub — 2026-11-30

This port is returned from GitLab project 88341388, commit
`de96b9c41b0110db76a7d1fb31acf72bd2df4a0a`, to the leading GitHub integration.
`port_origin.json` records the original Git blobs and SHA-256 values for all
38 preserved input files. The original recipe manifest, 29 workflow fixture
bytes, 243 source step bindings, engine pins and four historical image sources
remain unchanged.

The active root entry includes both the original full native pipeline and the
existing `dual-platform-source-provenance` precheck. Every product job requires
the fresh source artifact and the original port/source preflight. The preflight
and runner require the actual `CI_COMMIT_SHA` to match the clean checkout and
the independently checked GitHub tree in the same project's current pipeline.
A prior pipeline receipt, missing source check, different commit with the same
tree, modified checkout or foreign repository cannot select the product.

The manifest's historical `product_commit` and `product_tree` now identify the
origin of the preserved QA recipes only. The runner records them separately as
`recipe_source_commit` and `recipe_source_tree`. The detached product and Fleet
harness worktrees, `GITHUB_SHA`, output records and any explicit public-source
fetch use the verified **current CI commit**. The original bootstrap entry is
also guarded; it cannot fetch the historical product under a newer CI receipt.

The current workflow bytes must still match every preserved workflow/step
binding before the thirty native jobs can start. At GitHub base
`8bb33fd06775b6bc00445ed3f3fa9c0c24631140`, 16 of the 29 workflow blobs differ.
This return is therefore a draft with a real blocking preflight. The differences
require review and an explicit complete recipe rebind; the runner must not use
older product sources or silently rewrite hashes to obtain a green result.
See `current_workflow_comparison.json` for the exact 29-way comparison.

Local contract checks passed 16/16, including 142 parsed Bash blocks, 98 actual
error-gate subprocess fixtures, stale/foreign source rejection and a real Git
same-tree/different-commit negative control. No Godot download, import, renderer,
thirty-job product run, PCK, Android APK or device acceptance was performed by
these fixtures. The new small GitHub workflow tests only this port contract.

## Historical port description, preserved for audit

The following original description concerns the GitLab migration revision and
its then-pinned product. Its historical product selection is superseded by the
current-source rules above; original QA algorithms, budgets and limits remain.

This port executes the 29 native QA workflows associated with product commit
`67ba1b0e516bb685dbbb84350f180715a0213077`, tree
`c024d3dda9eaa544533066826fdef3d4319f159e`. The lifecycle workflow has two
matrix variants, so the complete GitLab configuration contains 30 required QA
jobs plus a small port-contract/source preflight job. The other 66 workflow
files remain part of the original repository and are inventoried in `jobs.json`;
they are not represented as newly passed checks.

## Two explicit entry points

The normal `.gitlab-ci.yml` includes `/.gitlab/ci/native-full.yml`. It requires
the pinned product and all four historical comparison commits to be present
in the GitLab repository. The first, inexpensive job checks this before any
of the 30 QA jobs installs Godot or imports assets. An incomplete GitLab import
fails that source preflight. There is no automatic fallback to another host.

For a clearly labelled execution experiment before the repository import is
finished, use a separate branch whose `.gitlab-ci.yml` is exactly:

```yaml
include:
  - local: /.gitlab-ci.bootstrap.yml
```

The bootstrap configuration runs the same port-contract tests, followed by
one complete Fleet job. That job fetches the public GitHub repository at the
exact pinned product commit, checks its tree, and records
`product_source_provider: github_public_bootstrap` and the GitHub source URL.
The execution provider is GitLab. A passing bootstrap is not evidence that
the GitLab repository has been migrated.

Both entry points permit only explicit GitLab `api` or `web` pipeline starts.
A branch push does not start these jobs. No pipeline-variable override,
GitHub credential, GitLab push permission, publication token, or automatic
release creation is required. The authenticated maintainer can start the
chosen branch using the normal GitLab pipeline API or UI. Existing main
branches need not change.

## Files and contracts

| File | Purpose |
| --- | --- |
| `.gitlab/ci/native-full.yml` | All 30 required QA jobs, with the original execution budgets and additional setup/upload headroom |
| `.gitlab-ci.bootstrap.yml` | Explicit public-source Fleet experiment, separate from repository migration |
| `.gitlab/ci/native-common.yml` | Ubuntu 24.04 jobs, exact tool setup, proof uploads and JUnit reports |
| `ci/native/jobs.json` | Exact workflow Git blobs, SHA256 values, source step hashes, matrix expansion and inventory |
| `ci/native/workflows/*.yml.txt` | The 29 byte-identical original workflow fixtures used to verify the port independently of the active entry point |
| `ci/native/bootstrap.sh` | Required packages, isolated Python environment, hash-verified Godot archive/binary/version |
| `ci/native/run_native.py` | Isolated source checkouts, explicit provider adaptations, execution, failure status and proof collection |
| `ci/native/test_native_port.py` | Real Bash, process, timeout, source-integrity, worktree and artifact fixtures |

The runner reads the actual workflow file from the pinned product checkout
and verifies both its Git blob and SHA256 before parsing it. Every original
run block is separately bound to its SHA256. The retained blocks execute in
their original order, in separate Bash processes with `-e -o pipefail`.
All original PASS markers, assertions, resource probes, image comparisons,
and source-integrity checks remain in those blocks.

Provider adaptations are explicit and included in each job's result:

* GitHub checkout actions become detached local Git worktrees at the pinned
  product commit. The Fleet production checkout and its sparse capture
  harness remain separate. Both source revisions are recorded.
* Godot/download/cache and display-install steps are supplied by the common
  verified tool bootstrap. Only the engine ZIP is shared through a cache;
  imported `.godot` data is never shared between jobs.
* `GITHUB_WORKSPACE` and `RUNNER_TEMP` are compatibility path inputs for the
  unchanged existing probes. Proof metadata explicitly identifies GitLab
  as the execution provider and distinguishes the source provider.
* Four historical picture comparisons fetch their unchanged SHA pins from
  the checked-out local repository history, avoiding a new GitHub repo
  dependency during the full GitLab run.
* Existing `pip --user` flags are removed only where an isolated Python
  environment supplies the same pinned package. Explicit Pillow versions
  remain unchanged in the corresponding steps.
* Fourteen historical `! grep` error gates become explicit conditionals.
  Their existing patterns are retained and Godot's script, parser, compiler,
  shader and general `ERROR:` markers are added. A readable clean log is the
  only success case; matches and missing/unreadable logs fail.
* GitHub artifact uploads become a checksummed GitLab proof ZIP and JUnit
  report. The water-review job's optional GitHub release write is replaced
  by the existing private job artifact containing the same PNG/JSON files.
  That publication operation was not a QA test.

Unsupported workflow expressions or executable conditions fail closed.
There is no `allow_failure`, renderer substitution, skipped contract,
positive raw-body-hash gate, or altered production script in this port.

## Runtime and rendering coverage

The Meshy runtime job retains the four fresh import cells, schema-2 body
binding, diagnostic raw hashes, actual Cinema RED/GREEN and 11 negative
cases, the nine-driver/27-GLB roster validation, production/fleet/mechanics
regressions, and immutable asset checks. The historical raw body fingerprint
may differ within the already verified schema-2 quantization contract; the
source-pinned original matrix runner decides that contract, not this adapter.

Fleet retains all 24 stock designs, 120 ordinary vehicle captures and 168
additional brake-state captures, plus the three empty backgrounds. The
original verifier requires a real GL Compatibility renderer, a non-headless
display, exact source hashes, fixed cameras/poses, geometry and LOD coverage,
actual visible vehicle rasters and the brake-light raster contract. Xvfb and
Mesa provide an actual OpenGL context. A Dummy renderer cannot satisfy these
requirements. The runner also records a successful `glxinfo -B` from Xvfb
before any job that requires real rendering.

Darkride, Video, Stage 2, audio, physics, geometry, driving, Bauwelt, coastline,
rail and all other active workflow probes remain separate required jobs.
The native standalone `build.yml` is inventoried as historical build tooling;
its Android APK/emulator and release flow are not misrepresented as part of
these 30 QA jobs. The Flutter host delivery port owns the APK build and real
PCK/tour checks.

## Tool and source requirements

The GitLab target is project `88341388`,
`continuum-devicce-ai-group1/lumo-godot`. The runner rejects another project ID.
Ubuntu 24.04 Docker jobs need package-download access, ordinary local X11
sockets, enough memory for the actual Godot imports, and adequate disk space
for the full source, imported assets, historical baseline worktrees and
proofs. No privileged container, `/dev/kvm`, or hardware GPU is required for
the native software-GL images. This does not establish Android emulator
availability or Android frame-rate performance.

The engine is exactly `4.6.3.stable.official.7d41c59c4`:

* Archive SHA256: `d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3`
* Binary SHA256: `f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3`

All cache hits are rehashed. The actual installed Mesa/Xvfb/Python package
versions are retained as job evidence. The public engine release download is
still obtained from the official Godot GitHub release; the source provider
selection only governs the Lumo product repository.

Historical source commits needed for the four original comparisons:

* `ea69d122c7c36d0b4b5ffaab388321ddb0931967`
* `5c657c2780d3497f412f22a54e9559b332c2cbba`
* `38b3e4890cc0a4b5f70dfdb7a5d523274aa5d647`
* `b8f464d946f73d9b88458bf223f1b83db3975a1a`

## Failure handling, evidence and compute budget

Each original workflow execution retains its own complete time budget. Each
normal GitLab job reserves another ten minutes for setup and artifact upload;
the largest job timeout is 55 minutes. The source-bootstrap Fleet job has
45 minutes to include the additional public fetch. Individual original
command timeouts remain present. A process timeout terminates its process
group and fails the job.

Assertions and proof-size checks run in the main job script. `after_script`
only preserves interrupted logs and writes a failed/incomplete result if
the main runner never completed. It cannot turn a failure into a pass.
Artifacts use `when: always`, but an infrastructure termination or hard job
timeout can still prevent upload; the separate execution deadline and
headroom reduce that risk rather than claiming to eliminate it.

`native-proof/<job>/proof.zip` contains the original selected logs and images,
executed step scripts, adaptation records, source bindings, source-integrity
results and per-file checksums. `result.json` gives the final result and ZIP
hash. `junit.xml` exposes the actual run-step results in GitLab. No Git
credentials, repository metadata, engine binary or `.godot` cache is selected
as a proof artifact. The archive has a conservative 900 MB size gate, below
the documented GitLab.com 1 GB compressed artifact limit. A larger required
proof fails clearly and requires a separately reviewed private transport.

Thirty independent full-source jobs can consume substantial compute time;
they intentionally retain their actual fresh-import behavior. Only the
verified engine archive is reused. The GitLab group's reported quota is
400 compute minutes and its remaining balance has not been established.
This port does not change quotas or billing. Use the separate single-Fleet
bootstrap first when the immediate question is real renderer feasibility.

## Local validation and remaining acceptance

The delivered local validation ran 10 tests, parsed 142 actual adapted Bash
blocks, exercised 98 positive/negative error-gate cases, and reported zero
failures. It also exercised subprocess nonzero exits, pipeline failures,
timeouts, exact workflow binding rejection, source changes and renames,
fresh bare-fetch production/harness worktrees, real ZIP checksums and empty
required artifacts. Four YAML files and nine CI shell commands were parsed.

These are provider-port checks. No Godot import, new fleet image, GitLab
server-side CI lint, complete GitLab QA pipeline or APK acceptance is claimed
by those local results. The first actual GitLab pipeline must supply those
execution results. Original local validation logs and the machine-readable
report accompany the handoff.

Official references used for provider semantics:

* https://docs.gitlab.com/ci/yaml/
* https://docs.gitlab.com/ci/jobs/job_artifacts/
* https://docs.gitlab.com/ci/variables/predefined_variables/
* https://docs.gitlab.com/user/gitlab_com/
