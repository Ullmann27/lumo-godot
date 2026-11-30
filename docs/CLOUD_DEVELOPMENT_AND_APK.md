# LUMO: gemeinsame Cloud-Entwicklung und APK-Produktion

Stand der eingeführten Strategie: 30. November 2026. Ausführbare Konfiguration und beobachteter Plattformstatus sind getrennt zu betrachten. Dieses Dokument erteilt keine Produktfreigabe.

## 1. Zuständigkeit und Quellen

GitHub `Ullmann27/lumo-godot` führt die native Entwicklung. Die gemeinsame Laufzeit enthält LUMO Kart, LUMO World, Bauwelt und die bestehenden Lern-/Spielmodule. Der Android-Host gehört zu `Ullmann27/lumo-lernen`. Andere Projekte des Kontoinhabers sind keine Quelle für Programmcode, Modelle, private Assets oder Schlüssel. Bereits installierte allgemeine Werkzeuge dürfen nach Versionsprüfung verwendet werden.

Die ursprünglichen GitLab-Arbeiten bleiben in `continuum-devicce-ai-group1/lumo-godot` (`88341388`) erhalten. Der vollständigere Import `continuum-devicce-ai-group1/lumo-godot-import-20261130` (`89650561`) bleibt ebenfalls bestehen. Das neue Auftragsintegrationsziel ist `integration/lumo-geometry-cloud-20261130`. Die bisherigen Konsolidierungs-, Diagnose- und Migrationszweige werden nicht gelöscht oder zurückgesetzt.

Vor Änderungen Remote-Heads, offene PRs/MRs und tatsächliche Dateien lesen. Commit-Nachrichten, Dateinamen und README-Zusagen sind keine Produktbelege. Neue Änderungen erfolgen in isolierten Zweigen. Der Hauptzweig wird erst über einen nachvollziehbaren PR mit den erforderlichen vollständigen Nachweisen aktualisiert.

## 2. Verlustfreier Git-Transport

`tools/ci/git_transport.py` hat einen lesenden Standardmodus. Er prüft einen vollständigen erwarteten GitHub-SHA und inventarisiert alle sichtbaren Heads/Tags beider Ziele. `--apply` führt ausschließlich einen regulären Push des expliziten Integrationszweiges aus. Vorher entsteht im zwingend neuen `--backup-directory` ein vollständiges Git-Bundle aller sichtbaren GitLab-Heads und Tags. `git fsck`, Referenzabgleich und `git bundle verify` in einem leeren Repository prüfen diesen Sicherungsumfang.

Das Werkzeug verweigert Hauptzweigänderungen, Fremdprojekte, Ref-Injektionen, einen inzwischen geänderten Quellstand, einen parallel veränderten Zielzweig und nicht vorwärts integrierbare Historien. Es gibt weder Force-Push noch Mirror-Push, Prune, Zweiglöschung oder durch Datei-APIs neu erzeugte Ersatzcommits. LFS-Zeiger und Submodule im zu übertragenden Produktbaum blockieren den Transport, bis ihr eigener nachweisbarer Übertragungsweg vorhanden ist.

Authentifizierung erfolgt über ein bereits projektspezifisch eingerichtetes Git-Credential-Verfahren. Tokens werden nicht in URL, Repository oder Quittung geschrieben. Ein MCP-Zugriff auf Dateien ist kein Beleg für Git-Push-Berechtigung. Eine GitLab-Ausführungs-SHA, die über einen API-Dateiport entstanden ist, wird getrennt von der kanonischen Produkt-SHA geführt.

Das Git-Bundle sichert Git-Objekte; externe Produktionsarchive, LFS-Speicher und Unterrepositories sind dadurch nicht vollständig gesichert. Die Sicherung berechtigt ausdrücklich zu keiner Repository-Löschung. Bestätigte GitLab-Reparaturen werden zunächst über ihren vollständigen Diff und einen isolierten GitHub-PR zurückgeführt. Anschließend folgt ein neuer gemeinsamer Prüfstand. Keine bidirektionalen automatischen Spiegel einrichten.

## 3. Qualitäts- und Kandidatenpfade

| Pfad | Zweck | Ergebnis |
| --- | --- | --- |
| `.github/workflows/dual-platform-acceptance.yml` | Erste vollständige native Prüfung | Alle ursprünglichen nativen Zellen, tatsächlicher Export und Boot, abschließendes `acceptance-gate` |
| `.gitlab/ci/dual-native.yml` | Zweite vollständige Prüfung nach erfolgreicher erster Instanz | Frischer Checkout/Import desselben kanonischen GitHub-Commits und zusätzliche Prüfungen |
| `tools/cloud/lumo_candidate.py` | Portabler interner PCK-Testkandidat bei verfügbarer lokaler oder Cloud-Umgebung | Echte Export-/Bootbelege, genaue Quellbindung, fehlende Anbieterbelege als `not_supplied`, `release_accepted=false` |
| Vorhandener Hostbauer `scripts/build_unified_apk.sh` | Vollständige Flutter-/Android-APK | Tatsächliche native Bytes, Paket/Version, ARM64 und ursprüngliche Signatur |
| `tools/verify_dual_platform_provenance.py verify` | Verbindliche Produktabnahme | Beide vollständigen Anbieterbelege plus tatsächliche Artefakt-/Signaturprüfung |

Ein einzelner erfolgreicher Export ersetzt weder die 648 Geometriesamples noch Fahrtests, Bildprüfung, Lernmodule, World/Bauwelt, Profile oder Android-Laufzeit. Fehlgeschlagene, abgebrochene oder übersprungene Vorgänger müssen das abschließende `acceptance-gate` rot halten. Der Kandidatenadapter verwendet keine erfundenen `GITHUB_*`- oder `CI_*`-Variablen, um eine andere Ausführungsumgebung als unabhängigen Anbieter auszugeben.

Die laufende Fehlerklassifikation unterscheidet tatsächlichen Produktfehler, fehlgeschlagenes Qualitätskriterium, Authentifizierung/Berechtigung, fehlende Runner/Compute-Quote, Speicher-/RAM-Mangel und Netzwerkfehler. Ein Plattformwechsel darf die zwei ersten Klassen nicht ausblenden. Nach einer Produktkorrektur verlieren ältere Anbieterbelege ihre Gültigkeit für die neue Quelle.

## 4. Render und Kosten

Der vorbereitete Root-Blueprint `render.yaml` bezeichnet einen eigenen nativen Kandidatendienst mit ausgeschalteter automatischer Auslösung. Er verwendet `tools/cloud/render_build.sh`, die fest gebundene Godot-Version aus der vorhandenen Policy und geprüfte Tooldownloads. Der tatsächliche Quellcommit muss zu `RENDER_GIT_COMMIT` passen. Der vorhandene LUMO-AI-Proxy wird nicht umgebaut.

Vor einer erstmaligen Blueprint-Synchronisierung sind verbleibende kostenlose Buildminuten, Zahlungs-/Ausgabenbegrenzung und die ausreichende Kapazität tatsächlich zu lesen. Der Starter-Buildtarif hat laut Anbieter 2 CPUs und 8 GB RAM; Hobby enthält 500 Minuten pro Monat. Verbrauch jenseits enthaltener Minuten kann berechnet werden. Ein Dienst mit Free-Instanz beweist deshalb keine kostenfreie Bauausführung. Ein Render-Workflow wird hier nicht aktiviert, weil seine Compute-Ausführung kostenpflichtig ist.

Eine Ressourcenreservierung im Kandidaten-Doctor ist eine konservative Planung, kein gemessener Mindestbedarf. Ein vollständig frischer Android-Bau benötigt zusätzlich den tatsächlichen Host-Toolchainumfang. Kapazitätsentscheidungen beruhen auf dokumentierten Paketgrößen und beobachteten Spitzen, nicht allein auf Warnschwellen. PCK-Bau, APK-Bau und dauerhafter Download dürfen getrennte Speicher-/Ausführungsorte haben.

Offizielle Quellen: [Render Build Pipeline](https://render.com/docs/build-pipeline), [Free Services](https://render.com/docs/free), [Workflows](https://render.com/docs/workflows). Account-Restkontingente müssen unabhängig davon gelesen werden.

## 5. Claude Code und weitere Entwicklungs-KIs

Eine bereits verfügbare Linux-Umgebung kann beide Repository-Remotes mit regulärem Git nutzen. Alle KIs lesen dieselben `AGENTS.md`-Anweisungen und dieselben CLI-/CI-Einstiege. Eine direkte native GitLab-Anbindung ist dafür keine Voraussetzung. GitLab-Reparaturzweige behalten ihre Herkunft und werden über den GitHub-Integrationsweg übernommen.

Claude Cloud oder eine andere Cloudumgebung gilt erst als verbunden, wenn ein tatsächlicher projektspezifischer Checkout und Befehl nachgewiesen sind. Ein vorhandener MCP für GitHub/GitLab stellt keine zusätzliche Linux-VM bereit. Es wird kein neues Abonnement und keine kostenpflichtige Modell-API eingerichtet. Die verwendeten JDK-, Flutter-, Android-, Gradle- und Godot-Versionen stammen aus dem tatsächlichen Host-/Native-Aufbau; Standardversionen einer Cloud-VM ersetzen diese Pins nicht.

Offizielle Referenz: [Claude Cloud environments](https://code.claude.com/docs/en/cloud-environments).

## 6. Android-Identität, Altbestand und Download

Eine reguläre kompatible Aktualisierung erhält ihre Paketkennung und ihren bisherigen autorisierten Signierer. Die neue APK wird mit einem unabhängig festgestellten bisherigen Zertifikatsfingerprint geprüft. Es wird kein Ersatzproduktionsschlüssel erzeugt. Separate Testpakete dürfen vorhandene reguläre Installationen und deren Spielstände nicht überschreiben. Bereits entwickelte Module und hochwertige Ressourcen werden erhalten.

Vor jedem Download gehören Host-Commit/Tree, nativer Commit/Tree, PCK-SHA256, Version/Buildnummer, tatsächliche APK-Größe/SHA256, ARM64-Inhalt, Paketkennung und Signatur in einen maschinenlesbaren Beleg. Die APK-Prüfung liest die tatsächlich eingebetteten nativen Bytes. Kein alter Godot-Pin und keine bloße Quellbehauptung ersetzt diesen Vergleich.

Installierbarkeit, Start, wesentliche Lern- und Spielabläufe sowie Upgrade/Spielstanderhalt werden am tatsächlichen Gerät oder einer geeigneten tatsächlich gestarteten Android-Umgebung belegt. Fehlende Geräte-/Emulatorrechte bleiben offen. Ein erfolgreich signierter ZIP/APK-Container allein beweist diese Eigenschaften nicht. Herunterladbare Testkandidaten erhalten ihren wirklichen Prüfstatus und verbleibende Grenzen; sie sind keine Gesamtfreigabe.

Die endgültige Downloadquittung enthält die tatsächlich angebotenen Bytes und deren SHA256. Ein privater Joblink mit Weiterleitung zur Anmeldung ist kein ohne Weiteres funktionierender Dateidownload. Vorhandene autorisierte HTTPS-Artefaktspeicher dürfen verwendet werden; es wird kein kostenpflichtiger Speicher aktiviert.

## 7. Dauerhafte Schutzregeln und Abschluss

`ci/github-repository-rules.json` definiert Hauptzweig-PRs, den Kontraktcheck und das nicht überspringbare native Abschlussgate sowie Schutz vor Force-Push und Zweiglöschung. `tools/ci/repository_rules.py` kann fehlende Regeln mit bereits autorisierten Administrationsrechten hinzufügen und liest das Ergebnis zurück. Es ersetzt keine abweichenden bestehenden Regeln. Die Kontorechte werden nicht erweitert. Laut [GitHub Rules API](https://docs.github.com/en/rest/repos/rules) benötigt das Erstellen von Regeln Repository-Administration mit Schreibrecht.

Die aktuelle Aktivierung wird als eigener Beleg geführt. Normative Anweisungen in `AGENTS.md` sind kein Ersatz für diesen Live-Status. Gleiches gilt für Render, Git-Synchronisierung und Claude.

Nach der Integration folgen getrennte Architektur-, Fehleranalyse- und Integrationsprüfungen. Anschließend werden drei vollständige Kontrolldurchgänge gegen Aufträge, tatsächlichen Code, beide Repository-Stände, Buildfähigkeit, Ressourcen, erzeugte APK, Tests und offene Zweige dokumentiert. Nicht ausgeführte oder blockierte Prüfungen bleiben als solche sichtbar. Ein Nullstand wird erst nach vollständiger Erfüllung dieses Umfangs gemeldet.
