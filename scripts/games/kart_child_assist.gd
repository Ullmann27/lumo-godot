extends RefCounted
## Touch response for the child's kart and extra roadside assistance on Entdecken.
## Both only shape steering input; movement itself stays physical.


## Small thumb corrections on a touch display should not throw the kart into
## the rail at speed. Preserve full left/right travel and direct expert input.
## Fahrgefühl 3.12.2026: Die Kennlinie ist eine Potenz statt einer fast geraden
## Mischung. Halber Stick lenkt bei vollem Tempo nur noch rund ein Fünftel bis ein
## Viertel so stark wie der Vollausschlag; der Vollausschlag selbst bleibt erhalten.
static func touch_axis(axis: float, speed: float, difficulty: String) -> float:
	if difficulty == "pro":
		return axis
	var deflection: float = clampf(inverse_lerp(0.12, 1.0, absf(axis)), 0.0, 1.0)
	var pace: float = smoothstep(12.0, 35.0, absf(speed))
	var power: float = lerpf(1.25, 1.9, pace) if difficulty == "gemuetlich" else lerpf(1.15, 1.7, pace)
	return signf(axis) * pow(deflection, power)


## Lenkträgheit in Stickeinheiten je Sekunde: [Einlenken, Zurücklenken].
## Gilt für Gemütlich und Flott. Profi hat keine Lenkträgheit (siehe follow()).
static func follow_rates(speed: float, difficulty: String) -> Vector2:
	var pace: float = smoothstep(12.0, 35.0, absf(speed))
	if difficulty == "gemuetlich":
		return Vector2(lerpf(8.0, 4.0, pace), lerpf(12.0, 8.0, pace))
	return Vector2(lerpf(9.0, 5.0, pace), lerpf(12.0, 9.0, pace))


## Kurze Lenkträgheit: Der gefahrene Lenkwert folgt der Eingabe mit begrenztem Tempo,
## gleich ob sie vom Daumen, von Tasten oder vom Gamepad kommt. Ein Zucken von einer
## Zehntelsekunde reißt das Kart dadurch nicht mehr quer; ein gehaltener Vollausschlag
## steht bei vollem Tempo nach 0,20 s (Flott) bis 0,25 s (Gemütlich) ganz an. Zurück
## zur Mitte geht es schneller als hinein, ein Gegenlenken läuft durch die Mitte.
## Profi: Die Eingabe wirkt im selben Bild, ohne Kennlinie und ohne Trägheit.
static func follow(current: float, wanted: float, speed: float, difficulty: String, delta: float) -> float:
	if difficulty == "pro":
		return wanted
	var rates: Vector2 = follow_rates(speed, difficulty)
	if current * wanted < 0.0:
		return move_toward(current, 0.0, rates.y * delta)
	if absf(wanted) > absf(current):
		return move_toward(current, wanted, rates.x * delta)
	return move_toward(current, wanted, rates.y * delta)


## Steering help at the road edge, for the child's kart: it grows
## smoothly from 27 % to 43 % of the road width, turns the nose back along the
## road and pushes harder the faster the kart drifts towards the rail. A child
## already steering away from the edge is never overruled.
## [param correction] road heading minus kart heading (rad), [param sideways]
## lateral velocity in road-right direction (m/s).
static func edge_assist(
	axis: float, lane: float, road_width: float, correction: float, sideways: float
) -> float:
	var side: float = signf(lane)
	var weight: float = smoothstep(road_width * 0.27, road_width * 0.43, absf(lane))
	if weight <= 0.0 or side == 0.0:
		return axis
	var toward_rail: float = clampf(sideways * side / 6.0, 0.0, 1.0)
	var assisted: float = clampf(
		axis - correction * 0.8 - side * (0.30 + 0.6 * toward_rail), -1.0, 1.0
	)
	if axis * side < 0.0 and absf(axis) > absf(assisted):
		assisted = axis
	return lerpf(axis, assisted, weight)
