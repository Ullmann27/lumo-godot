# Meshy-Fernmodelle: Export und unabhängige Binärprüfung

## Ergebnis

Alle 14 unveränderten Originalhüllen besitzen jetzt zwei aus der jeweiligen Originalgeometrie abgeleitete Fernstufen. Die 28 GLBs enthalten insgesamt **6.740.068 Bytes**, **111.996 Dreiecke in LOD1** und **42.000 Dreiecke in LOD2**. Die Einzelgrenzen betragen 8.000 und 3.000 Dreiecke. Keine Datei enthält eine zusätzliche Material- oder Texturbildkopie.

Gemessene Exportdaten: [Produktionsmanifest](../../assets/kart/production/meshy_lods/manifest.json). Tatsächlich abgeschlossener Blender-Lauf: [Originalprotokoll](evidence/fleet_lods/build.log). Unabhängig erneut aus den ausgelieferten Binärdateien gelesen: [Prüfbericht](evidence/fleet_lods/binary_validation.json).

## Ausgelieferte Geometrie

| Design-ID | LOD1-Dreiecke | LOD2-Dreiecke | Größte AABB-Randabweichung relativ zur Quellausdehnung |
|---|---:|---:|---:|
| `blitz` | 7999 | 3000 | 0.3358 % |
| `boru_rally` | 8000 | 3000 | 0.2771 % |
| `comet` | 8000 | 3000 | 0.2029 % |
| `gecko_velo` | 8000 | 3000 | 0.5469 % |
| `glider` | 8000 | 3000 | 0.4759 % |
| `iva_aurora` | 7999 | 3000 | 0.3356 % |
| `koloss` | 8000 | 3000 | 0.3643 % |
| `nala_comet` | 8000 | 3000 | 1.4380 % |
| `noa_tide` | 8000 | 3000 | 1.1059 % |
| `phantom` | 8000 | 3000 | 0.1614 % |
| `stella` | 8000 | 3000 | 0.6732 % |
| `terra` | 7998 | 3000 | 0.7502 % |
| `turbo` | 8000 | 3000 | 0.8011 % |
| `zuri_volt` | 8000 | 3000 | 0.7865 % |

Alle 28 Ableitungen erfüllen die verbindliche AABB-Grenze von 2 %. 21 erfüllen zusätzlich das strengere Ziel von 0,5 %. Diese globale Begrenzung ersetzt keine Sichtprüfung der örtlichen Silhouette und Texturübergänge. Nala Comet LOD2 hat mit 1,4380 % die größte gemessene Randabweichung und bleibt ein gezielter Sichtprüfungspunkt.

## Quellen und Verfahren

- Originalmanifest: SHA-256 `763df5822780b995ceff8b87d927341374141fb3aa8b3a3d6dda4add49c25f31`; alle 14 Originaldateien stimmen nach der Erzeugung weiterhin exakt mit dessen Einzelhashes und Bytezahlen überein.
- Generator: `tools/art/build_meshy_lods.py`, SHA-256 `bbaf22fac8009047c1111459b87567f4098ac530ac6c6325f30ae2ddc34d0241`; Blender 4.3.2, angeforderte Threadzahl 1. Die installierte Blender-Version gibt für ihren eigenen Buildhash `Unknown` zurück; es wird kein anderer Buildhash behauptet.
- Jede Stufe wird getrennt aus dem Original importiert, bereinigt, geometrisch reduziert und ohne Materialien exportiert. Es gibt keine neue UV-Abwicklung und keine separate Skalierung der Fernstufen.
- Ein erneut unabhängig importierter und exportierter Comet ergibt für beide Stufen identische SHA-256-Werte. Dieser Reproduzierbarkeitsnachweis gilt für die hier verwendete Blender-Laufzeit.
- Die dokumentierten 111 referenzierten Nullnormalen in den Originaldateien bleiben als Quellbefund erhalten. Sämtliche Normalen der neuen Ableitungen wurden nach dem Binärexport geprüft und sind gültig.
- Die UV-Korrektur begrenzt ausschließlich nach der Reduktion neu entstandene Überschreitungen der ursprünglichen UV-Grenzen. Die größte Korrektur der Serie beträgt 0,21598 Texel (Terra LOD2); die feste Abbruchgrenze bleibt 0,25 Texel. Nala Comet benötigt 0,01038 Texel in LOD1 und 0,08118 Texel in LOD2.
- Importprofile deaktivieren zusätzliche automatische Godot-LODs, Animationsimport und Lichtkartenbacken. Die Laufzeit soll genau die explizit geprüften Fernstufen und das Originalmaterial derselben Fahrzeugfamilie verwenden.

## Eigenständige Lieferprüfung

```sh
python3 tools/art/validate_meshy_lods.py --report docs/nextgen_refresh_20261129/evidence/fleet_lods/binary_validation.json
```

Diese Prüfung benötigt nur die Python-Standardbibliothek. Sie dekodiert GLB-Header, BufferViews, Accessors und Dreiecksindizes selbst; prüft Original- und Ausgabehashes, realen Dreiecksumfang, endliche Attribute, referenzierte Vertices, Einheitsnormalen, Dreiecksflächen, ursprüngliche UV-Grenzen, AABB-Abweichung, identische Objekttransformation und das Importprofil. Das Ergebnis ist bestanden.

## Weiterführende Abnahme

Dieser Bericht bescheinigt den tatsächlichen Export und seine geometrischen sowie importbezogenen Verträge. Die visuelle Abnahme der geladenen Godot-Fahrzeugfamilien, Materialkontinuität, Rückfallverhalten, Rennen und Android-Geräteverhalten werden durch ihre eigenen Prüfläufe belegt. Der Exportbericht nimmt deren Ergebnisse nicht vorweg.
