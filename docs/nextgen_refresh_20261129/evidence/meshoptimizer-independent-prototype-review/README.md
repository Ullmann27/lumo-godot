# Unabhängiger Review des ursprünglichen Meshoptimizer-Prototyps

Diese Belege dokumentieren tatsächlich vor dem erneuten Executorwechsel ausgeführte Prüfungen. Sie sind keine Abnahme eines späteren UV-Collapse-Guards oder neu berechneter Normalen.

`offline-build-original-stdout.json` ist die vollständig gespeicherte Original-Standardausgabe des erfolgreichen unabhängigen Rebuilds. Die drei exakt gepinnten v0.25-Quelldateien wurden zweimal mit demselben lokalen C++-Compiler ohne Downloads kompiliert; beide Bibliotheken und alle vier gegenüber den Prototypen verglichenen Indexpuffer waren jeweils bytegleich. Das beweist Reproduzierbarkeit in diesem konkreten Werkzeugstand, keine plattform- oder compilerübergreifende Bitgleichheit.

Die Normalen-/Doppelfacewerte sind aus den vor dem Reset vollständig gelesenen Ausführungsprotokollen übernommen. Die ursprünglichen lokalen JSON-Dateien sind verloren; es wird weder eine bytegleiche Wiederherstellung dieser Dateien noch ein späterer Neulauf behauptet. Die genauen vier untersuchten Kandidaten stehen mit den zuvor gelesenen Prototyp-Hashes im Bericht.

Die Analyse zeigt, dass die unveränderte Übernahme alter Cornernormalen auf die gröbere finale Geometrie keine Qualitätsgarantie ist. Zusätzlich bestehen neue Überlappungen und Nonmanifoldkanten. Eine pauschale positionsbasierte Face-Löschung würde unterschiedliche UV-Seiten entfernen und den Rest der Topologieprobleme bestehen lassen. Die kommende Korrektur benötigt separate sichtbare Abnahme und harte Grenzen für UV-Gültigkeit, Normalen, Fehlermaß und tatsächlich erreichte Dreieckszahl.
