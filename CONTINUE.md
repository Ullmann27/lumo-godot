# Ergänzung: verbindlicher Quellen-Vorabcheck · 30.11.2026

Aktuelle Integrationsbasis dieser Ergänzung: `integration/lumo-android-complete-20261130` bei `ef7465c350293509194be4f1f747a4dc7ce2f677`. Vor Fortsetzung den tatsächlichen Remote-Head erneut lesen; laufende parallele Produktintegration erhalten.

Der bestehende GitHub-/GitLab-Standard bleibt maßgeblich. Die zusätzliche Implementierung in `tools/ci/source_parity.py` prüft GitHub-Commit, Tree, Ressourcenquittungen und Quellenidentität; 24 lokale Negativtests sind bestanden. GitHub erhält einen lesenden Metadatenworkflow für Integrations-Pushes, Pull Requests und manuelle Ausführung. Ein passender GitLab-Include ist enthalten.

Dies ist ausschließlich eine technische Standardergänzung. Kein Runtime-Code, Asset, Pin, Versionscode oder Signierschlüssel wird dadurch geändert. Providerläufe und die vollständige neue Produkt-/APK-/Geräteabnahme sind gesondert zu belegen; ein lokaler Vertragstest ist kein Produkt-PASS. Details: `docs/engineering/SOURCE_PROVENANCE_CHECKS.md`.

---

# Lumo 2081: World-Gesamtintegration — 24.11.2026

Die vorhandenen World-Dialoge, sieben Orte, neun Figurenkarten und vier Missionsketten sind mit dem jüngsten Kart-Speicher/Bodenkontakt und den nativen CI-Korrekturen zusammengeführt. Zehn tatsächliche Godot-4.6.3-Prüfungen bestanden; neun davon zählen zusammen 1098 Prüfpunkte, dazu der 65-Knochen-Gangtest. Main unverändert; Android-/APK-Abnahme folgt im Flutter-Integrationszweig.

[Exakter Umfang, Quellenabgleich, Prüfungen und Grenzen](docs/handoffs/LUMO_2081_NATIVE_INTEGRATION_20261124.md).

# Lumo World: Ersteintritt und Kart-Führung — 24.11.2026

Basis PR #226 (`6e25e43d`). Als nächstes: Draft-PR prüfen, danach den
lumo-lernen-Pin auf den geprüften Commit setzen und den Android-Rundgang mit
Ersteintritt, Kart suchen, Parken und Wiedereintritt fahren.
[Übergabe](docs/handoffs/LUMO_WORLD_FIRST_ENTRY_20261124.md).

# Lumo World: Kart-Fortsetzung — 24.11.2026

Der begrenzte Folgefix auf `fix/world-kart-save-20261124` basiert auf
`c3f459eca88f659da1a9e4af1c990c804e715528`. Er speichert die letzte tatsächlich
geerdete Kartpose im vorhandenen Version-1-Weltstand und zeigt den aktuellen
Kartstandort mit **Mein Kart zeigen** auf der Weltkarte. Alte Weltstände bleiben
lesbar; eine Pause während eines Sturzes überschreibt weder die letzte sichere
Kartpose noch den sicheren Fußpunkt.

Lokal ausgeführt: **63 Zustands-/Kartenprüfungen mit Godot 4.7.2**, einschließlich
echter JSON-Dateien und Kartkarten-Klicks bei vier Fensterbreiten.
`git diff --check` ist sauber. Der erweiterte Produktionsszenen-Test enthält
Parken mit echtem Bodenkontakt, Speichern, Neustart, Einsteigen und frühes Fallen.
Dieser vollständige Test ist hier noch nicht ausgeführt; keine Renderer-,
Godot-4.6.3-, APK- oder Android-Gerätefreigabe wird behauptet.

Als nächstes den erweiterten `scripts/tests/lumo_world_device_regression.gd`
mit vollständigen Assets und Godot 4.6.3 ausführen, tatsächliche Kart-/NPC-Bilder
nach dem normalen Wiedereinstieg sichten und danach den Android-Kandidaten auf
diesen geprüften Native-Stand binden. Noch keine Änderung am Flutter-Pin oder
an main. Befund und Prüfgrenzen:
[World-Kart-Übergabe](docs/handoffs/LUMO_WORLD_KART_SAVE_20261124.md).

## Vorherige Fortsetzungsnotizen

# LUMO World — Unterstützung für den gemeinsamen Kandidaten 2070

23.11.2026. Weltkarte, drei Freundepost-Lieferungen und dauerhafte Fußgängerampel sind integriert. Produktcode-Basis ist `51084c8424fcf5c753f3c72ad1503c3c208518eb`; die aktuelle Ergänzung korrigiert ausschließlich den Karten-Testaufbau auf den echten Density-/Safe-Area-Pfad.

Im realen CI bestanden World 169, Freundepost 289, Controller 22 und die 27 tatsächlichen World-Anschlussprüfungen. Der korrigierte Kartenaufbau besteht lokal 149 Prüfungen mit Godot 4.6.3; der vollständige Renderer prüft zusätzlich Bildgröße und mindestens 90 % Kartenbreite. Die endgültige neue Aufnahme muss noch im CI gesichtet werden.

Gemeinsamer Flutter-/APK-Kandidat: [lumo-lernen#539](https://github.com/Ullmann27/lumo-lernen/pull/539), Version 0.14.1+2070. Der maßgebliche finale native Pin steht dort in `config/godot-source.json`; Build, Signatur, installierte Android-Tour und Backup sind verpflichtend. Keine fertige APK oder physische 60-FPS-Freigabe wird allein durch diese Quellen bestätigt. Dieser PR #211 richtet sich ausschließlich an den bestehenden Entwicklungszweig; main bleibt unverändert.

## Frühere Projektaufzeichnungen

# LUMO World — Unterstützung durch drei zusätzliche Agents

23.11.2026. Eigener Zweig `support/logic-world-team-b-20261123`, PR-Ziel `feature/logic-world-20261123`. Neue Karte, Freundepost und dauerhafter Ampelknopf sind angeschlossen. Hauptchat-Basis `9decd8eb59b03f31cdc7b2a33b0703a1e0d9b8c2` ist erhalten. Stand und konkrete Prüfgrenzen: [Team-B-Übergabe](docs/agent-network/TEAM_B_LOGIC_WORLD_20261123.md). Lokale Umgebung fiel aus; abschließende Integration und Android sind noch nicht abgenommen. Der eigenständige Unterstützungs-Prüflauf liegt im Flutter-Repository. Keine Änderung an main.

## Bisherige Projektaufzeichnungen

# Continue the Native Village and Minimap V2 activation

Checkpoint: `4d2cbb6ea235c7bf519aa5f3873a16f6b177be2b`; tree `4d50f5652b43846516f759be300d9b50a960f692`;
branch `integration/lumo-discovery-bd-20261114`. The activation commit changes
only documentation and original evidence. Its workflow and runtime blobs are
identical to the checked source checkpoint.

Completed exactly once on that checkpoint: Actionlint exit 0 and
`MOBILE_SAFE_AREA_PASS checks=380 failures=0 controls=15 images=0 scope=platform_boundary_fixture`.
The original report also records seven layouts and two hint transitions. The
unchanged strict runner used its 420-second deadline and completed in
19.881693733999782 seconds. All 3,683 tracked entries and the complete Git index
were unchanged. Retained c040 import caches are documented; no new import or
local renderer pass is asserted.

Next, observe the existing `discovery-native-acceptance` job on the exact
activation commit. Preserve the complete API/job/artefact originals and source
stamps, then check its existing 47 Python contracts, four old headless modes,
Dream5/7/2, Discovery10/38/2, Village339/42/46 plus two images, and the additional
MobileSafeArea render report with its four old and nine new images. An early
PASS or an older c300 result cannot replace those fresh final-source originals.
No hidden retry or automatic acceptance is authorized by these notes.

The current source/evidence checkpoint is under
`docs/evidence/native-village-minimap2-v2-20261114/`. The exact local validation
originals, invocations and source/index inventories are under
`docs/evidence/native-minimap-v2-headless-20261114/`. The two Producer Minimap blobs remain
`83b3b6b548cffa2790c582e061a74e37bbfcf356` and
`6c58c08b8c47a7bf7c957c448b88474a984b9509`; the checked workflow blob is
`a806855cf51ab7f63b14163596488fc1d3746dc1`.

Root owns activation, Host pin and release actions. This document supplies no
Android, FPS, visual-review or full52 acceptance, and changes no existing
52/17 checks or Host deadlines.

## Historical continuation notes preserved below, byte for byte

# Continue the combined LUMO 2019 integration

Active drafts are Native PR160 and Host PR465. The published parent of this geometry-repair checkpoint is `90d34181409c15d1b1ad3a6a9643539453155c1d`, Tree
`9b407d61633a6421dc47b6858e6a6fb3fa60bea5`, with local twin 64202e88.
Root repaired a concrete auxiliary CI defect on the isolated branch
`integration/lumo-geometry-gate-20261113`. Only root stages, commits and moves
its own checkpoint/integration refs with expected-SHA leases. Main, live Host
PR461 and producer dirty worktrees remain protected.

## Concrete geometry gate defect and narrow repair

Kart geometry run 43483977367/job 132087436119 reports GitHub SUCCESS and the
expected passed marker, but its original log contains real parse/compile
errors. Its actual PR-merge checkout 40ae7b7d has exactly the 90d tree. The full
checkout is intact; only the hand-copied temporary fixture is incomplete.
The local original workflow block also returns Exit0 with 11 parse/compile
errors and the passed marker, with 1,404 bound source files unchanged.

The source closure needs four additional existing files: PlatformPose,
TeacherPose, BodySpacePose and the transitive StudioClips script. The bounded
repair copies those original sources and uses the existing strict probe
runner for the actual import and regression, keeping the 120-second budget
and original required marker. No product source requires alteration.
The original false-success evidence and its historical correction are retained
under `docs/evidence/integration-20261113/auxiliary-90d34181/`.
The repaired actual fixture passes in 9.697 seconds with no engine errors or
exit leaks, the original marker and all 15 exact product files. Five focused
synthetic counterchecks pass on the final workflow; actionlint exits 0. The
later addition of existing Cinema/Shader filters under pull_request preserves
the real engine block byte-for-byte, SHA256
`6b5b934915eed9f36b1d86d9a49fa44ae943dd61c07089be7717a8f05e4acbd8`.
No additional engine run is claimed for that trigger-only change. Full original
red/green logs and both source snapshots remain under
`docs/evidence/integration-20261113/kart-geometry-workflow-repair/`.
The independent final source review binds 18 relevant original and repaired
sources and found no blocker for this bounded integration. It is preserved
under `kart-geometry-workflow-repair/source-review/`, with review SHA256
`b1829702fafb2f57026f1e57e4179e708aa20f2a85f2d87f77b8556e5a9c00ae`.
The published repair still needs its own real CI before complete acceptance.

## Historical correction is part of the handoff

The complete original cce geometry job 132054800257, run 43474541227, has the
same parse/compile errors and positive marker. Its PR-merge checkout dd021859
has the exact cce Tree8409. The previous report of thirteen green auxiliary
workflows describes GitHub API states, not a valid clean geometry pass.
The original cce pack and its manifest 59ae219c remain unchanged; a separate
correction is included with the new 90d originals. No historical run was rerun.

The previous cce Nextgen bundle 14064293493 remains independently source-bound:
174,014, 246 bytes, SHA256
`4e2eb984edc779175d85bea77555a42146d9c39a443654fd2d6a5dbc573b780d`.
Its frozen Host4098 contract has 41 Core pairs, 24 Studio images, four Village
images and six Touch pairs/32 images. Root viewed five Graphics and four
Village originals from that source. These partial proofs retain their exact
source and cannot approve 90d or the geometry-repaired successor. Earlier 4f
checkpoints similarly retain their original evidence scopes; green status
alone must not be extrapolated to an error-free complete validation.

## Connected product and acceptance work

90d already connects the published Loop, full Village, Puzzle PR165 and
standalone Studio PR158 followups while preserving build-goal and HUD repairs.
The Puzzle product change hides obsolete menu Controls and queues their
removal without breaking ancestry during input-release traversal. Its actual
local headless checks passed 720 menu, 1,103 expansion and 4,558 rotation assertions
without engine errors; 688 bound source files were unchanged. A headless
capture request fails without PNG or PASS. Producer renderer proof remains
separately attributed under `docs/evidence/puzzle-menu-followup-20261113/`.

The shared Native/Host contract requires 43 Core pairs, 24 Studio images, four
Village images, six fixed Puzzle-menu images and six Touch pairs/32 images.
The menu frames cover 960x540 and 640x360 across rotation menu, rotation play
and classic play. Current Village and Puzzle frames each need a separate
actual review in addition to nine module families and three Touch groups.
The standalone Studio runner retains its nine original modes and adds the
two Puzzle modes. Its 18 focused runner contracts pass; the affected Host
scene/Graphics set passed 76 methods. Those synthetic tests do not prove an
actual renderer or Android execution.

The current 90d Graphics run 43483977529 completed all three jobs successfully;
its three original archives and all complete logs are preserved. Root directly
opened all five selected current originals: wide/portrait Home, Winterlandmark,
Crystal-Landmark and Drift-Release. The final five-image review has SHA256
`1783699114d664a7ed1851688c7eec0e6ea30546ddedee3422972f1633d2c520`.
The compact original Graphics pack and complete pixel/archive identity indices
are under `docs/evidence/integration-20261113/graphics-90d34181/`. Large original
ZIP/PNG payloads are not duplicated in that metadata/log pack. This Graphics
result remains 90d-bound and is not complete Native acceptance.

The 90d Nextgen run 43483977169 has now completed all eight jobs with GitHub
SUCCESS. Its original bundle 14069131343 has 176,564,239 bytes and SHA256
`744949fb597d7a7f9442db0cee16740f241adcee3c515f6fd4154ebd2dec6800`;
the frozen 43 verifier and release binding are being completed separately.
Root directly opened all six current Puzzle menu images. Their exact source
catalog and bounded review are in `puzzle-menu-90d-review/`. At 640x360 the menu
scrolls vertically and the toolbar horizontally; the last menu item is partly
below the current viewport. Static images do not prove natural scroll gestures
or simultaneous visibility of all controls. No 90d review is transferred to the
new geometry-repaired source.

## Host connection and next exact-source gate

The current separate Host checkpoint is
`5d44b479c2e73a5a5977777f0f94394c084c0e8d`, Tree
`609c710fde1298f5503784ca6615b895c138b081`, on its own checkpoint branch.
It connects the exact final-scroll observation patch, real API37 SDK-package
selector and absolute Native Python Venv. 157 focused methods and both workflow
lints pass. The previous Host2fa checkpoint retains its full 434 Script and 794
Android-QA results. Historical immutable-Git APK expectations and the additive
2017-to-2020 wrapper are connected; the actual 2020 release pin stays unapproved.

Host PR465 remains at E5 until the final Native source passes its own complete
Nextgen, Graphics and auxiliary gates. Root must inspect that source's original
images before recording both current Host receipts and updating all three 2019
Native identities atomically. Then publish the exact Host tree with expected
E5 lease and observe actual ARM64/x86 builds, API35/API37, APK/PCK/signature
identities and the real 2017-to-2019 install-in-place update. The integration
branch does not publish an APK. No unattended background automation is enabled.

## Historical inherited 2018 handoff

The following notes describe the earlier release branch, not the active
integration source or current acceptance state.

Use the actual current remote head of PR #157 on `chatgpt/lumo-nextgen-20261113`. Its verified base is PR #156 at `1d5c5cb45a323228f627ec529e6ff1ddd86f1c57`. Older main and previous October branches are not the current integration source. Companion host PR: Ullmann27/lumo-lernen#461.

1. Preserve this shared working tree. Source was secured through connector GitData commits because CLI push has no working authentication. Do not run the old autosave watcher, reset, clean or switch branches. Read current PR heads and use expected-SHA ref updates; local base HEAD does not describe the dirty integrated source.
2. Production scope now includes seven native learning concepts with original-Lumo teaching gestures; precise Jump touch/physics and three expeditions; free-build transforms/exploration plus a separate settlement economy and fair AI; the real Cards room backed by the existing Dart rules; spatial garage and child-scoped track goals; and a twelve-stage Rhythm tour. Module reports describe limits and actual tests. No complete AAA or entire master-request acceptance is claimed.
3. Preserve all previous speed, opponents, loop/ramp/action and save checks. The new workflow runs the full old gameplay/action/2014/technical-art gates plus tools/validate_nextgen.sh. Independent failures still produce images, but the overall result must remain FAIL if any probe fails.
4. Actual d66aaebf CI passed but its learning art needed correction. Actual 096c9d20 CI yielded 75 new-scene PNGs and 23/25 new gates passing, with real GPU texture-lifetime failures and an additional legacy Lasso resource-exit failure. Do not call those failed runs release evidence. Subsequent code corrects teaching labels/clipping, city recovery, audio lifetime, garage silhouette and room batching. These changes need new exact-source renderer evidence.
5. Inspect actual production captures across phone, Fold and landscape, including all learning phases, Cards hands, the settlement relocation dialog and Rhythm controls. No generated illustration, prior-source screenshot or headless pass substitutes for current visual review. Record original PNG hashes with the host review tool only after the full native CI is green.
6. The final accepted native commit is then pinned by the host for 0.13.6+2018. Preserve historical release pins, original assets and existing child projects. The prepared host pipeline performs actual APK build, Android surfaces and lifecycle, existing game tour and a real 2017-to-2018 upgrade. Publish the immutable ARM64 candidate only after those checks; never merge main without the owner's release approval.

The CI X11/Mesa renderer is available. The local shell cannot access the desktop X socket; headless tests are real logic tests only. No physical Galaxy Z Fold7 is attached, so 60 FPS, thermals and Android17 touch latency remain unmeasured on the target device.
