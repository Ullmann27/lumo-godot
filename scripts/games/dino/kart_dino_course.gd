extends RefCounted
## Eine gemeinsame Bogenlänge für beide Wege. Im Rechtsbogen ist die innere
## Fahrlinie tatsächlich kürzer; weder Zeit noch Rennfortschritt werden verschenkt.
const ID := "dino_schlucht"
const ENTRY := 116.0
const JOIN := 339.0
const PORTAL := 136.0
const EXIT := 310.0
const ROOF := 5.4
const SPLITTER_HEIGHT := 1.1
const RIDGE := 7.0
const TUNNEL_LANE := 14.3
const BRIDGE := 397.0
const SPAN := 58.0
# Offener Linksbogen hinter der Brücke; Gabelung und Tunnel bleiben unüberhöht.
const THRILL_SPECS := [{"kind": "bank", "id": "schluchtkurve", "name": "Schlucht-Steilkurve",
	"at": 564.0, "length": 92.0, "window": 12.0}]
const MENU := {"id": ID, "name": "Dino-Schlucht", "tag": "URWALD · FOSSILIENTUNNEL",
	"color": Color("a8dc78"),
	"description": "Unter Langhälsen zur Schluchtbrücke. Innen führt eine schmale Kristallspur durch den Fossilienfels."}


static func definition() -> Dictionary:
	return {"id": ID, "name": MENU.name, "subtitle": "Expedition ins Tal der Langhälse",
		"accent": MENU.color, "asphalt": Color("80664c"), "sky": Color("4697bd"),
		"horizon": Color("d8e8bc"), "fog": Color("9cbda9"), "sun": Color("ffe6ac"),
		"ground": Color("496c43"), "seed": 4122603, "road_width_m": 14.0,
		"course_revision": "20261206-r2", "points": PackedVector3Array()}


static func make_curve() -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 0.4
	# Die zwei Viertelkreise nach der Geraden haben je 56 m Radius.
	var quarter := 56.0 * 0.55228475
	# Jeder Kontrollpunkt hat gleich lange, genau gegenläufige Griffe (in == -out),
	# wie es kart_argon_coordinate_audit für alle Strecken verlangt. Auf den Geraden
	# ändert die Grifflänge die Form nicht; in den Bögen ab der Kuppe weicht die Linie
	# höchstens 0,5 m von der Fassung vom 06.12. ab (Länge −0,17 m).
	curve.add_point(Vector3(0, 8, 75), Vector3.BACK * 46, Vector3.FORWARD * 46)
	curve.add_point(Vector3(0, 8, -73), Vector3.BACK * quarter, Vector3.FORWARD * quarter)
	curve.add_point(Vector3(56, 8, -129), Vector3.LEFT * quarter, Vector3.RIGHT * quarter)
	curve.add_point(Vector3(112, 8, -73), Vector3.FORWARD * quarter, Vector3.BACK * quarter)
	curve.add_point(Vector3(112, 10, 10), Vector3(0, -0.5, -28), Vector3(0, 0.5, 28))
	# Gemeinsame Kuppe hinter der Brücke, mit waagerechter Tangente am Scheitel.
	curve.add_point(Vector3(136, 16, 103), Vector3(-12, 0, -28), Vector3(12, 0, 28))
	curve.add_point(Vector3(156, 14, 165), Vector3(0, 1.6, -25), Vector3(0, -1.6, 25))
	curve.add_point(Vector3(102, 9, 222), Vector3(29, 0, 0), Vector3(-29, 0, 0))
	curve.add_point(Vector3(40, 8, 208), Vector3(18, 0, 10), Vector3(-18, 0, -10))
	curve.add_point(Vector3(0, 8, 152), Vector3.BACK * 23, Vector3.FORWARD * 23)
	curve.add_point(curve.get_point_position(0), curve.get_point_in(0), curve.get_point_out(0))
	return curve


static func half_width(d: float) -> float:
	return 7.0 + 11.0 * smoothstep(56.0, ENTRY, d) * (1.0 - smoothstep(JOIN, JOIN + 52.0, d))


static func ridge_half(d: float) -> float:
	return 3.5 * smoothstep(0.0, 16.0, minf(d - ENTRY, JOIN - d))


static func covered(d: float) -> bool:
	return d >= PORTAL and d <= EXIT


static func racing_lane(d: float, tunnel: bool) -> float:
	var blend := smoothstep(56.0, ENTRY - 3.0, d) * (1.0 - smoothstep(JOIN + 2.0, JOIN + 52.0, d))
	return (TUNNEL_LANE if tunnel else -2.0) * blend


static func rival_lane(d: float, lane: float, preferred: float, index: int, look: float) -> float:
	if d + look < 56.0 or d > JOIN + 52.0:
		return preferred
	# Nach der Trennspitze ist die tatsächlich gewählte Seite verbindlich.
	var inner := lane > RIDGE if d >= ENTRY else index == 2
	var spread := 0.0 if inner else clampf(preferred, -2.0, 2.0)
	return racing_lane(d + look, inner) + spread


static func contact(world, from: Vector3, to: Vector3, hint: float,
		radius: float = 0.85, height: float = 2.0) -> Dictionary:
	var result := {"position": to, "normal": Vector3.ZERO, "collided": false}
	if hint >= 0.0 and (hint < ENTRY - 18.0 or hint > JOIN + 18.0):
		return result
	var end: Dictionary = world.sample_road(to, hint)
	var half := ridge_half(end.distance)
	if half <= 0.0:
		return result
	var start: Dictionary = world.sample_road(from, hint)
	var up: Vector3 = end.basis.y
	var feet: float = (to - (end.position as Vector3)).dot(up)
	var from_feet: float = (from - (start.position as Vector3)).dot(start.basis.y)
	var roofed := covered(end.distance)
	if minf(feet, from_feet) > (ROOF if roofed else SPLITTER_HEIGHT) or maxf(feet, from_feet) + height < 0.0:
		return result
	var inner: bool = float(start.lateral) > RIDGE
	var edge := RIDGE + (half + radius) * (1.0 if inner else -1.0)
	var side: Vector3 = end.basis.x
	var lane: float = end.lateral
	if (inner and lane < edge) or (not inner and lane > edge):
		result.position += side * (edge - lane)
		result.normal = side if inner else -side
	if inner and roofed:
		var outside := half_width(end.distance) - radius
		if lane > outside:
			result.position -= side * (lane - outside)
			result.normal = -side
		var clearance := feet + height - ROOF
		if clearance > 0.0:
			result.position -= up * clearance
			result.normal = -up
	result.collided = result.normal != Vector3.ZERO
	return result


static func camera_position(world, anchor: Vector3, desired: Vector3, hint: float) -> Vector3:
	if hint < ENTRY - 15.0 or hint > JOIN + 15.0:
		return desired
	var steps := maxi(1, ceili(anchor.distance_to(desired) / 2.0))
	var previous := anchor
	for i in range(1, steps + 1):
		var next := anchor.lerp(desired, float(i) / steps)
		var hit := contact(world, previous, next, hint, 0.24, 0.24)
		if hit.collided:
			return hit.position
		previous = next
	return desired
