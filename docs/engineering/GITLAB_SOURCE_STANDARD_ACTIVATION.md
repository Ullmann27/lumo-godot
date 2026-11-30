# GitLab source-standard activation

## Authority and exact scope

GitHub remains the development authority. The complete original standard, policy,
source recorder, release verifier and their tests originate at native commit
`8bb33fd06775b6bc00445ed3f3fa9c0c24631140`
(tree `6d487baf422d991624b52b76ea15eade7d10a09f`).

The three import-project connection files are developed first on the separate
GitHub branch `governance/native-gitlab-source-standard-20261130`. They are
`.gitlab-ci.yml`, `config/dual-platform-import.json` and this document. They do not
change the frozen native product pin used by Android candidate 2108.

The private GitLab import project is `89650561`,
`continuum-devicce-ai-group1/lumo-godot-import-20261130`. Its isolated branch
`governance/source-standard-20261130` starts from the inspected existing
`d54b6bb4ffe796032ebcb5b7be4f1ff454c2893f`. Only twelve original standard/CI/checker
files plus the three connection files are added. Existing runtime code, assets,
CLAUDE.md, CODEX_START.md, other branches and main are preserved.

The twelve copied original paths are:

- `AGENTS.md`
- `docs/DUAL_PLATFORM_STANDARD.md`
- `docs/engineering/SOURCE_PROVENANCE_CHECKS.md`
- `config/dual-platform.json`
- `ci/dual-platform-policy.json`
- `tools/verify_dual_platform_provenance.py`
- `tools/require_native_release.py`
- `tools/tests/test_dual_platform_provenance.py`
- `tools/tests/test_native_release_guard.py`
- `tools/ci/source_parity.py`
- `tools/ci/test_source_parity.py`
- `.gitlab/ci/dual-platform-provenance.yml`

Each original file is copied byte-for-byte from the GitHub product pin. The target
had no AGENTS.md or root GitLab CI before this additive activation.

## Correct project identity

The original `config/dual-platform.json` stays bound to original project
`88341388` and its original path. The new `config/dual-platform-import.json`
changes only the GitLab project ID/path to the private import project. The CI
passes this import mapping explicitly; it does not silently reinterpret the old
project.

The existing final policy already permits both exact ID/path pairs. The final
verifier validates the selected project ID, its corresponding pipeline URL and
the live provider evidence. No policy, source equality, artifact or release
condition is weakened.

## Executable limited check

Root CI includes the original source-provenance job, assigning it the normal
`test` stage because a pipeline consisting only of `.pre`/`.post` does not run.
The job performs policy validation, the existing 23 provenance tests, five
release-guard tests and 24 source-parity tests, then checks the source metadata
against GitHub.

The pipeline is explicitly limited to manually/API initiated runs of the isolated
import-project branch. Pushes do not start it. The activation commit uses
`[skip ci]`; no pipeline or heavy native/Android build is started by activation.
No paid resource is enabled.

The source check still uses `--expected-sha "$CI_COMMIT_SHA" --verify-github`.
The actual GitLab commit must exist as the identical original commit on GitHub
and have the identical tree. A GitLab-only activation commit must fail this
comparison. There is no fallback to an older or merely similar source tree.

## Boundaries that remain open

At activation preparation, the full final native commit
`8bb33fd06775b6bc00445ed3f3fa9c0c24631140` was not available in the private GitLab
import (the API returned `404 Commit Not Found`). Adding these fifteen files is
**not** a complete native mirror and must not be represented as one. Product
resources from 8bb are not copied by this change.

`metadata-only` reports neither materialized external resources nor game, PCK,
APK, signing, renderer, Android installation/update, save, backup or lifecycle
acceptance. The existing `game.dual-ci-provenance/v1` complete release gate
remains mandatory. A source-only pass would not replace it.

Before delivery: transfer the exact complete leading GitHub revision and resources
through an authorized transport, perform both independent real acceptance runs,
return any confirmed fixes to GitHub, then repeat both on the corrected common
revision. Quota, runner and permission failures stay infrastructure blockers.

## References

- Leading source: https://github.com/Ullmann27/lumo-godot/tree/8bb33fd06775b6bc00445ed3f3fa9c0c24631140
- Import project: https://gitlab.com/continuum-devicce-ai-group1/lumo-godot-import-20261130
- GitLab special-stage behavior: https://docs.gitlab.com/ci/yaml/#pre
- Full standard: `docs/DUAL_PLATFORM_STANDARD.md`
- Source precheck limits: `docs/engineering/SOURCE_PROVENANCE_CHECKS.md`
