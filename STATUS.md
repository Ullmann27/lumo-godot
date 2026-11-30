# Ergänzung: verbindlicher Quellen-Vorabcheck · 30.11.2026

Aktuelle Integrationsbasis dieser Ergänzung: `integration/lumo-android-complete-20261130` bei `ef7465c350293509194be4f1f747a4dc7ce2f677`. Vor Fortsetzung den tatsächlichen Remote-Head erneut lesen; laufende parallele Produktintegration erhalten.

Der bestehende GitHub-/GitLab-Standard bleibt maßgeblich. Die zusätzliche Implementierung in `tools/ci/source_parity.py` prüft GitHub-Commit, Tree, Ressourcenquittungen und Quellenidentität; 24 lokale Negativtests sind bestanden. GitHub erhält einen lesenden Metadatenworkflow für Integrations-Pushes, Pull Requests und manuelle Ausführung. Ein passender GitLab-Include ist enthalten.

Dies ist ausschließlich eine technische Standardergänzung. Kein Runtime-Code, Asset, Pin, Versionscode oder Signierschlüssel wird dadurch geändert. Providerläufe und die vollständige neue Produkt-/APK-/Geräteabnahme sind gesondert zu belegen; ein lokaler Vertragstest ist kein Produkt-PASS. Details: `docs/engineering/SOURCE_PROVENANCE_CHECKS.md`.

---

# Lumo 2081: World-Gesamtintegration — 24.11.2026

Die vorhandenen World-Dialoge, sieben Orte, neun Figurenkarten und vier Missionsketten sind mit dem jüngsten Kart-Speicher/Bodenkontakt und den nativen CI-Korrekturen zusammengeführt. Zehn tatsächliche Godot-4.6.3-Prüfungen bestanden; neun davon zählen zusammen 1098 Prüfpunkte, dazu der 65-Knochen-Gangtest. Main unverändert; Android-/APK-Abnahme folgt im Flutter-Integrationszweig.

[Exakter Umfang, Quellenabgleich, Prüfungen und Grenzen](docs/handoffs/LUMO_2081_NATIVE_INTEGRATION_20261124.md).

# Lumo World: Kart beim Ersteintritt sichtbar — 24.11.2026

Folgezweig `grok/lumo-world-kart-20261124` auf PR #226: Ein neues Spiel stellt
das Kart sichtbar 4,2 m vor Lumo auf den Inselweg; **Kart suchen** führt ohne
Fortschritts- oder Speicheränderung zum abgestellten Kart; Nelli, Bruno und
Tilda sind als **Computerfigur** beschriftet und auf der Karte markiert.
Godot 4.6.3: alle zehn World-Regressionen headless bestanden, Renderer-Bilder
unter Xvfb/OpenGL 3. Kein Android-Nachweis.
[Übergabe](docs/handoffs/LUMO_WORLD_FIRST_ENTRY_20261124.md).

# Lumo World: Kart wiederfinden — 24.11.2026

Ein bestätigter Fortsetzungsfehler ist im isolierten Folgefix korrigiert:
Spielerpositionen wurden gespeichert, das Kart hingegen bei jedem Einstieg zum
ursprünglichen Parkplatz zurückgesetzt. Die letzte durch echten Bodenkontakt
bestätigte Kartpose bleibt jetzt erhalten. Die Weltkarte zeigt das Kart und
bietet **Mein Kart zeigen**; bisherige Version-1-Spielstände bleiben lesbar.

**63 lokale Zustands-/Kartenprüfungen bestanden mit Godot 4.7.2.** Die neue
vollständige Szene-Neustart-/Fallprüfung ist ergänzt, aber hier noch nicht
mit den vollständigen Assets ausgeführt. Projektversion Godot 4.6.3, Renderer
und Android/APK sind weiterhin gesondert zu prüfen. Nelli, Bruno, Tilda und
Dorfbewohner sind lokale Spielfiguren; ihre tatsächliche Geräte-Sichtbarkeit
ist durch diesen Speicher-/Kartenfix nicht pauschal bestätigt.

Basis ist `c3f459eca88f659da1a9e4af1c990c804e715528`; Details und konkrete
Fortsetzung: [Übergabe](docs/handoffs/LUMO_WORLD_KART_SAVE_20261124.md).

## Vorheriger Status

# LUMO World — Unterstützung für den gemeinsamen Kandidaten 2070

23.11.2026. Weltkarte, drei Freundepost-Lieferungen und dauerhafte Fußgängerampel sind integriert. Produktcode-Basis ist `51084c8424fcf5c753f3c72ad1503c3c208518eb`; die aktuelle Ergänzung korrigiert ausschließlich den Karten-Testaufbau auf den echten Density-/Safe-Area-Pfad.

Im realen CI bestanden World 169, Freundepost 289, Controller 22 und die 27 tatsächlichen World-Anschlussprüfungen. Der korrigierte Kartenaufbau besteht lokal 149 Prüfungen mit Godot 4.6.3; der vollständige Renderer prüft zusätzlich Bildgröße und mindestens 90 % Kartenbreite. Die endgültige neue Aufnahme muss noch im CI gesichtet werden.

Gemeinsamer Flutter-/APK-Kandidat: [lumo-lernen#539](https://github.com/Ullmann27/lumo-lernen/pull/539), Version 0.14.1+2070. Der maßgebliche finale native Pin steht dort in `config/godot-source.json`; Build, Signatur, installierte Android-Tour und Backup sind verpflichtend. Keine fertige APK oder physische 60-FPS-Freigabe wird allein durch diese Quellen bestätigt. Dieser PR #211 richtet sich ausschließlich an den bestehenden Entwicklungszweig; main bleibt unverändert.

## Frühere Projektaufzeichnungen

# LUMO World — Unterstützung durch drei zusätzliche Agents

23.11.2026. Eigener Zweig `support/logic-world-team-b-20261123`, PR-Ziel `feature/logic-world-20261123`. Neue Karte, Freundepost und dauerhafter Ampelknopf sind angeschlossen. Hauptchat-Basis `9decd8eb59b03f31cdc7b2a33b0703a1e0d9b8c2` ist erhalten. Stand und konkrete Prüfgrenzen: [Team-B-Übergabe](docs/agent-network/TEAM_B_LOGIC_WORLD_20261123.md). Lokale Umgebung fiel aus; abschließende Integration und Android sind noch nicht abgenommen. Der eigenständige Unterstützungs-Prüflauf liegt im Flutter-Repository. Keine Änderung an main.

## Bisherige Projektaufzeichnungen

# Current Native Discovery activation — 2026-11-14

The source checkpoint is `4d2cbb6ea235c7bf519aa5f3873a16f6b177be2b`, tree `4d50f5652b43846516f759be300d9b50a960f692`,
parent `c04078541fa553094d6868454d19e9fe5f5f871c`, on
`integration/lumo-discovery-bd-20261114`. This documentary successor activates
the existing branch-scoped Native workflow; its actual final CI result remains
pending and must be bound to the new activation commit.

One real Actionlint invocation passed on the published V2 workflow. One real
MobileSafeArea headless invocation passed on the same source: **380 checks,
0 failures, 15 controls, 7 minimap layouts and 2 hint transitions**. The run
produced no images. HEAD, tree, the complete index and all 3,683 materialized
tracked source entries/modes remained identical before and after. Generated
UID/import metadata were retained and recorded separately. Complete originals:
[`docs/evidence/native-minimap-v2-headless-20261114`](docs/evidence/native-minimap-v2-headless-20261114/README.md).

The isolated Native job has a 130-minute budget. Its unchanged earlier gates
remain mandatory: 47 Python contracts, four existing headless regressions,
Dream 5/7/2 and Discovery 10/38/2. The additive Village gate requires Economy339,
Scaling42 and rendered Scaling46 with two original 1280×720 images. The new
MobileSafeArea render gate keeps its 420-second limit and requires the original
report, seven layouts, two hint transitions, four preserved SafeArea images
and nine new minimap images, all source-bound and fully decoded.

The full 52-mode/17-image contract and Host budgets are unchanged. The earlier
c040 headless proof remains historical; neither it nor this new headless proof
is Android, renderer, visual-review or physical-device-FPS acceptance.

## Historical status preserved below, byte for byte

# Combined LUMO integration / geometry CI repair

Updated: 2026-11-13. Active Native draft: PR160; Host draft: PR465.
The published Native source 90d34181 connects the current Loop, Village, Puzzle
and Studio followups. Its reported green Kart geometry job contains actual
GDScript parse/compile failures. The temporary fixture omits four existing
transitive dependencies; its last positive grep hides the failing negated
error grep. The exact old workflow block reproduces the false success locally.

The bounded fixture and strict-runner repair passes the actual clean engine
run in 9.697 seconds with all 15 unchanged product dependencies. Five focused
counterchecks and actionlint pass. The subsequent trigger-only change retains
the exact executed engine block. Fresh published CI remains mandatory. An independent final source review
found no blocker and binds the exact repaired source hashes. Original 90d job logs and a separate correction of the earlier
cce false-success interpretation are preserved under
[Auxiliary evidence](docs/evidence/integration-20261113/auxiliary-90d34181/README.md).
The 15 reported green cce workflows are not a clean complete geometry proof.
No product source is being rewritten for this CI correction.

The current Host repairs are separately published as 5d44b479, exact Tree 609c710f.
Its 157 focused methods cover final-scroll observation, SDK37.0 package selection
and the Native Python environment. Existing historical proofs, version, pins
and receipts keep their own scopes. See [CONTINUE.md](CONTINUE.md) for source
identities, original-evidence boundaries and the remaining real Android gates.
Main and producer worktrees remain protected; this integration branch does not
publish an APK or claim physical-device frame rate.

## Preserved earlier action-stage history

The following original notes describe their historical development source.
They do not establish acceptance of the current integration or its CI repair.

# LUMO Kart action and live-stage integration

Updated: 2026-11-12. Development branch: `chatgpt/lumo-action-stage-20261112`.
Review: https://github.com/Ullmann27/lumo-godot/pull/156

## Implemented

- Actual shared driving pace is doubled. The neutral Comet reaches 41 m/s instead of 20.5 m/s; steering, acceleration, braking and jump approaches use the same production powertrain.
- The compatible difficulty ID `pro` is labelled **Extrem**, with stronger opponent racecraft. It is the default for new menu setups; restored setups retain their selection.
- Sonnenhafen has two additional physical ramps. Roadside badger crews warn before throwing a lasso. Dodging, jumping, shield and turbo provide counterplay; holds last at most 0.65 s and affect rivals too.
- A fast kart falling over an open edge stays in that fall until the existing rescue. It cannot be pulled back up by the next guarded road segment.
- Kart menus share one full-screen native 3D stage. Direct race, driver, vehicle, track and difficulty sections retain the existing workshop, fourteen karts, original animated Lumo and saves. Camera fitting uses real model/road points and respects compact layouts.

## Evidence and limits

The combined player route used real touch/drag input: two laps, eight jumps and landings, two inverted loops, all sixteen checkpoints, one lasso catch, three dodges and no reset in 98.516667 simulated seconds. Six opponent fields completed all thirty two-lap drives, with 120 lasso crossings, 21 catches, no rescues, failed loops or stalls. These are engine simulation measurements, not device frame-rate measurements.

Lasso rules, production lifecycle, new ramp flights and the corrected physics fixtures have separate source-scoped logs. The new menu has 354 headless production touch/layout/road-framing assertions across four surfaces. The existing eleven-density production check exposed and drove corrections to portrait framing and the safe-area list height. The 412x915 landing font raster was separately corrected to use physical font sizes with a unit-scale parent. Actual-renderer CI is a separate required gate; headless output is not a substitute for screenshots.

Review of the first actual render artifacts revealed a capture-fixture error: the desktop scene's `_ready()` reset every requested window to 1280x720. Those earlier portrait-named PNGs therefore prove landscape rendering only. The capture now resizes after startup, checks the physical window and verifies every saved PNG's actual dimensions. The earlier artifacts remain traceable and are not presented as portrait evidence. The compact 640x320 touch/customization path now passes 181 assertions, and the complete two-lap saved-race flow passes with 16 ordered gates, two in-race reopenings and exactly one reward. Actual renders remain a required separate gate before APK delivery.

See `docs/handoffs/LUMO_COMBINED_DRIVE_20261112.md`, `docs/development/LUMO_ACTION_REVIEW_20261112.md`, `docs/development/LUMO_PACE_COMPATIBILITY_20261112.md` and `docs/evidence/kart-spatial-20261112/`.

The companion Flutter work is on `chatgpt/lumo-spielewelt-stage-20261112` in `Ullmann27/lumo-lernen`. The full Android build must pin the exact published native commit, pass its emulator/update gates and verify its signing certificate and APK digest before delivery. No physical Fold7 or sustained 60 FPS claim is made here.

Main is unchanged. This development branch is not itself an APK release.
