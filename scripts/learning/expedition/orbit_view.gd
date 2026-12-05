extends Camera3D
## Orbit um den lokalen Ursprung. Auch ohne Gesten vollständig bedienbar.

var longitude := 0.0
var latitude := 0.12
var distance := 3.9
var excursion := 0.0


func turn(horizontal: float, vertical: float) -> void:
	longitude = wrapf(longitude + horizontal, -PI, PI)
	latitude = clampf(latitude + vertical, -1.36, 1.36)
	refresh()


func zoom_by(factor: float) -> void:
	distance = clampf(distance * factor, 2.8, 6.2)
	refresh()


func orient(azimuth: float, elevation: float) -> void:
	longitude = azimuth
	latitude = elevation
	refresh()


func refresh() -> void:
	var outward := Vector3(sin(longitude) * cos(latitude), sin(latitude), cos(longitude) * cos(latitude))
	position = outward * (distance + excursion)
	look_at(Vector3.ZERO)
	# Versetzte Bildachse: links bleibt Raum für Orientierung und Fundkarte.
	rotate_object_local(Vector3.UP, 0.16)
	rotate_object_local(Vector3.RIGHT, -0.06)
