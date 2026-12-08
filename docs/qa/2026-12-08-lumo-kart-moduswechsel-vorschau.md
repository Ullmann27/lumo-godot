# LUMO Kart: Moduswechsel darf Vorschau-Reparatur nicht blockieren

Wenn auf dem Rückweg das Vorschau-Kart fehlt und das Kind gleichzeitig
den Modus wechselt, versuchte die Garage, die Nickbewegung am bereits
freigegebenen Kart abzuspielen. Dadurch wurde die Prüfung, die das
fehlende Kart wiederherstellt, in diesem Frame nicht erreicht.

Die Nickbewegung läuft nur bei gültigem Kart und gültigem Fahrer.
Die zuständige Wiederherstellung bleibt aktiv. Der gezielte Test
läuft über den echten Start, einen ausgelösten Ergebnisbildschirm
und die Streckenwahl zurück ins Hauptmenü. Dort entfernt er einmal
kontrolliert das Vorschau-Kart und wechselt im gleichen Frame auf
Zeitfahren. Vor der Korrektur tritt der ungültige Zugriff auf.
Danach stellt die Garage das ausgewählte Comet einmal wieder her,
während der neue Modus erhalten bleibt.

Godot 4.6.3 headless, Start-/Menü- und Rennwurzel-Skripte aus
`c6dc43a1`, übrige Ressourcen aus der lokalen Testbasis.
Nicht gefahren: der Abschluss wurde für die gezielte Lebenszyklusprüfung
ausgelöst. Die GPU-Pixel, die Android-Oberfläche und die genaue Ursache
eines konkreten Fold7-Vorfalls sind damit nicht bestätigt. Kein APK-Bau.
