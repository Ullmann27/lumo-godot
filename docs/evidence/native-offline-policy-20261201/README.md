# Native candidate: fixed offline transports and neutral manual ghosts

Task LUMO-20261201-NATIVE-OFFLINE, base a21a8b3013bd5b114dc1bf81823d93bb8013fd1a / tree160d98d121087a8d193ca628890f404bc6d27fb4. Product source changes are limited to the ten exact paths in source-patch-manifest.json. The reconstructed source-only tree is 0cb7a538ba06562a68ec19e916b06e9f7423658c. Assets, models, scenes, protocol algorithms, project/export settings, versions, signing and the 49-provider policy remain unchanged.

## Problem and implementation

Old host preferences could activate online/LAN adapters. The Internet adapter could load or create a persistent account identity and reconnect a previously registered user. This candidate has no complete child-account consent/deletion release path. The candidate therefore fixes ONLINE_ALLOWED=false and LAN_ALLOWED=false in an immutable native source policy. Launch dictionaries, old preferences, the existing loopback test field and direct API calls cannot enable either transport.

Guards execute before identity configuration, alias storage, WebSocket creation, LAN address enumeration, ENet server/client construction, sending/polling and direct online/LAN UI setup. The original protocol/physics/ghost algorithms remain in source. No runtime, environment, CLI, preference or test override can enable the shipped transport policy.

Offline racing, local best runs, deliberate local ghost import and explicit file sharing are retained. The duel adapter ignores old playerName values. The actual export independently forces the neutral driver name Freund in its encoded payload, filename and chooser title, even when an old in-memory player_name field is injected. The original permission, codec validation, route, time and saved-frame behaviour remain. Android chooser presentation and actual target-device delivery are separate unexecuted tests; the narrow native proof uses a declared local fake host to capture exactly the production bridge payload.

## Executed RED/GREEN and existing checks

The complete original source/assets and the exact Godot4.6.3 binary were used in an owned temporary test overlay. The original input checkout, a21 PCK and candidate files were not edited. Only the exact scoped files in the original producer worktree were temporarily replaced, then the original six files were restored byte-for-byte and the two new files removed. Both actual source and producer worktree were clean afterwards.

- Original safe local-only preconditions: five checks, three actual failures: unexpected identity-file creation, account-key creation, and preservation of the profile name for sharing. No transport method was called after these preconditions failed. Exit1, 0.965737s.
- Patched actual methods: 34 checks, zero failures, exit0, 0.715312s. This includes direct Internet/LAN APIs, valid injected endpoints and account fields, the old loopback field, direct race UI setup, legacy enabled host/router options, original best-run codec export, deliberate bridge sharing, neutral metadata/title/filename, preserved imported ghost, denied sharing without permission and unchanged saved frames.
- Existing Discovery verifier: the original221-case suite had one error because two static run_godot_probe.py identity literals were stale. Independent review confirms that helper's committed change only expands failure diagnostics. The two fixed identities now match that exact unchanged helper. All24 original Discovery positive/negative cases pass; no assertion, identity requirement or helper body was loosened.
- The new policy regression is registered in the existing tools/validate_project.sh with its existing120s timeout, required PASS marker and unchanged engine-error guard. Bash syntax and all4 original shell-gate counterexamples pass. The full validator has not passed on this revision.
- The existing full GhostDuel scene test now requires Freund instead of the obsolete export expectation Lena. No other gameplay, five-centimetre path, format, track-version, permission, reward or persistence assertion changes. That complete scene test is not claimed executed here.

The first new test attempt had an early-preload/autoload compile failure and timed out. Its raw log and failure receipt are preserved. Only the subsequent late-load corrected test is counted as the valid RED/GREEN proof. The actual-method source overlay tree f574f9b3967ac2a6adac3443e2af031829c7f93b differs from the final source-only tree only by the two later validator/expectation additions. The seven runtime/policy/checker files and method test stayed unchanged after their successful execution.

## Existing positive network tests remain explicit

The original kart_online_two_process.py and kart_online_scene_probe.py, their GDScript clients/scenes, kart_lan_two_process.sh, kart_lan_two_process_test.gd, kart_lan_race_regression.gd and kart_lan_entry_layout_regression.gd remain unchanged. They intentionally require active network transports and cannot certify a shipped candidate whose transports are fixed off. The online two-process harness also copies only its historical session/client files, so it does not yet include the new policy dependency. None was silently skipped, relabelled as successful or weakened in this change.

The actual prepare.bind_jobs mapping confirms .github/workflows/kart-action-20261123.yml is outside the48 source cells in plan.json; pck-export-boot remains the49th cell. The required full-project-and-continuity cell invokes the unchanged original additional-checks.yml, which now reaches the new mandatory policy test through validate_project.sh. The49-provider roster and source/provider acceptance conditions are unchanged.

A future positive legacy-protocol run needs a separately reviewed, explicitly test-only source fixture that contains the full dependency closure and records its distinct test-source identity. It must not be a preference, command-line or environment escape in the product. The unchanged product must independently keep passing all fixed-off negative cases. No such enabled test fixture or successful network-protocol run is claimed in this checkpoint.

## Independent review and remaining release work

A separate agent verified all eight original patch file identities, then the two small validator/expectation additions. It found no additional concrete defect in this scope. Its reports are included; it did not run another engine or approve the full product.

The previous a21 PCK was actually exported, persisted and fully back-downloaded, but cannot contain this new policy. Its distinct durable evidence checkpoint is39cbaf5d04da5b694be8674992267b6bbe42d5f4. A fresh original candidate producer run on this new source is required, followed by new affected full native checks, both complete provider runs, Android package integration, device tests and store acceptance. All remain explicit; this is a source fix, not a released or fully accepted application.
