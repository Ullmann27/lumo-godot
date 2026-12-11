extends RefCounted
## Teaching model entries. IDs 0–7 (planets) and 8 (Sun) stay stable.
## Positions are frozen teaching poses, not measured locations or live orbits.
const MOON_ID := 9
const VESTA_ID := 10
const CENTERS := [Vector3(6.0, 0.5, -3.15), Vector3(12.0, 1.2, -58.0)]
const EARTH_RADIUS_RATIO := 0.273
const VESTA_RADIUS := 0.68 # Deliberately enlarged so it can be found/approached.
const NAMES := ["Mond", "Vesta"]
const FACTS := [
	"Mond · Er umkreist die Erde. Er braucht für eine Drehung ungefähr so lange wie für einen Umlauf. Deshalb sehen wir von der Erde aus fast immer dieselbe Seite. Im Mittel ist er 384.400 Kilometer von der Erde entfernt.",
	"Vesta · Dieser felsige Asteroid gehört zum Hauptgürtel zwischen Mars und Jupiter. Die Raumsonde Dawn umrundete und untersuchte Vesta. Sein mittlerer Durchmesser beträgt ungefähr 530 Kilometer.",
]
const SCALE_NOTE := "Modell: Entfernungen verkürzt, kleine Körper und Felsbrocken zur besseren Sicht vergrößert. Die Positionen zeigen keine Live-Umlaufbahnen."
