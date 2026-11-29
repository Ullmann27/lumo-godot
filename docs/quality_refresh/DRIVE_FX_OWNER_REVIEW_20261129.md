# Boost-Darstellungsbesitz: begrenzte Prüfung am 29.11.2026

## Ergebnis und Grenzen

**Implementiert; 50 konkrete Zustandsassertionen unter Godot 4.6.3 bestanden; sauberes Gesamtgate noch offen.**
Der reale Sonnenhafen-Rennaufbau und seine echten Kart-/Effektknoten wurden verwendet.
Der anschließend gemeldete Ressourcenrest beim Prozessende verhindert eine Gesamtfreigabe.
Der weitere Diagnoseversuch endete durch SIGKILL; dessen Ursache ist nicht belegt.

## Konkrete Korrekturen

- Die Spielerflamme verwendet die orthonormalisierte tatsächliche globale Kartbasis einschließlich senkrechter und über Kopf gerichteter Fahrt.
- Sichtbare Flammen, Boostpartikel und Backfire teilen dieselbe Prüfung: Instanz gültig, Node3D im SceneTree, nicht zur Freigabe vorgemerkt.
- Metadatenbesitz wird nur für tatsächlich verwendbare Auspuffanker vergeben. Eine entfernte Instanz kann ihren früheren Besitz nicht erneuern.
- Fehlt ein verwendbarer Spieler, werden vorherige Ansprüche freigegeben und das verbliebene Flammen-MultiMesh samt Licht geleert.
- Pause behält den eingefrorenen bestehenden Besitzer; Reset/Teardown entfernen ausschließlich den eigenen Besitz.
- Fahrzeugdatei und Materialbesitz wurden bei dieser Korrektur unverändert erhalten.

## Verwendete Quellen

| Datei | Tatsächlicher Git-Blob |
|---|---|
| scripts/games/kart_fx/kart_drive_fx.gd | 44481710a509f6bbd4793758b6768f594b1e7c9a |
| scripts/tests/kart_drive_fx_regression.gd | bc3b28de1420751384097dd763af1b02ca3298e8 |
| scripts/games/kart_vehicle.gd | 9bcb8a3d78703feb3802a3c60718c78af28f6a35 |
| scripts/games/kart_production_vehicle.gd | ba9d57032007d395d41be111bd30d541c27c2dd5 |
| assets/shaders/kart_fx_flame.gdshader | 6ee0b7100ea1612f76402e08be9c585e678c4a53 |
| assets/shaders/kart_fx_speedlines.gdshader | 5ce1161ebd469abd7ce1e0d603888de625df9cc1 |

Die Laufzeit meldete `4.6.3.stable.official.7d41c59c4`; Linux, headless/Dummy-Renderer.
Dies belegt Zustandslogik und Szenen-/Ressourcenverhalten, keine Grafikqualität oder Geräte-Bildrate.

## Tatsächlicher Ablauf

1. Die neue Entfernung eines realen Auspuffankers erzeugte zunächst einen echten Fehler in `_boost_effects()`: `get_global_transform` auf einer nicht im Baum befindlichen Instanz. Dieser zusätzliche Verbraucher wurde auf dieselbe gültige Ankerregel umgestellt; Backfire verwendet sie ebenfalls.
2. Der vollständige bestehende FX-Test erreichte danach die High-/Medium-/Low-Budgets ohne weitere gemeldete Assertions- oder Enginefehler. Er lieferte aber keinen abschließenden PASS und wird ausdrücklich nicht als bestanden geführt.
3. Der ausdrücklich ausgewählte Teilumfang `--boost-owner-only` führte echte Vertikal-/Überkopf-Frames, Pause/Resume, abgetrennte und zur Freigabe vorgemerkte Anker, einen fehlenden und einen abgetrennten Spieler, FX-Teardown und ein neues echtes Rennen aus. Ergebnis:
   `[KartDriveFxOwner] PASS 50 checks: actual spatial frame, ownership, pause, anchors, teardown, new race`.
4. Anschließend meldete die Engine ObjectDB-Reste und **12 Ressourcen** beim Ende. Der strenge ProbeRunner brach deshalb mit SIGTERM ab; sein Ergebnis war rot. Der 50er-Marker wird nicht in einen sauberen Exit umgedeutet.
5. Ein nachfolgender verbose-Diagnoseprozess endete nach **9,5059 s mit Exit -9 (SIGKILL)**, ohne PASS-Marker und ohne zuvor gemeldeten GDScriptfehler. Damit liegt kein vollständiger verbose-Ressourcenbefund vor.
6. Zwei kleine isolierte Proben derselben neuen `OwnerFrameProbe`-Unterklasse liefen unter exakt 4.6.3 jeweils mit Exit 0: zuerst Instanziierung/Freigabe, anschließend echter `_ready()`-Aufbau aller Effektknoten, Entfernen aus dem Baum und Freigabe. Beide erzeugten keinen Material-/Ressourcenfehler. Der große Szenenrest wurde dadurch nicht reproduziert; seine Ursache bleibt offen.

## Testhygiene

`_new_race()` prüft nun die tatsächliche Freigabe der vorherigen Szene, bevor deren Nachfolger entsteht.
Ein einzelnes `process_frame` ist keine Freigabebestätigung, da das Signal vor dem Ende der verzögerten Freigaben auftritt.
Die neue Prüfung wartet höchstens vier Frames und scheitert, falls die vorherige Szene dann noch gültig ist.

Der ausdrückliche Teilumfang ersetzt den vollständigen Regressionstest nicht. Ohne `--boost-owner-only` wird weiterhin der vollständige vorhandene Satz ausgeführt.

## Nachvollziehbarer Start

```bash
python3 tools/run_godot_probe.py \
  --timeout 180 \
  --required '[KartDriveFxOwner] PASS' \
  --log /tmp/lumo-boost-owner-states.log \
  -- godot --path . --single-threaded-scene --headless \
  --script res://scripts/tests/kart_drive_fx_regression.gd \
  -- --boost-owner-only
```

Der ausführende Godot-Binary muss explizit auf den oben genannten 4.6.3-Build zeigen.
Eigenes XDG_DATA_HOME verhindert einen Eingriff in reale Spielstände.

## Originalbelege

Die begleitende Datei `evidence/drive_fx_owner_20261129.json` enthält unveränderte vorhandene Rohlogtexte,
deren SHA256/Bytezahl und die tatsächlichen Quellhashes.
Die kleine Unterklassenprobe ist als beobachtete isolierte Diagnose bezeichnet; sie ersetzt keine Rennszene.

Noch offen: sauberes Ende des realen Owner-/vollständigen FX-Gates, tatsächliche Grafikaufnahme mit den neuen Shadern und dem einzelnen Flammenbesitzer, Geräteprüfung.
