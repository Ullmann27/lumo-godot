# Render Blueprint branch semantics review

Observed: 2026-11-30 10:16:25 UTC. No Render service, sync approval or build was created or started by this review.

The current [official Blueprint reference](https://render.com/docs/blueprint-spec#branch) distinguishes two omitted-`branch` cases. A service in the same repository as its Blueprint inherits the Blueprint branch. A service from a different repository instead uses that repository's default branch. Therefore omission of `services[].branch` does not by itself imply a main-branch fallback here.

The actual saved preparation in `ci/cloud/render-blueprint-plan.json` confirms the same behavior:

- Blueprint `exs-dc6ja3u7bikc73el1mog`, sync `exe-dc6ja3u7bikc73el1n7g`.
- Blueprint repository and planned service `repoUrl`: `https://github.com/Ullmann27/lumo-godot`.
- Blueprint branch and actual `CreateService.action.branch`: `checkpoint/lumo-cloud-20261130`.
- Planned source commit: `68931cf0a7f379f45558bcf609850c15b6203fb8`.
- `autoSync:false`, `autoDeployTrigger:off`, resources empty, approved false, compute_started false.

Consequently the suspected main-branch mismatch is not present in this recorded plan and no unsupported YAML correction was made. The preparation remains on its older reviewed source; it is not the new bd7 candidate, and it must be replanned on the final intended branch/source before any future approval. Actual included allowance and zero-spend protection remain unverified, so this documentation does not authorize or assert a free Render build.
