# Astronomische Bildquellen für LUMO Weltraum

Diese Dateien laufen vollständig offline als Texturen auf realer 3D-Geometrie. Der Hintergrund ist ein festes Richtungsfeld, keine Kulisse auf begrenztem Radius. Die Texturen sind keine Fernmeldedaten über die aktuelle Position der Himmelskörper.

| Projektdatei | Original und Bearbeitung | Credit |
|---|---|---|
| `gaia_milky_way.webp` (4096×2048) | [Deep Star Maps 2020](https://svs.gsfc.nasa.gov/4851/), [Original EXR, 4K](https://svs.gsfc.nasa.gov/vis/a000000/a004800/a004851/starmap_2020_4k.exr). Equirektangulär, Schwarzpunkt und Tonwertkompression, WebP. Datengrundlage: Gaia DR2, Hipparcos/Tycho. | NASA’s Scientific Visualization Studio; Ernie Wright (STC). Gaia/DPAC, Hipparcos und Tycho (ESA), gemäß Original. |
| `moon_lroc.webp` (2048×1024) | [CGI Moon Kit](https://svs.gsfc.nasa.gov/4720/), [LROC 2K](https://svs.gsfc.nasa.gov/vis/a000000/a004700/a004720/lroc_color_2k.jpg). WebP-Ableitung. | NASA’s Scientific Visualization Studio; Ernie Wright (USRA); NASA/GSFC/LRO/LROC. |
| `mars_viking.webp` (1440×720) | [JPL Planetary Maps: Mars](https://maps.jpl.nasa.gov/tmaps/mars.html), [Viking-Farbmosaik](https://maps.jpl.nasa.gov/tmaps/pix/mar0kuu2.jpg). WebP-Ableitung. | NASA/JPL-Caltech/USGS. |
| `jupiter_opal.webp` (2048×1024) | [Hubble Maps Jupiter in 4K Ultra HD](https://science.nasa.gov/svs/hubble-maps-jupiter-in-4k-ultra-hd/), [OPAL-Farbmosaik 2015a](https://assets.science.nasa.gov/content/dam/science/cds/svs/a010000/a012000/a012021/Hubble_Jupiter_color_global_map_2015a.tif). Von 3600×1800 auf 2048×1024 und WebP. Die unbeobachteten schwarzen Polkappen wurden aus angrenzenden Wolkenfarben illustriert. | NASA, ESA, Amy Simon (NASA Goddard), Michael H. Wong (UC Berkeley), Glenn S. Orton (JPL), OPAL-Programm. |
| `earth_blue_marble.jpg` | Vorhandene Blue-Marble-Datei aus dem übernommenen Bestand, unverändert. | NASA Earth Observatory. |

[NASA Media Usage Guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/) und [JPL Image Use Policy](https://www.jpl.nasa.gov/jpl-image-use-policy/): keine Logos, keine Unterstützung des Produkts behaupten; Originalcredits bei Auslieferung erhalten. Die Quellennotiz ist zusätzlich als Metadatum am Godot-Sternhimmel hinterlegt. Bei Veröffentlichung auch eine im Elternbereich/Atlas erreichbare Quellenanzeige bereitstellen.

Merkur, Venus, Saturn, Uranus und Neptun sind in diesem Stand noch bewusst **illustrative, individuelle prozedurale** Materialien, keine gemessenen Karten. Das Saturn-Ringmodell ist eine dünne Ebene mit einer Lücke für die Cassini-Teilung, kein maßhaltiger Ringscan. Die Sonnenkörnung ist eine Illustration. Der Mond besitzt das gemessene Radiusverhältnis, aber einen für den Flug komprimierten Abstand und keine aktuelle Bahn. Sternkarte und 3D-Sonnensystem stellen verschiedene Maßstabsebenen dar.

## Dateinachweis SHA-256

| Quelle | Original | Abgeleitete Produkttextur |
|---|---|---|
| Himmel | `69b841cd048c2ef35543eb1c5819b322530e78aa4b0cab97ec1de3ef56a4ddcd` | `ad1d4186fa77f200e1d917770df3a9a0435b70184405c6d216eacb03bf4d837c` |
| Mond | `f7130a1822681fa7512d7dcfd40db8c10b9ba4f06777910348698260ed7a2170` | `7a19ad403c1762914b2bda28a5477c04e3b5b497c84be9c2b0505a9e49bbe16b` |
| Mars | `0f9a3faf586ac857623660504e63dd3e2b8358203d8d0c32c27c5fe1585548c6` | `6797c4d3bacb4cea7dd741be5b8b2bce60e34f27d23873c4f1831e6ed31b257d` |
| Jupiter | `c3b915227ef88899a07a2b62584d9303d77d3491b9bb7de8824fb6df4a52f7b2` | `a0349a8a5355e32929f5d0ad574670ba744d907a66549c1b02b1dfad2c800f2f` |

## Eigenständige Nahziele: Mond und 4 Vesta

- **Mond:** [NASA Science – Moon Facts](https://science.nasa.gov/moon/facts/) belegt
  die mittlere Entfernung von 384.400 km und warum dieselbe Mondseite im
  Wesentlichen zur Erde zeigt. Die vorhandene LROC-Karte bleibt unverändert.
  Das Größenverhältnis zur Erde ist etwa 0,273; der Abstand zur Erde ist im
  Modell stark verkleinert. Die feste Startposition ist keine Ephemeride.
- **4 Vesta:** [NASA Science – 4 Vesta](https://science.nasa.gov/solar-system/asteroids/4-vesta/)
  belegt, dass Dawn Vesta umkreiste. Der Durchmesser ist auf ungefähr 530 km
  gerundet ([NASA-Aufnahme](https://science.nasa.gov/photojournal/vestas-surface-comes-into-view/)).
  Das Felsmodell ist eigens prozedural erstellt, nicht aus einem vermessenen
  Vesta-Geländemodell. Seine dargestellte Größe und Lage sind bewusst didaktisch.
- Der [Hauptgürtel liegt zwischen Mars und Jupiter](https://science.nasa.gov/solar-system/asteroids/).
  Die wenigen vergrößerten, gebündelt dargestellten Felsbrocken veranschaulichen
  ihn. Sie sind keine individuellen Katalogobjekte oder Kollisionshindernisse.
  Vesta und Mond sind jeweils echte eigenständige Ziele mit Kollisionsgrenze.
