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

## Ergänzender Quellen-Vorabcheck

[Technische Einbindung und Wahrheitsgrenzen](engineering/SOURCE_PROVENANCE_CHECKS.md): `tools/ci/source_parity.py` ergänzt den unveränderten gemeinsamen Abnahmevertrag um unabhängigen GitHub-Commit-/Tree-Readback und prüfbare Ressourcenquittungen. Sein Metadatenjob ist keine Produkt- oder APK-Abnahme; bestehende finale Gates bleiben erforderlich.

## Technische Veröffentlichungssperre

Der vorhandene `build.yml`-Ablauf ruft vor beiden Veröffentlichungen (`softprops/action-gh-release` und GitHub Pages) zwingend `tools/require_native_release.py` auf. Er lädt die originalen Belege anhand der expliziten GitHub-Run-, GitLab-Pipeline- und Projekt-ID. Nach der doppelten Abnahme müssen der tatsächlich veröffentlichte PCK und der im tatsächlichen APK enthaltene `assets/lumo3d.pck` bytegleich zu einem der akzeptierten PCKs sein. Die tatsächliche APK-Signatur wird erneut gegen das Zertifikat aus dem zuvor SHA-geprüften bestehenden Keystore geprüft. Vorhandene interne Kandidaten bleiben für Tests baubar; ohne Belege ist Veröffentlichung gesperrt.

Privater GitLab-Artefaktzugriff kann einen bereits eingerichteten lesenden `LUMO_GITLAB_READ_TOKEN` erfordern. Dieser Change legt keine Tokens an und erweitert keine Kontorechte. Fehlender Zugriff blockiert die Freigabe. Das ist kein Produktfehler. Das ursprüngliche Signiermaterial bleibt an seinem bestehenden Ort.

## Ausführbarer nativer Einstieg und begrenzter Rendernachweis

Die Policy bindet die vollständige Abnahme an `.github/workflows/dual-platform-acceptance.yml` und ihre zwölf Pflichtbereiche. Der bestehende `build.yml`-Ablauf darf interne Kandidaten bauen; der abschließende Veröffentlichungsschutz verlangt weiterhin vollständige Belege beider Anbieter. Weder der Build-Einstieg noch Policy- und Quellmetadatenprüfungen allein erfüllen diese Abnahme.

`native_candidate_render_smoke.gd` zeichnet das echte Kart-Menü, den Start der geprüften Apex-r3- und Tiefenrausch-r2-Strecke sowie sichtbare Fixtures aller acht neu angebundenen Shader. Der äußere strikte `tools/run_godot_probe.py` muss den Marker `[NativeCandidateRender] PASS` und einen fehlerfreien Engine-Abschluss verlangen. Der Bericht setzt `release_accepted`, `whole_races_driven` und `device_performance_measured` ausdrücklich auf `false`. Dieser kurze Linux-Renderlauf ergänzt die getrennten echten 20-Rennen-Prüfungen; Android- und vollständige Funktionsfreigabe bleiben eigene Gates.
