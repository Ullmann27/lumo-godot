# Dauerhafter GitHub-/GitLab-Standard

## Zweck

GitHub bleibt die führende Quelle. GitLab wiederholt die Abnahme desselben Commits in einer neuen Umgebung. Unterschiedliche Servernamen beheben keine Produktfehler; unabhängige Import-, Renderer-, Laufzeit- und Artefaktprüfungen liefern die zusätzliche Evidenz.

`ci/dual-platform-policy.json` enthält den verbindlichen Prüfumfang und die erlaubten Repository-Zuordnungen. Das Schema `game.dual-ci-provenance/v1` bindet Quellcommit und Tree, einen vollständigen Dateibestand samt SHA256, Ressourcen, Abhängigkeiten, reale CI-Läufe, frische Checkouts/Importe, Enginebinärdatei und alle ausgeführten Checks. Die Policy selbst wird als `plan_sha256` gebunden. Eine leere, reduzierte, übersprungene oder nur behauptete Checkliste wird abgewiesen.

## Werkzeuge

```bash
python3 tools/verify_dual_platform_provenance.py check-policy --policy ci/dual-platform-policy.json
python3 tools/verify_dual_platform_provenance.py snapshot --policy ci/dual-platform-policy.json --repository-root . --output-directory /tmp/lumo-source-proof
python3 tools/verify_dual_platform_provenance.py verify --policy ci/dual-platform-policy.json --github /tmp/github-proof/provenance.json --gitlab /tmp/gitlab-proof/provenance.json --output /tmp/dual-platform-acceptance.json
```

`snapshot` läuft vor Import/Generierung am sauberen vollständigen Checkout. Die Ausgabe liegt außerhalb des Quellbaums. Unmaterialisierte LFS-Dateien, nicht dokumentierte Submodule, veränderte getrackte Dateien und zusätzliche ungetrackte Eingaben führen zum Abbruch. Das vollständige Dateimanifest wird als `source-files.json` mit den Prüfartefakten aufbewahrt.

`verify` prüft die tatsächlichen Belegdateien und PCK-/APK-Bytes und liest anschließend die Laufzustände über die offiziellen GitHub-/GitLab-APIs erneut. Es gibt keine Offline-Freigabe. Nicht erreichbare/private Provider-APIs bleiben ein Zugriffsblocker; vorhandene `GITHUB_TOKEN`, `GITLAB_TOKEN` oder `CI_JOB_TOKEN` können verwendet werden. Tokens werden nicht protokolliert oder in Belege aufgenommen. APKs werden zusätzlich durch das installierte `apksigner` und den unabhängig festgestellten Zertifikatsfingerprint geprüft.

## Ablauf

1. Neue Reparaturen im GitHub-Integrationszweig zusammenführen und alle Ressourcen/Abhängigkeiten vervollständigen.
2. Dedizierte vollständige GitHub-Abnahme am exakten Commit ausführen; interne PCK-/APK-Kandidaten dürfen für echte Tests gebaut werden.
3. Git-Objekte und denselben unveränderten Commit nach GitLab übertragen. Existierende Repositories, Branches und GitLab-Reparaturen sichern; niemals `push --force` oder `push --mirror` zur Bereinigung benutzen.
4. GitLab-Abnahme erst nach erfolgreicher GitHub-Abnahme neu starten; keine `.godot`-Importcaches vom ersten Lauf übernehmen. Zusätzliche Diagnoseläufe dürfen früher stattfinden, sind keine Freigabe.
5. Providerbelege herunterladen, Checksummen und Pfade unverändert aufbewahren und den abschließenden Gate-Aufruf ausführen.
6. LUMO-Lernen bindet genau den freigegebenen Commit/PCK und hält APK-Signatur, Versionscode, installierbare ABI, Profilmigration und Android-Tour gesondert nachweisbar.

## Ergebnisklassen

- **Produktfehler:** gleicher vollständiger Source, tatsächlich gestartete Prüfung, reproduzierter Fehler in Code/Ressourcen/Verhalten.
- **Bedingter Fehler:** Unterschied hängt nachweislich an Renderer, Importreihenfolge, CPU-/GPU-Ressourcen, Engine oder Paketstand. Umgebung und reproduzierbarer Auslöser gehören in den Beleg.
- **Infrastruktur/Zugriff:** Billing-Lock, Runner fehlt, Quelle nicht geladen, Berechtigung verweigert, Netzwerk/Quota oder Importumgebung unvollständig. Nicht zu einem Codefehler umetikettieren und nicht als bestanden zählen.
- **Offen:** noch nicht ausgeführte komplette Prüfung, fehlendes Artefakt oder fehlender Gerätestest. Eine isoliert grüne Nala-Reparatur bleibt ein isoliertes Ergebnis.

## Einführungsstand dieses Changes

Die automatischen Policy-/Provenienz-Gates und ihre Negativtests sind implementiert. Sie erzeugen selbst keine Godot-, Fahrzeug-, Strecken-, Android- oder Performancefreigabe. Der gesamte aktuelle Integrationscommit muss die Pflichtprüfungen in den echten Providerumgebungen erst ausführen und vollständige Belege liefern. Die alten Migrationsworkflows mit festen historischen Pins bleiben unverändert als historische Diagnose erhalten; sie sind kein Ersatz für die Abnahme des neuen Commits.

Ein endgültiger Freigabebeleg wird ausschließlich nach bestandenem Live-Providervergleich geschrieben. Ein fehlender oder negativer Befund hält die Auslieferungsfreigabe geschlossen.


## Technische Veröffentlichungssperre

Der vorhandene `build.yml`-Ablauf ruft vor beiden Veröffentlichungen (`softprops/action-gh-release` und GitHub Pages) zwingend `tools/require_native_release.py` auf. Er lädt die originalen Belege anhand der expliziten GitHub-Run-, GitLab-Pipeline- und Projekt-ID. Nach der doppelten Abnahme müssen der tatsächlich veröffentlichte PCK und der im tatsächlichen APK enthaltene `assets/lumo3d.pck` bytegleich zu einem der akzeptierten PCKs sein. Die tatsächliche APK-Signatur wird erneut gegen das Zertifikat aus dem zuvor SHA-geprüften bestehenden Keystore geprüft. Vorhandene interne Kandidaten bleiben für Tests baubar; ohne Belege ist Veröffentlichung gesperrt.

Privater GitLab-Artefaktzugriff kann einen bereits eingerichteten lesenden `LUMO_GITLAB_READ_TOKEN` erfordern. Dieser Change legt keine Tokens an und erweitert keine Kontorechte. Fehlender Zugriff blockiert die Freigabe. Das ist kein Produktfehler. Das ursprüngliche Signiermaterial bleibt an seinem bestehenden Ort.

## Ergänzender Quellen-Vorabcheck

[Technische Einbindung und Wahrheitsgrenzen](engineering/SOURCE_PROVENANCE_CHECKS.md): `tools/ci/source_parity.py` ergänzt den unveränderten gemeinsamen Abnahmevertrag um unabhängigen GitHub-Commit-/Tree-Readback und prüfbare Ressourcenquittungen. Sein Metadatenjob ist keine Produkt- oder APK-Abnahme; bestehende finale Gates bleiben erforderlich.

## Vollständig ausführbarer nativer Prüflauf

### Bindung und Pflichtumfang

`.github/workflows/dual-platform-acceptance.yml` erzeugt die erste vollständige Prüfung. `ci/dual_native/plan.json` bindet 48 echte native Zellen aus den aktuellen Workflowdateien; der anschließende Check `pck-export-boot` ergibt 49 Pflichtprüfungen. Der Plan enthält die ursprünglichen 30 GitLab-Portzellen, alle sechs eigentlichen Reference-Ausführungen einschließlich der immer ausgeführten Fahrerprüfung, aktuelle World-/Bauwelt-/Lern- und Menüprüfungen sowie reale Material-, Speicher-/Audio-, Profil-, Race-Lifetime-, Gebiets- und Introprüfungen. Der Introtest verlangt vier tatsächlich dekodierte Filmframes. Der Materialrastervertrag verlangt Schema 4 mit 288 Bildern für alle 24 Designs; die ursprünglichen 14 GLB-/LOD-Familienprüfungen bleiben erhalten.

Vor Ausführung werden die aktuellen Workflowblobs und jeder Originalblock mit SHA256 gebunden. Der portable Runner erhält sämtliche Testblöcke. Nur ausdrücklich geprüfte Installations-/Provideranpassungen und die Umleitung alter Screenshotveröffentlichung in private Jobartefakte sind zulässig. Unbekannte Aktionen, mutierende historische Recovery-Jobs oder unaufgelöste Providerkontexte stoppen die Ausführung. Eine Änderung der Quellen erfordert einen neuen führenden Commit und beide Prüfungen erneut.

Jede Zelle verwendet einen neuen detached Worktree mit vollständigen Ressourcen, die binär und anhand des Archivs geprüfte Godot-Version 4.6.3, ein neues Benutzerprofil und einen frischen vollständigen Import. Es wird kein `.godot`-Cache zwischen Zellen oder Anbietern geteilt. Bildprüfungen benötigen einen nachgewiesenen Xvfb-/Mesa-Kontext; ein fehlendes Display ist ein Infrastrukturfehler und erlaubt kein Überspringen. Direkt nach dem sauberen Import werden erzeugte UID-/Import-Sidecars und aus getrackten GLBs stammende Bilder einzeln inventarisiert. Nur unverändert beobachtete Importderivate bleiben erlaubt; Autorquellen, HEAD und Tree müssen unverändert bleiben.

### Zweite Umgebung und genaue Commitzuordnung

Die neue `.gitlab-ci.yml` lädt den vollständigen nativen Include. Eine API-/Webpipeline benötigt `LUMO_PRODUCT_COMMIT` und `LUMO_GITHUB_ACCEPTANCE_RUN`. Vor dem frischen kanonischen Clone prüft der GitLab-Runner den tatsächlich abgeschlossenen erfolgreichen ersten GitHub-Lauf auf genau diesem Produktcommit. Vorhandener lesender `LUMO_GITHUB_READ_TOKEN` ist nur für privat unzugängliche Quellen nötig. Signierschlüssel werden nicht übertragen.

Die ausdrückliche Policyoption `gitlab_source_transport: fresh-canonical-checkout` erlaubt dabei einen separaten GitLab-Ausführungscommit. `source.commit`/`source.tree` benennen den tatsächlichen kanonischen Produktcheckout; `environment.execution_commit`/`execution_tree` benennen die unabhängige GitLab-CI-Revision. Live-Pipelinevariablen, Ausführungscommit und Original-Proof-Job werden später erneut geprüft. Das ist keine behauptete Repository-Spiegelung. Andere Policies behalten ohne diese Option den identischen Repository-SHA-Vertrag. Die ergänzende Source-Parity-Prüfung wird entsprechend den Hinweisen in `docs/engineering/SOURCE_PROVENANCE_CHECKS.md` behandelt.

Beide Anbieter verwenden Ubuntu-24.04-Container. Die vollständigen installierten Paket- und Python-Versionen werden je Zelle erfasst und als `build-dependencies.json` gebunden. Abweichende installierte Buildabhängigkeiten verhindern die gemeinsame Abnahme und müssen konkret aufgelöst werden.

### Originalbelege und tatsächlicher PCK-Export

Die vollständigen Originalprotokolle, Bilder und JSON-Belege bleiben je nativer Zelle in ihrem gesonderten Providerartefakt `proof.zip` erhalten. Der Aggregator prüft diese Archive und ihre einzelnen Dateien vollständig gegen die gespeicherten Hashes. Das abschließende kompakte `dual-platform-proof`-Archiv bettet diese umfangreichen Roharchive nicht nochmals ein: Es enthält deren Prüfsummen und Ergebnis-/Dateimanifeste, die Source- und Abhängigkeitsinventare sowie den tatsächlichen PCK. Die originalen Einzelartefakte bleiben zusätzlich bis zu ihrer Provider-Ablauffrist erhalten.

Erst nach allen 48 bestandenen Zellen importiert der Aggregator nochmals einen frischen Worktree, exportiert den tatsächlichen Android-PCK und bootet genau seine Bytes aus einem leeren Verzeichnis. Die externe, durch den vorhandenen `tools/*`-Filter vom Produktexport ausgeschlossene Probe `tools/ci/native_pck_boot_probe.gd` lädt unverändert die konfigurierte Hauptszene. Sie prüft die tatsächlich erreichte Router-Route, den nutzbaren Hub-Lumo, seine 65 Knochen, neun Animationen und vorhandenen Meshflächen und laufende Spielzimmer-Atmosphäre ohne Hintergrundmusik im Hub. Die echte Puzzle-Kachel muss anschließend getrennte laufende Musik- und Atmosphärenwiedergaben starten. Zum kontrollierten Testende ruft sie das bereits vorhandene `release_audio()` auf und beobachtet die tatsächliche Freigabe von Szene, Wiedergaben und Streams über begrenzte Drain-Frames. Ihr vollständiges JSON und sämtliche Engineausgaben werden ausgewertet; insbesondere bleiben Fehler und ObjectDB-/Ressourcenlecks trotz Exit 0 sperrend. Der alte `character_ready`-Print gehört einem anderen Controller und wird für diesen Hub nicht verlangt. Der reproduzierte Fehler und die enge Harnesskorrektur sind unter [native-pck-boot-20261130](evidence/native-pck-boot-20261130/README.md) belegt. Eine abgeschlossene Einzelanbieterprüfung bezeichnet sich noch nicht als doppelte Freigabe.

### Separater abschließender Handoff

Nach erfolgreichem GitLab-Ende wird `.github/workflows/dual-platform-publish.yml` auf demselben kanonischen Commit mit `github_acceptance_run`, `gitlab_acceptance_pipeline` und `gitlab_acceptance_project` gestartet. Dieser dritte Lauf liest die beiden abgeschlossenen Providerzustände und originalen Archive erneut, prüft zeitliche Reihenfolge, Quellen-/Ressourcen-/Abhängigkeitsidentität sowie sämtliche Pflichtprüfungen und übernimmt ein tatsächlich geprüftes GitHub-PCK. Er baut keinen ungeprüften Ersatzpack.

Die Android-Übergabe enthält `lumo_game.pck`, `lumo_game_source.json`, `godot-acceptance.json`, `native-dual-platform-policy.json`, `DUAL_PLATFORM_ACCEPTANCE.json` und `SHA256SUMS`. Der Vertrag `game.native-handoff/v1` benennt den kanonischen Sourcecommit und beide vollständigen Läufe. Die Source-JSON-Datei liegt später neben der PCK in der Host-APK; ihre tatsächliche PCK-Prüfsumme wird nicht selbstreferenziell in den Pack eingebettet. Der Host prüft seine tatsächlichen `assets/lumo_game.pck`/`assets/lumo_game_source.json`, Originalsignatur und Gerätefunktion gesondert. Native PCK-Abnahme ist keine APK- oder Geräte-Performancefreigabe.

Der bestehende Standalone-Veröffentlichungsweg in `build.yml` bleibt durch `require_native_release.py` an das tatsächlich eingebettete `assets/lumo3d.pck` und den policygebundenen Originalsignierer gekoppelt. Ein fehlender abgeschlossener Anbieterbeleg, Billing-/Runnerblocker oder tatsächlicher Produktfehler hält beide Auslieferungswege geschlossen. Implementierte Producer und grüne Vertrags-Negativtests allein behaupten keinen erfolgten vollständigen Anbieter- oder Renderlauf.
