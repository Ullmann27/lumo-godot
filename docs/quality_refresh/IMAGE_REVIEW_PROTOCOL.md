# Vorhandene LUMO-Rendererbilder ohne Engine-Neustart prüfen

Dieser isolierte Lauf liest ausdrücklich ausgewählte Originaldateien aus einem vorhandenen QA-Artefakt. Er startet weder Godot noch Blender, verändert keine Bilder und schreibt weder Git noch Secrets. Das vollständige Original bleibt im ursprünglichen GitHub-Artefakt. Ein erfolgreicher Relay-Lauf bedeutet ausschließlich, dass die gewählten Bytes vollständig und unverändert übertragen wurden.

## Start und unveränderliche Auswahl

Der Workflow reagiert nur auf einen Push auf **feature/kart-image-review-20261129**. Sein Baum soll ausschließlich die Reviewdateien, diese Anleitung und die Auswahl enthalten. So startet der Reviewcommit keine anderen geerbten Push-Workflows. Produktions- und QA-Zweige bleiben unverändert.

Ein neuer Workflow, der nur auf einem Nebenbranch liegt, kann nicht allein über workflow_dispatch eingeführt werden; GitHub verlangt dafür die Datei auf dem Default-Branch. Der explizite Auswahlcommit umgeht diese Einschränkung ohne Main-Änderung. [GitHub: manuell ausgelöste Workflows](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)

Die Integrationsverantwortlichen legen **.github/lumo-kart-image-review.json** im selben Startcommit fest. Es gibt keine automatische Auswahl von „latest“ und keine nachträgliche Auflösung eines Branchnamens zum Quellstand. Das formale Schema liegt unter tools/quality_refresh/lumo_kart_image_review.schema.json.

| Feld | Exakte Bedeutung für den vorbereiteten ersten Lauf |
|---|---|
| schema | Ganzzahl 1 |
| repository | Ullmann27/lumo-godot |
| source_run_id | Ganzzahl **46291671552** |
| source_run_attempt | Ganzzahl **1** |
| source_head_sha | **69911ff332d886dc16a2db44507a83fc419296c7** |
| selections | 1 bis höchstens 6 Auswahlobjekte, jedes Motiv höchstens einmal |

Jedes Auswahlobjekt hat genau diese Felder:

| Feld | Bedeutung |
|---|---|
| motif | Einer der sechs unten aufgeführten eindeutigen Namen |
| artifact_id | Numerische ID eines tatsächlich vorhandenen Artefakts aus genau diesem Lauf |
| artifact_name | Vollständiger, zuvor gelesener Artefaktname; muss mit der API-Antwort übereinstimmen |
| png | Exakter relativer Pfad innerhalb des ZIPs, inklusive Groß-/Kleinschreibung |

**Artefakt-IDs werden erst aus fertig vorhandenen Artefakten übernommen.** Beim Vorbereiten dieses Helfers waren die benötigten Spielbild-Artefakte des Laufs noch nicht vollständig verfügbar. Deshalb wird keine erfundene Auswahl-JSON mit Platzhalter-IDs ausgeliefert und noch kein Bildreview gestartet.

Der Reader kontrolliert Run-ID, vollständigen Quell-SHA, Versuch, ursprünglichen QA-Workflow, Artefakt-ID, Artefaktnamen, Zugehörigkeit zum Run, Verfallsstatus und Zeitpunkt. Ein fehlgeschlagener Quellrun ist erlaubt: Sein tatsächlicher Status und seine Conclusion werden protokolliert. Auch ein noch laufender Gesamtworkflow kann bereits ein abgeschlossenes, unveränderliches Teil-Artefakt besitzen; daraus wird kein grüner Gesamtstatus abgeleitet.

## Sechs gezielte Motive

| motif | Erwartetes Originalmotiv | ZIP-Pfad zur Orientierung |
|---|---|---|
| loop_crown | Tatsächlicher Überkopfzustand der Loopfahrt | states/loop_complete_with_100ms_hitch_loop_04.png |
| shark_contact | Tatsächlicher Haikontakt | states/shark_hit_and_safe_recovery_event_002_shark_contact.png war ein früher beobachteter Name; der Ereignisindex muss im ausgewählten Artefakt bestätigt werden |
| precision_landing | Tatsächliches gültiges Landeereignis | states/precision_valid_event_…_spatial_landing.png; den exakten Ereignisindex aus dem Original übernehmen |
| apex_start | Apex-Start aus der normalen Kamera | captures/apex_lagune_start.png |
| mine_entry | Bergwerkseingang aus der Rennkamera | captures/reference_H01_race_camera.png ist die inszenierte Engine-Vergleichskamera; als solche kennzeichnen |
| winter_decision | Tatsächliche Eis-Anfahrt oder Spurentscheidung bei 800–1000 m | Nur ein vorhandenes Bild dieser Passage auswählen, niemals winter_sprint_start.png als Ersatz |

Die Pfade sind Auswahlhilfen, keine Behauptung, dass jede Datei im noch laufenden 69911-Artefakt bereits existiert. Der Reader benutzt ausschließlich den exakten Manifestpfad, keine Globs, keine Namensraten und keinen Ersatz. Im vorliegenden Capture-Skript erzeugt der klassische Legacy-Lauf Start-/Zielbilder, aber keine eigene Winter-Eisaufnahme. Fehlt dieses Motiv, bleibt es offen und wird aus dieser Auswahl weggelassen.

Zu jedem PNG muss im selben Verzeichnis seine echte Datei **<PNG-Stamm>_frame.json** liegen. Sie wird automatisch aus dem exakten PNG-Pfad abgeleitet. image, pixels und track müssen zum PNG passen; Winter und Mineingang werden zusätzlich anhand ihrer tatsächlichen road_distance geprüft. Das JSON wird bytegleich übertragen.

## Grenzen und Rechte

- Ausschließlich contents: read und actions: read.
- Höchstens sechs Matrixjobs, höchstens zwei gleichzeitig.
- Genau ein PNG pro Job, maximal 2 MiB; kein Verkleinern oder Neuencodieren bei Überschreitung.
- Original-Frame-JSON maximal 128 KiB.
- Das ursprüngliche ZIP wird begrenzt temporär gelesen, maximal 1 GiB. Sein SHA256 muss exakt dem GitHub-Artefaktdigest entsprechen.
- Keine ZIP-Extraktion, kein Ausführen von Artefaktinhalt, keine Uploads, keine Gitänderung.
- Der Token wird ausschließlich an api.github.com gesendet. Der Storage-Redirect wird ohne Authorization verfolgt und nie ins Log geschrieben.
- PNG-Signatur, IHDR, Maße, Chunk-CRC und vollständiges IEND werden vor der Ausgabe kontrolliert.
- Fehler bedeuten Abbruch. Ein fehlendes oder zu großes Bild wird nicht ersetzt.

Die API benötigt für Artefaktmetadaten und Download Actions-Leserecht. [GitHub: Artefakt-API](https://docs.github.com/en/rest/actions/artifacts?apiVersion=2022-11-28)

## Exaktes Logformat

Jede Nutzdatenzeile beginnt nach einem möglichen GitHub-Zeitstempel mit:

LUMO_IMAGE_REVIEW_V1 

Danach folgt genau ein einzeiliges JSON-Objekt. JSON-Strings sind escaped; Roh-JSON und Roh-Base64 werden nie als ausführbare Workflowanweisungen ausgegeben.

Die Reihenfolge eines vollständigen Bildjobs lautet:

1. PROVENANCE
2. FILE_BEGIN für frame_json
3. FILE_CHUNK für frame_json, seq ab 0
4. FILE_END für frame_json
5. FILE_BEGIN für png
6. FILE_CHUNK für png, seq ab 0
7. FILE_END für png
8. REVIEW_COMPLETE

PROVENANCE enthält repository, source_run_id, source_run_attempt, source_head_sha, artifact_id, artifact_name, motif, selection_commit, manifest_sha256, artifact_zip_sha256, die beiden Originalpfade, pixels, track, road_distance, renderer und graphics_profile. source_run_status und source_run_conclusion bleiben unverändert sichtbar. gameplay_acceptance, visual_acceptance und device_measurement sind immer false.

**transfer_id** ist eindeutig als source_run_id:artifact_id:motif zusammengesetzt.

FILE_BEGIN enthält zusätzlich file_kind, path, bytes, sha256, chunk_bytes und chunk_count. file_kind ist png oder frame_json. sha256 ist eine kleingeschriebene Hex-Prüfsumme ohne Präfix.

Jeder FILE_CHUNK enthält transfer_id, file_kind, seq, bytes, sha256 und base64. seq ist lückenlos nullbasiert. Ein Rohchunk hat höchstens **3.072 Bytes**; die Base64-Zeile enthält höchstens **4.096 Zeichen**. Alle nicht letzten Rohchunks sind exakt 3.072 Bytes lang. Da diese Größe durch drei teilbar ist, können die Base64-Felder einer Datei nach vollständiger Prüfung direkt aneinandergefügt werden.

FILE_END wiederholt Dateigröße, SHA256 und Chunkzahl. REVIEW_COMPLETE enthält transport_complete=true und weiterhin alle Abnahmeflags false. Ohne diesen Abschluss und beide vollständig verifizierten Dateien darf der Empfänger kein Bild anzeigen.

Fehler werden als ERROR mit transport_complete=false ausgegeben. API-Antwortkörper, Token und signierte Download-URLs werden dabei nicht veröffentlicht.

## Bytegleiches Anzeigen in functions

tools/quality_refresh/decode_artifact_image_log.js enthält einen eigenständigen Decoder ohne Node-Abhängigkeit. Er prüft den erwarteten Quellrun, den vollständigen SHA, die Artefakt-ID und das Motiv; optional zusätzlich Versuch, Manifest-SHA, Reviewcommit und PNG-Pfad. Er weist gemischte, fehlende, doppelte oder vertauschte Chunks zurück und berechnet jede SHA256-Prüfsumme selbst. Das Ergebnis enthält den unveränderten PNG-Data-URL sowie das dekodierte Original-Frame-JSON.

Diese vollständige Hilfsfunktion wird erst mit einem konkreten Reviewjob und ausdrücklich angegebenen Erwartungen aufgerufen:

~~~javascript
async function displayExactLumoFrame(jobId, expected, decoderSource) {
  const logs = await tools.mcp__codex_apps__github_fetch_workflow_job_logs({
    repo_full_name: "Ullmann27/lumo-godot",
    job_id: jobId
  });
  const raw = logs.structuredContent?.content;
  if (typeof raw !== "string") throw new Error("Joblog fehlt");
  const decode = Function(decoderSource + "\nreturn decodeArtifactImageLog;")();
  const verified = decode(raw, expected);
  image(verified.image_url);
  text({
    provenance: verified.provenance,
    frame: verified.frame,
    png_sha256: verified.png_sha256,
    frame_json_sha256: verified.frame_json_sha256
  });
}
~~~

expected enthält sourceRunId, sourceHeadSha, artifactId und motif. Für die strikteste Zuordnung zusätzlich sourceRunAttempt, pngPath, artifactName, selectionCommit und manifestSha256 setzen. decoderSource stammt aus der genau veröffentlichten Decoderdatei des Reviewcommits. Der Quelltext ist eigener geprüfter Reviewcode; Artefaktinhalt wird niemals als JavaScript evaluiert.

Die vollständigen Logs oder Base64-Felder nicht mit text() ausgeben. Nur den geprüften Data-URL an image() übergeben. Das ursprüngliche vollständige GitHub-Artefakt bleibt die Archivquelle.

## Tatsächlich durchgeführte Helferprüfung

- Python-Selbsttest erfolgreich: Chunk-Reihenfolge, SHA256, bytegleicher Wiederaufbau, Pfadgrenzen, ZIP-Mitgliedergrenzen, PNG-Signaturverwerfung und fehlende Authorization beim Storage-Redirect.
- SHA256-Decoder gegen die bekannten Antworten für leere Bytes und abc geprüft; ungültige Base64-Zeichen und nichtkanonische Paddingbits werden verworfen.
- Python→JavaScript-Transport mit 7.424 nicht gerenderten Binär-Testbytes geprüft; unabhängiger Node-SHA256 stimmt überein.
- Fünf Negativfälle verworfen: fehlender Chunk, doppelter Chunk, falsche Sequenz, fehlender vollständiger Abschluss und falsche Quell-Run-ID.

Diese Helfertests haben kein Spielbild erzeugt oder gerendert. Der erste tatsächliche Artefakt-/Bildtransfer bleibt bis zum gezielten Startcommit und dessen beobachtetem Ergebnis offen.
