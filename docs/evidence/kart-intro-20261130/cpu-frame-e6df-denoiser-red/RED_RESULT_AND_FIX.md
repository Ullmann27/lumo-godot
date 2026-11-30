# Erster tatsächlicher CPU-Bildversuch: fehlender Denoiser im Toolbuild

Am unveränderten grünen Snapshot des Authoring-Stands `e6dfc3ee34820e87455e0c09e6931263af199ad3` wurde genau ein begrenzter Blender-CPU-Bildversuch ausgeführt: 640×360 Pixel, 8 Samples, 2 Threads, maximal 120 Sekunden. Der native Produktstand blieb `9616e292c468cea6022351d0eae527248b30d3bf` mit unverändertem PCK.

**Tatsächliches Ergebnis: fehlgeschlagen, Exit 1.** Laufzeit 12,623266693 Sekunden, maximal 1.261.344 KiB Kindprozess-RSS, minimale beobachtete MemAvailable 1.742.970.880 Bytes. Kein Zeit- oder Ressourcenbudget wurde überschritten. Die ursprüngliche Szene einschließlich Kamera, Materialien und Texturen wurde importiert. Vor dem fertigen Bild meldete Cycles:

> Failed to denoise, build has no OpenImageDenoise support

Es entstand weder ein fertiges Bild noch eine Renderquittung. Dieser Lauf ist kein visueller Nachweis und wird nicht in einen Erfolg umgedeutet. Die originale Enginefehlermeldung samt Traceback und Exitstatus bleibt vollständig erhalten. Sie belegt die fehlende optionale Denoiser-Unterstützung des konkret verwendeten Blenderbuilds; eine Produkt-, Geometrie- oder Shaderursache ist damit nicht belegt.

## Eng begrenzte Anschlusskorrektur

`render_action_snapshot.py` erhält eine ausdrücklich wählbare Option `--denoise on|off`. **Standard bleibt on**, wie im ursprünglichen Renderer. Es gibt keinen stillen Fallback, keine Installation und keine Änderung von Rendergleichungen, Materialdaten, Geometrie, Kamera oder einer Testgrenze. Nur ein ausdrücklich als roher CPU-Proberender gestarteter Lauf darf `--denoise off` wählen. Die tatsächliche Einstellung wird in der Bildquittung als `denoising_requested` und `denoising_enabled` protokolliert.

Die Python-Quelle wurde nach dem schmalen Patch erfolgreich geparst. Das ist kein weiterer Blenderlauf. Ein folgender Versuch benötigt den gesondert freigegebenen Slot, denselben unveränderten Snapshot, erneuten Ressourcen-Vorabcheck und identische 640×360/8Samples/2Threads/120s-Grenzen. Ein verrauschtes Probe-Bild kann Szene und Bildaufbau beurteilen helfen; es erteilt keine Film- oder Produktionsqualität-Freigabe.

## Rohbelege

`execution.json`, `blender.log.gz`, `resources.json` und `preflight.json` sind unveränderte vollständige Dateien dieses roten Versuchs. `run_one_frame.py` ist der tatsächlich dafür verwendete äußere Aufruf-/Ressourcenbeobachter. Er änderte weder das PCK noch den grünen Szenensnapshot. Die Ressourcenwerte sind Beobachtungen; sie sind keine Diagnose oder ein Ausschluss eines allgemeinen OOM-Problems.

Das vollständige Originalprotokoll ist verlustfrei gzip-komprimiert; nach dem Entpacken stimmt sein SHA-256 weiterhin mit der ursprünglichen Ausführungsquittung überein. Die ursprüngliche unkomprimierte Datei bleibt außerdem im isolierten /run-Versuchsverzeichnis erhalten.
