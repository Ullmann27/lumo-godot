# Repository instructions

## Verbindlicher Entwicklungs- und Prüfstandard

GitHub `Ullmann27/lumo-godot` führt die Entwicklung. GitLab ist eine zusätzliche unabhängige Prüf- und Build-Umgebung. Die dort entdeckten bestätigten Produktkorrekturen werden geprüft nach GitHub zurückgeführt; GitLab ersetzt den GitHub-Quellstand nicht.

Vor Arbeiten aktuelle Remote-Zweige, Commit-SHAs, Ressourcen und laufende Arbeiten vergleichen. Existierende Repositories und Zweige bleiben erhalten. Kein Force-Push, keine Neuinitialisierung, keine Löschung und kein Überschreiben fremder Arbeit. Änderungen in einem neuen Integrationszweig beginnen. Produktives `main` bleibt geschützt.

## Gleicher überprüfter Inhalt auf beiden Plattformen

1. Quellen, Assets, LFS-Inhalte, Importprofile, Abhängigkeiten und Engine-Version am vollständigen GitHub-Commit prüfen.
2. Die vollständigen nativen Prüfungen auf GitHub tatsächlich ausführen. Ein Billing-/Runner-/Berechtigungsfehler ist ein Infrastrukturblocker, niemals ein bestandenes Produktgate.
3. Exakt denselben Git-Commit samt Tree, Assets und Abhängigkeiten verlustfrei nach GitLab übertragen. Keine Änderung zwischen erster und zweiter Abnahme. Kein Zurücksetzen auf einen älteren Pin.
4. Auf GitLab aus frischem Checkout ohne übernommene `.godot`-Importcaches unabhängig erneut prüfen. Abweichungen durch Engine, Renderer, Betriebssystempakete oder Importbedingungen gesondert dokumentieren.
5. Jede Produktkorrektur erzeugt einen neuen führenden GitHub-Commit und erfordert beide Prüfungen erneut. Isolierte Teilprüfungen ergeben keine Gesamtfreigabe.

Diagnoseläufe sind auch bei einem blockierten ersten Anbieter sinnvoll, ergeben dann aber keine doppelte Abnahme. Keine kostenpflichtigen Dienste, zusätzlichen Abonnements oder Änderungen an Abrechnung/Kontorechten ohne gesonderten Auftrag.

## Umfang und Auslieferung

Der Pflichtumfang steht in `ci/dual-platform-policy.json`. Er umfasst 24 Fahrzeuge mit Material-/LOD-/Kontaktprüfungen, alle 20 Strecken einschließlich Apex und Tiefenrausch, Fahrphysik, Gegner, 24 Motorstimmen, Schaltgeräusche, Musik, Menü/Vorspann, World/Bauwelt/Lernmodule sowie gemeinsame Profile, Spielstände, Belohnungen und Rekorde. Bestehende Freigabekriterien dürfen nicht reduziert werden, um einen grünen Status zu erzeugen. Journal und Schreibtrainer werden modular angebunden und nicht nebenbei ersetzt.

Ein exportierbarer PCK bekommt die vollständige native Quell-SHA und eine aus seinen tatsächlichen Bytes berechnete SHA256. Vor Übergabe zur Android-Auslieferung muss `tools/verify_dual_platform_provenance.py verify` beide vollständigen Anbieterbelege einschließlich Live-Laufstatus, Quellen-/Ressourcen-/Abhängigkeitsidentität und PCK prüfen. Ein Host-APK muss zusätzlich seine tatsächliche Signatur und den vereinbarten Zertifikatsfingerprint nachweisen. Ein Hash oder erfolgreicher Export allein ist keine Laufzeitabnahme.

Der LUMO-Lernen-Host erhält einen maschinenlesbaren Übergabebeleg mit Commit, PCK-Hash, beiden Anbieterläufen und verbleibenden Grenzen. Build und interne Testkandidaten dürfen vor der Gesamtfreigabe entstehen, müssen aber als ungeprüft/unvollständig gekennzeichnet bleiben; keine Auslieferungs- oder Veröffentlichungsfreigabe daraus ableiten.

Details: `docs/DUAL_PLATFORM_STANDARD.md`.


## Zusätzlicher Quellen-Vorabcheck

Die technische Ergänzung steht in `docs/engineering/SOURCE_PROVENANCE_CHECKS.md`; die Repository-Zuordnung in `config/dual-platform.json`. `tools/ci/source_parity.py` muss seine begrenzte Prüftiefe ausdrücklich ausweisen. Seine Metadatenquittung und lokalen Negativtests ersetzen weder den bestehenden Vertrag `game.dual-ci-provenance/v1` noch die Pflichtprüfungen und die endgültige Provider-/Artefaktabnahme. Vor einer Änderung aktuelle parallele Integrationszweige erneut lesen und erhalten.
