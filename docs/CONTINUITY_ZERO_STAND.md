# LUMO Continuity und offener Nullstand

Stand: 30. November 2026. Dieses Dokument hält ausgeführte Schritte und Grenzen
fest. Aktuelle Remote-Refs vor jeder Integration erneut lesen. Der maschinenlesbare
Kontrollpunkt steht in `config/lumo-continuity.json`, das verbindliche offene
Mängelregister in `docs/quality/lumo-defects-20261130.json`.

## Quellen und Zuständigkeiten

| Teil | GitHub als Quellautorität | GitLab als zweite Instanz |
| --- | --- | --- |
| Native Laufzeit und Spiele | Ullmann27/lumo-godot | continuum-devicce-ai-group1/lumo-godot, 88341388 |
| Erhaltener nativer Import | dieselbe native Quelle | continuum-devicce-ai-group1/lumo-godot-import-20261130, 89650561 |
| Flutter-/Android-Host | Ullmann27/lumo-lernen | continuum-devicce-ai-group1/lumo-lernen, 88341389 |

Native Integration: `integration/lumo-geometry-cloud-20261130`. Host:
`integration/lumo-portable-apk-20261130`. Auftragszweige bleiben separat bis zur
geprüften Integration. Kein Main-Update, Force-Push, Branch-Löschen, bidirektionaler
Mirror oder Überschreiben paralleler Arbeit. Die fünf ursprünglichen
GitLab-Migrationszweige und ihre Inventare bleiben erhalten. Eine Git-Sicherung
allein erlaubt keine Repository-Löschung.

## Tatsächlich erzeugte Artefakte

APK 0.15.23+2109 wurde lokal gebaut: Host
`a834dc6d143f4890c7716a3dfc3185649a8e9687`, native Quelle
`bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`. Sie hat 738.343.334 Byte und SHA-256
`3746b88d30ba0607ca48017aff4b63d761fa7660932f23e1550d5f91940669b2`.
Ihr tatsächlich extrahierter PCK hat 479.104.212 Byte und SHA-256
`a155e1b96061db709e8ec14d89d1129b23244b7084675eb3e881e311ffed52d4`.

Paket `dev.ullmann.lumo.lumo_lernen.coachpreview`; ARM64; minSdk 24, targetSdk 36.
Der ausgeführte Signaturprüfer bestand mit Zertifikat-SHA-256
`a6b1ef61bf59db4e0794c742aeb3b5506d130f4d21175c9975140e6acdb80702`.
Alle 1.088 ZIP-Einträge wurden unabhängig gestreamt, gehasht und auf CRC sowie
doppelte Namen geprüft. Diese Nachweise belegen keine Android-Installation,
keinen Gerätestart und keine grafische Freigabe. Die separate Preview-Paketkennung
ist kein Update der regulären App.

Der neue native Commit `9616e292c468cea6022351d0eae527248b30d3bf`, Tree
`52cad126b397c48ee0cba916d00aaa2f2acaf3e0`, wurde anschließend frisch mit Godot
4.6.3 importiert, exportiert und gebootet: 479.107.220 Byte, SHA-256
`4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db`.
Gesamtprozess 229,2107 Sekunden; maximaler Kindprozess-RSS 1.087.420 KiB;
28 Bootprüfungen bestanden. Die zusätzliche Motor-/Stereo-Probe gegen genau
diesen PCK bestand in 14,5648 Sekunden. Sie verwendet Dummy-Audio und ist kein
Hörtest am Zielgerät.

Der aktuelle Host `2f8c667041303768eedf3cf308c98bc511a7101e` für Build 2110
bindet diesen PCK. Der alte e0a-Vorlauf bestand Import/Notices/pub-get, scheiterte
aber am anschließend reproduzierten vollständigen Quellenprüfer: zwei Bauaufträge
verwendeten noch 2108 beziehungsweise einen alten nativen Pin. Der wartende Lauf
wurde vor Gradle beendet. Der veröffentlichte enge Requestfix ist in 2f8 enthalten;
dieser Stand wurde über reguläres Git per Fast-Forward übernommen. Original-
Quellengate und 18 vorhandene Regressionen bestanden. Der nächste Originalbau
muss 2f8 verwenden; die native Quelle bleibt unverändert. Eine fertige 2110-APK
ist weiterhin nicht belegt. Isolierte neue Intro- und Sitzfixes
sind kein Bestandteil der hier beschriebenen Artefakte.

## Vorhandenen lokalen Produktionsweg erhalten

`tools/cloud/lumo_candidate.py` nutzt den bestehenden nativen Export-/Bootpfad.
Der Host verwendet weiterhin `scripts/build_unified_apk.sh` und seine Import-,
Ressourcen-, Signatur- und Paketprüfer. Kein konkurrierendes Produktionssystem
einführen. Installierte Werkzeuge nach Version und Binärhash prüfen und
wiederverwenden: hier Flutter 3.44.9, Dart 3.12.2, Java 17.0.21.1+2, Android
Build Tools 36, NDK 28.2.13676358, Gradle 9.1.0 und Godot 4.6.3 stable.
Ein anderer System-PATH-Pin darf diese Zuordnung nicht ersetzen.

Vor einer schweren Phase freien Plattenplatz und verfügbaren Speicher
einschließlich tmpfs, Imports, Gradle-Zwischenständen und beiden APK-Kopien
rechnen. Bestehende gültige Builds nicht unterbrechen. Nur eigene reproduzierbare
Caches nach Quell-/Hashnachweis entfernen, keine Originalressourcen oder
parallelen Arbeitsstände.

Jeder Build bindet beide vollständigen Commits und Trees, Ressourcen- und
Abhängigkeitsmanifest, PCK-/APK-Bytezahl und SHA-256, Paketkennung, Version,
Buildnummer, Zertifikatsfingerprint, Logs und echte Tests. Das PCK aus der
fertigen APK extrahieren und vergleichen. Keine neue Produktionssignatur;
kein privater Schlüssel im Repository oder in fremden Projekten.

## Drei identische Git-Stände

`tools/ci/git_transport.py` erhält reguläre Git-Objekte. Es wählt anhand des
GitLab-Projekts die passende GitHub-Quelle, sichert alle sichtbaren Ziel-Heads
und Tags in einem verifizierten selbständigen Git-Bundle und verändert nur den
expliziten Integrationszweig per Fast-Forward. Divergenz blockiert den Push.

`--local-repository` prüft zusätzlich den sauberen lokalen Commit/Tree vor und
nach dem Vorgang. Versteckte Indexflags werden abgewiesen. Beide Remote-Refs
werden erneut gelesen. Ein unvollständiger Abgleich bleibt ausdrücklich offen;
bereits entstandene Sicherungen werden erhalten.

Beispielsyntax, nicht als ausgeführte Synchronisierung zu verstehen:

```sh
python3 tools/ci/git_transport.py \
  --project-id 88341388 \
  --branch integration/lumo-geometry-cloud-20261130 \
  --source-commit 9616e292c468cea6022351d0eae527248b30d3bf \
  --local-repository /absolute/path/to/lumo-godot \
  --backup-directory /absolute/private/checkpoint
```

Ein geprüfter Plan kann anschließend mit `--apply` ausgeführt werden. Für den
Host gilt Projekt 88341389 mit eigenem Commit und Checkout. Authentifizierung
kommt aus vorhandener autorisierter Git-Konfiguration; keine Tokens in URLs
oder Protokollen. Die echten GitLab-Git-Proben dieser Sitzung scheiterten an
Authentifizierung. Deshalb besteht kein belegter neuer Dreiwege-Gleichstand.
Ein CI-Kontingentfehler ist eine andere Beobachtung. Dateikopien per API dürfen
keine identische Original-Commit-ID behaupten.

## Privates Backup und beigefügtes Bridge-Werkzeug

Das beigefügte `Local_First_Git_Bridge.zip` hat SHA-256
`6ffc19de8e2d237229874a423e82a83d4c2a3408c9ad650f5adeb3ecd65a5350`.
Seine Python-Dateien liegen unverändert unter `tools/ci/local_first_bridge/`.
Der LUMO-Wrapper `tools/ci/local_first_handoff.py` verlangt zusätzlich die
Projektidentität aus dem versionierten `config/dual-platform.json`, den
ausdrücklichen Quellcommit und gebundene Manifesthashes.

Export benötigt `--repo`, `--project native|host`, `--source-commit`, danach
`export --branch ... --out ...`; inkrementell zusätzlich `--base`. Import
verwendet dieselben globalen Parameter und `import --folder ... --target transfer/...`.
Er prüft Projekt, Commit, Tree und Voraussetzungen und erstellt einen neuen
Prüfzweig, ohne HEAD oder Arbeitsbaum zu überschreiben. Der generische
Bridge-Sync ersetzt nicht die stärkere GitLab-Zielrefsicherung.

Der echte Exportversuch am nativen 9616-Checkout scheiterte korrekt an
Shallow-Historie. Die aktuellen Dateiquellen sind vorhanden; eine vollständige
Historie ist damit nicht nachgewiesen. Auch Git-Alternates und die Ausgabe
`--is-shallow-repository=false` allein ersetzen keinen unabhängigen Bundle-/
Objektcheck. Vollständige und inkrementelle Produktionsbundles bleiben offen.

LFS-Payloads, unversionierte Produktionsressourcen, Toolchains und Signaturnachweise
werden separat inventarisiert und privat gesichert. Schlüssel bleiben in
autorisierter Secret-Verwaltung. Im bestehenden privaten LUMO-Drive wurde ein
Produktionsunterordner und das 1.021.282-Byte-Prüfarchiv für 2109 angelegt; seine
Remote-Größe wurde nachgelesen. Lokaler SHA-256:
`00b54ffe0080c5299b2381293b8029401192f50a10cb1000661dda0bc6a95cb4`.
Die 738-MB-APK wurde dort nicht hochgeladen: der Dateiübergabeweg blockierte bei
512 MiB. Der neue 9616-PCK und seine Belege sind separat dauerhaft gespeichert.
Einen APK-Link erst nach tatsächlicher Erreichbarkeits-, Größen- und Hashprüfung
als funktionierend melden.

## Anbieterunabhängige KI-Aufträge

Jeder Auftrag erhält ID, Projekt, vollständigen Basiscommit, eigene Branch,
erlaubte Pfade, Umfang, Schnittstellen, Abhängigkeiten, Pflichtprüfungen und
Rückgabecommit oder überprüfbares Patch. Eingeschränkte Agenten bekommen ein
als Teilpaket gekennzeichnetes Paket mit exakten Ausgangsdateien und sämtlichen
benötigten Schnittstellen. Keine fremden Projektdateien oder Schlüssel.

Volle Quelldateien und unabhängig berechnete Git-Blob-Hashes prüfen.
Trunkierte Connector-Ausgaben dürfen niemals eine große Quelldatei ersetzen.
Diesen Fehler hat ein separates Introreview tatsächlich entdeckt; der betroffene
isolierte Stand wurde aus dem vollständigen Original wiederhergestellt und
nicht in die gemeinsame 9616-Quelle übernommen.

Claude Remote Control setzt eine echte lokale Claude-Code-Sitzung und passende
vorhandene Kontoberechtigung voraus; beides ist hier nicht eingerichtet.
Die offizielle Cloud-Dokumentation nennt 100 MB als Bundlelimit. Große
LUMO-Repositories nicht mit `CCR_FORCE_BUNDLE=1` erzwingen. Unterstützte
GitHub-Anbindung oder gezielte vollständige Codepakete nutzen; den dokumentierten
eingeschränkten GitLab-Rückweg beachten. Keine neuen kostenpflichtigen APIs oder
Subscriptions.

Offizielle Referenzen, am 30.11.2026 geprüft:

- https://code.claude.com/docs/en/remote-control
- https://code.claude.com/docs/en/claude-code-on-the-web
- https://render.com/docs/build-pipeline

## Render und Pflichtplattformen

Die vorhandene `render.yaml` beschreibt einen zusätzlichen Kandidatenweg, sie
aktiviert keinen Dienst. Der bestehende LUMO-AI-Proxy bleibt unverändert.
Tatsächlicher Accountrest und kostenverhinderndes Ausgabenlimit sind nicht
nachgewiesen; ein kostenloses Grundkontingent ist keine unbegrenzte Buildzeit.
Kein Render-Build und kein kostenpflichtiger Tarifwechsel wurde gestartet.

GitHub und GitLab bleiben die vorgeschriebenen unabhängigen Produktinstanzen.
Der jüngste native GitHub-Lauf startete keine nativen Testschritte; die Ursache
genau dieses Laufs konnte nicht aus lesbaren Annotationen belegt werden.
Historische Billingfehler werden nicht pauschal auf spätere Läufe übertragen.
GitLab meldete beim Host einen Kontingentfehler vor Jobstart. Diese Beobachtungen
belegen keine Produktabnahme. Alle 49 vollständigen nativen Anbieternachweise
für den neuen Kandidaten bleiben offen.

## Drei abschließende Kontrolldurchgänge

1. Vollständigkeit der ursprünglichen Aufträge gegen aktuelle Quellen, alle
   offenen Zweige und das Mängelregister.
2. Integration beider Repositories, Ressourcen, Spielstände/Profile, tatsächliche
   APK-Inhalte, Regressionen und unabhängige Plattformnachweise.
3. Tatsächliche Grafik- und Funktionsprüfung am Zielgerät: Spiele, Kamerafahrten,
   Fahrzeuge, Audio, Lernen und Bedienung.

Kein vollständiger Durchgang ist abgeschlossen. Einzeltests und separate
Agentenreviews bleiben als solche bezeichnet. Neue Fehler werden repariert und
betroffene Prüfungen wiederholt. Ein lokaler Zwischenkandidat darf bereitgestellt
werden; Nullstand und Gesamtfreigabe bleiben bis zur vollständigen Erfüllung
aller verbindlichen Anforderungen gesperrt.

## Nachgeführte Geräte- und Werkzeugprüfung

Die tatsächlich ausgeführte originale ADB-Geräteliste endete am 30.11.2026
um 12:43:42 UTC mit Exit 0 und ohne angeschlossene Geräte. Es wurde keine
Installation ausgeführt. Die eigene duplizierte Godot-/Python-Umgebung wurde
verlustfrei archiviert (81.668.815 Byte, SHA256
`4669b7d30bb5007025075d61d892fbc6ff17297a21ef3ee922e990637c52c90a`),
jedes Archivmitglied gegen Datei/Modus/Symlink geprüft und dauerhaft gesichert.
Danach wurde nur die eigene Kopie durch einen Verweis auf die bereits vorhandene
Original-LUMO-Toolchain ersetzt. Das 4.6.3-Programm ist unabhängig bytegleich
bestätigt; Pythonpakete sind gleich, während erzeugte Bytecodes und 8 venv-Pfad-
Dateien abweichen. Keine Version, Signatur oder Originaltool-Datei wurde geändert.

## Veröffentlichtes Integrationsreview

Die Verfahren und Git-Helfer liegen im nativen Draft-PR 247 und im Host-Draft-PR
573. Der Host-Verfahrenszweig hat den parallelen Requestfix verlustfrei über einen
Commit mit beiden Eltern übernommen; die gemeinsame Hostquelle 2f8 bleibt erhalten.
Der separat reproduzierte Sitzanimationsfehler liegt als enger Draft-PR 248 vor.
Seine 63 bestandenen Prüfungen ersetzen nicht die vollständige Flottengeometrie.

Die Introprobe bei 4f8e06 bestand 33 enge Laufzeittests, lieferte aber anschließend
neun echte TextMesh-Fehler. Dieser Export ist trotz Engine-Exit 0 fehlgeschlagen.
Der folgende TextServer-Transfer bei a427db ist in Python und syntaktisch geprüft;
seine tatsächliche Godot-Ausführung und ein akzeptierter Filmframe sind noch offen.
