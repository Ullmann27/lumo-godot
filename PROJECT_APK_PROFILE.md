# APK-Projektprofil: LUMO Godot

Stand: 30.11.2026. Zusammen mit dem [gemeinsamen Standard](docs/APK_PRODUCTION_AND_DELIVERY.md) und den bestehenden nativen Qualitätsregeln lesen.

## Quelle und richtiger Einstieg

Dieser PR richtet sich an den unten genannten aktiven Produktzweig. Er bleibt
unzusammengeführt; die aktive Quellrevision und vorhandene Kandidatenpins werden
nicht verschoben. Die separate Dokumentationsübernahme in `main` ersetzt diesen
aktuellen Produktstand nicht.

- GitHub: https://github.com/Ullmann27/lumo-godot
- GitLab-Quellen getrennt erhalten: https://gitlab.com/continuum-devicce-ai-group1/lumo-godot (88341388) und der zusätzliche Import https://gitlab.com/continuum-devicce-ai-group1/lumo-godot-import-20261130 (89650561). Vor Abnahme die im exakten Quellstand erlaubte Repository-Zuordnung prüfen; zwei Repository-Namen sind kein unabhängiger Prüfnachweis.
- Geprüfter aktiver Arbeitszweig: `integration/lumo-android-complete-20261130`, Kopf `8bb33fd06775b6bc00445ed3f3fa9c0c24631140`.
- `main` stand vor der separaten Dokumentationsübernahme in main auf `aebfcd7634fc64dbe20b462bcb6e6bffaa2721b4`. Seine historischen Standalone-Anleitungen sind kein Nachweis des aktuellen integrierten LUMO-Produkts. Dieser Change übernimmt keinen Produktzweig nach main.
- Vor jeder Arbeit aktuelle Branchköpfe und den tatsächlich im LUMO-Lernen-Host gepinnten nativen Commit erneut prüfen.

## Native Produktion und gemeinsame Android-App

Der native Produzent `tools/cloud/lumo_candidate.py` verwendet den bestehenden Import-/Export-/Startweg. Ein vollständiger nativer Kandidat enthält PCK, Sidecar, Quellmanifest und gebundene Prüfergebnisse. Der Android-Host `Ullmann27/lumo-lernen` integriert nur den dort committed Pin über seinen bestehenden `scripts/build_unified_apk.sh`-Weg. Eine zusätzliche eigenständige Spiel-APK ist durch diese Dokumentation nicht nachgewiesen.

Der [native Qualitäts- und Providervertrag](https://github.com/Ullmann27/lumo-godot/blob/8bb33fd06775b6bc00445ed3f3fa9c0c24631140/docs/DUAL_PLATFORM_STANDARD.md), `ci/dual-platform-policy.json`, die vorhandenen Quell-/Ressourcenprüfer und die technischen Veröffentlichungsgates bleiben bestehen. Insbesondere ersetzt ein erfolgreicher PCK-Export keine vollständige Rennen-, Render-, Android-, Geräte- oder Produktabnahme. Bestehende Signierdaten verbleiben an ihrem autorisierten Ort.

## Verhältnis zum tatsächlich ausgelieferten LUMO-2110-Kandidaten

- Eingebetteter nativer Commit: `9616e292c468cea6022351d0eae527248b30d3bf`.
- Native Tree: `52cad126b397c48ee0cba916d00aaa2f2acaf3e0`; verwendete Engine: Godot 4.6.3.
- Eingebettetes PCK: 479107220 Bytes; SHA-256 `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db`.
- Android-Hostcommit: `2f8c667041303768eedf3cf308c98bc511a7101e`.
- Gesamte ARM64-APK: 738346182 Bytes; SHA-256 `1ac422aeccdff015761c9476574474da0754523b2dc188d9df31da446e99e608`.
- Tatsächlicher Ablauf: lokaler Originalbau, vorhandenes vollständiges Paket nach Kopierfehler geprüft, originale APK über Render übertragen und vollständig zurückgelesen. Render war hier Download-Dienst.
- Der neue Arbeitszweig `8bb33fd...` ändert die bereits vorhandenen 2110-Bytes und deren nativen Pin nicht. Neue Integrationsarbeit braucht eigene eindeutig gebundene Kandidaten und Nachweise.

## Sicherung und Auslieferung

Die fertige gemeinsame APK folgt dem Download-, Rücklese- und Fünf-Versionen-Standard des Hosts. Native Originalquellen, Ressourcen, PCK-Provenienz, Branches und Tags werden zusätzlich unabhängig gesichert; sie sind nicht Teil einer automatischen APK-Löschregel. Private Tokens gehören nicht in diesen öffentlichen Quellbaum. Ein historischer oder neuer Testkandidat wird nicht als vollständige Fold7-Abnahme dargestellt.
