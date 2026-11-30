# Actual native CI observation: bd7f66

This is a read-only observation of canonical product commit `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`, tree `878d95dc966481adec9500482b057a6ba2e3e234`. It adds no product or test changes and requests no run.

## GitHub

[Complete native GitHub acceptance, run 46391739772](https://github.com/Ullmann27/lumo-godot/actions/runs/46391739772) was triggered by the real branch push on 2026-11-30 at 2026-11-30T09:34:02Z. It finished with failure at 2026-11-30T09:34:07Z. Both `plan` and the always-scheduled `acceptance-gate` had runner ID 0 and no steps. `native` and `acceptance-proof` were skipped. The run has zero artifacts. Official public check-run annotations for both failed jobs report: **The job was not started because your account is locked due to a billing issue.**

The GitHub connector did not expose the check-run annotation endpoint. A small read-only request to the official public GitHub REST endpoint obtained the actual message; it did not use or print credentials. The result is an infrastructure/billing block, with no executed native product checks. It supplies neither a product failure diagnosis nor a successful full acceptance.

## GitLab standby

[Draft MR1](https://gitlab.com/continuum-devicce-ai-group1/lumo-godot-import-20261130/-/merge_requests/1) remains on execution commit `bfbfdad302079ef0ed7b91c9f86318b75ed81cc0` in project89650561. The branch has no pipelines in the observed list. Its existing 48-cell matrix and final PCK check remain intact. `.gitlab/ci/dual-native.yml` and `ci/dual_native/canonical_checkout.py` were read in full and compared byte-for-byte with canonical bd7f66: both match. The 48-job plan is unchanged from ca9fbef.

There is **no file containing a hardcoded product commit to replace**. The single explicit product pin is pipeline variable `LUMO_PRODUCT_COMMIT`. The eventual value for this candidate is `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`. The second required variable, `LUMO_GITHUB_ACCEPTANCE_RUN`, must identify an actually completed successful full native GitHub run on that exact commit. The observed failed run 46391739772 does not satisfy it and must not be supplied as a success. No variable or branch was changed; no pipeline was started.

On a future eligible execution, the existing bootstrap independently validates that first run, creates a fresh detached checkout of the exact canonical GitHub product commit, pulls its LFS resources, and verifies the product identity. It records the separate GitLab execution commit/tree. The execution SHA is not a claim that the canonical product SHA has been mirrored into GitLab's repository.

The separate Draft MR2 at `781f9b04c99b0f273967bb8e0f0011a3c6949e47` was also read. It contains a metadata-only source equality precheck using `CI_COMMIT_SHA`; it does not replace the 48+PCK harness and was not merged into it. Its observed merge-request pipeline3131190614 was skipped.

## Limits

The small disk observation is a momentary capacity reading, not a reservation or a successful build. No engine, APK, renderer, installation or gameplay run was performed during this audit. Local candidates remain subject to their own complete source, packaging, signature and runtime records; they do not change the missing dual-provider acceptance.
