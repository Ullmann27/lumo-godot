# Zusätzliche Quellenprüfung für GitHub und GitLab

Stand: 30.11.2026. Technischer Zusatz zum bestehenden [verbindlichen Entwicklungsstandard](../../docs/DUAL_PLATFORM_STANDARD.md). Der gemeinsame Vertrag `game.dual-ci-provenance/v1` und die Prüfvorgabe `game.dual-ci-policy/v1` bleiben maßgeblich. Diese Quellenquittung ist ein Vorabnachweis mit anderem, ausdrücklich begrenztem Umfang. Sie ist kein vollständiger Provider-, Produkt-, PCK- oder APK-Freigabebeleg.

## Ausführbare Quellenprüfung

`tools/ci/source_parity.py` arbeitet lesend. Es prüft den Checkout gegen einen
vollständigen erwarteten GitHub-Commit und dessen Root-Tree. Mit `--verify-github`
wird die Commit-/Tree-Zuordnung unabhängig von der öffentlichen GitHub-API gelesen.
Unverifizierte lokale Aufzeichnungen können keine plattformübergreifende
Gleichheitsprüfung bestehen.

Die GitHub-Datei `.github/workflows/dual-platform-provenance.yml` führt die
Negativtests und eine bewusst begrenzte Prüfung mit `--metadata-only` aus.
Das Artefakt trägt `scope: git_source_metadata`, `game_tests_accepted: false`
und `apk_accepted: false`. Es belegt keine heruntergeladenen LFS- oder
externen Modellbytes und ersetzt keinen bestehenden Buildjob.

Die Datei `.gitlab/ci/dual-platform-provenance.yml` ist ein ergänzender
`.pre`-Job für die vorhandene GitLab-Pipeline. Den Include in der bestehenden
GitLab-Konfiguration ergänzen und deren Workflow-Regeln, Jobs und Abhängigkeiten
erhalten. Falls die führende GitHub-Revision noch keine GitLab-Konfiguration
besitzt, zuerst die vorhandene GitLab-CI über den Rückführungs-PR bewahren;
keine allein grün werdende Ersatzpipeline einsetzen. Der Include allein
ändert keine DAG-Abhängigkeiten bereits bestehender Jobs mit `needs`.
Die verantwortliche Integrationsänderung bindet die Prüfung ausdrücklich an die
vorhandenen nachgelagerten Build-/Freigabejobs.

Die Prüfung auf GitLab erwartet, dass `CI_COMMIT_SHA` als derselbe kanonische
Commit auf GitHub existiert. Ein noch nicht zurückgeführter GitLab-Migrations-
oder Reparaturcommit fällt deshalb durch den Quellenvergleich. Diesen Fehler
durch korrekte Synchronisierung beheben, nicht durch einen anderen Soll-Hash.

## Vollständig materialisierte Build-Eingänge

Vor der gemeinsamen Build-Abnahme den Prüfer **ohne** `--metadata-only`
ausführen. Zusätzlich `--resources` mit einer vom bestehenden Materialisierer
erzeugten JSON-Quittung übergeben. Die Quittung muss enthalten:

- `schema_version: 1`, `source_commit` und `source_tree` der tatsächlich geprüften Revision.
- `coverage: all_build_required_external_inputs`.
- `files`: alle benötigten externen Eingänge mit kanonischem relativem `path`,
  vollständigem `sha256` und exakter `bytes`-Zahl.
- Nur wenn tatsächlich keine externen Eingänge existieren:
  eine leere Dateiliste und ausdrücklich `no_external_inputs: true`.

Die Vollständigkeit dieser Liste bleibt an den vorhandenen Ressourceninventaren,
Lockdateien und Paket-/Laufzeittests zu prüfen. Der Quellenprüfer kann nicht
unbekannte Laufzeitabhängigkeiten aus einer unvollständigen Liste erschließen.
Er liest jede deklarierte Datei vollständig zurück, lehnt fehlende, abweichende,
doppelte und aus dem Checkout herausführende Pfade ab und prüft zusätzlich
sämtliche materialisierten Gitblobs, LFS-Nutzdaten und rekursiven Submodule.

Die GitHub-Quittung wird in der GitLab-Ausführung mit `--compare` eingelesen.
Nur gleiche Commit-/Tree-Identität, Dateibauminventur, Abhängigkeitseingänge und
tatsächliche Ressourcen-, LFS- und Submodulwerte ergeben einen erfolgreichen
Vergleich. Reine Metadatenquittungen werden für diese vollständige Prüfung
abgewiesen. Die eigentlichen Spiel-, Signatur- und Gerätegates bleiben darüber
hinaus erforderlich.

## Einbindung im vorhandenen Projekt

Der abschließende Prüfer `tools/verify_dual_platform_provenance.py` und `ci/dual-platform-policy.json` bleiben unverändert. Seine Live-Provider-, vollständigen Dateibestand-, Laufzeit- und Artefaktnachweise sind weiterhin erforderlich. Diese Ergänzung ersetzt keinen seiner Aufrufe.

Die aktuelle führende GitHub-Revision besitzt keine `.gitlab-ci.yml`. Der ergänzende Include liegt zur verlustfreien Einbindung in die bestehende GitLab-Buildkonfiguration bereit. Die bestehende GitLab-Konfiguration muss über den laufenden Rückführungs-/Integrationsprozess erhalten werden; hier wird keine allein grüne Ersatzpipeline erstellt. Bis der Include dort tatsächlich eingebunden und derselbe Git-Commit übertragen ist, besteht keine automatische GitLab-Ausführung dieses Vorabchecks.

Die gespeicherten 24 lokalen Negativtests betreffen ausschließlich den zusätzlichen Quellenprüfer. Sie bescheinigen keine neue Spielprüfung oder APK. Ein fehlender Runner oder Providerzugriff bleibt als tatsächlicher Infrastrukturblocker offen.

## Konsolidierter nativer Producer und separater GitLab-Ausführungscommit

Der Integrationsstand ergänzt jetzt `.gitlab-ci.yml` mit dem vollständigen Include `.gitlab/ci/dual-native.yml`. Dieser führt 48 tatsächliche native Zellen und den PCK-Export/Boot als 49. Pflichtprüfung aus. Er ist keine Ersatzpipeline, die nur eine Quellenquittung erzeugt. Die bestehenden Migrationszweige samt ursprünglicher CI bleiben erhalten.

Dieser neue Lauf verwendet die ausdrücklich geprüfte Transportart `fresh-canonical-checkout`: Der GitLab-Runner lädt nach dem abgeschlossenen erfolgreichen GitHub-Lauf exakt dessen kanonischen GitHub-Produktcommit in einen neuen Checkout. Produkt-SHA/Tree und GitLab-Ausführungs-SHA/Tree werden getrennt belegt. Daraus folgt keine Behauptung, beide Repositoryzweige hätten denselben SHA.

Der oben beschriebene ergänzende `.gitlab/ci/dual-platform-provenance.yml`-Job setzt dagegen identische Repository-SHAs voraus. Er wird deshalb nicht blind in den abweichenden Bootstrap-Kontext eingebunden. Für eine zusätzliche Ausführung des Quellenwerkzeugs in diesem Kontext muss dessen Arbeitsverzeichnis der frische kanonische Produktcheckout sein und dessen erwartete Revision `LUMO_PRODUCT_COMMIT`, während `CI_COMMIT_SHA` weiterhin ausschließlich den Ausführungscommit benennt. Die Quellenquittung allein ersetzt weiterhin keine native Prüfung.

Maßgeblich bleiben die gemeinsame Policy und `tools/verify_dual_platform_provenance.py`: Der neue Modus wird darin ausdrücklich freigeschaltet und prüft zusätzlich die originalen GitLab-Pipelinevariablen, den echten Ausführungscommit, den tatsächlichen Proof-Job, den vollständigen kanonischen GitHub-Dateibaum sowie sämtliche Ressourcen und installierten Buildabhängigkeiten. Bei Policies ohne diese ausdrückliche Transportart gilt unverändert der strengere identische Repository-SHA-Vertrag.

Der abschließende native Handoff wird erst in einem dritten, separaten Workflow nach beiden erfolgreich abgeschlossenen Anbietern erzeugt. Details und Artefaktgrenzen stehen in `docs/DUAL_PLATFORM_STANDARD.md`.
