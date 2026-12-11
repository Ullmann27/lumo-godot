extends "res://scripts/games/kart_signature/kart_signature_environment.gd"
## Sternwarten-Gipfel – Bergwelt im Abendlicht: Tal mit Talstation, Wildbach-Schlucht mit
## Steinbrücke, Almwiesen mit Tannen, Sternenstollen, Sternenkessel mit Gratweg und oben die
## große Sternwarte (drehende Kuppel, Lichtstrahl, Sternschnuppen je Runde).
## Fahrbahn und Kollision: kart_signature_world.gd; Bauwerke: stern_landmarks.gd.
## Felsmodule (Portal, Felsgrat, Kristalle, Starttor) sind die vorhandenen Blender-Module der
## Signatur-Strecken; alles andere entsteht aus Grundformen im Stil der übrigen Kulissen.
const LANDMARKS = preload("res://scripts/games/sternwarte/stern_landmarks.gd")
const SKY_SHADER = preload("res://assets/shaders/signature/sternwarte_sky.gdshader")
const LOOK: Dictionary = {
	"zenith": Color("263a8c"),
	"horizon": Color("ffb98a"),
	"ground": Color("39405e"),
	"ground_horizon": Color("e7a987"),
	"sun_color": Color("ffd9a8"),
	"sun_energy": 1.15,
	"sun_rotation": Vector3(-26, 128, 0),
	"ambient": Color("c3cbe8"),
	"ambient_energy": 0.52,
	"fog": Color("d9b7c0"),
	"fog_density": 0.0006,
	"exposure": 0.95,
	"glow": 0.6,
	"glow_threshold": 1.05,
	"saturation": 1.1,
	"aerial": 0.2,
	"fog_sky": 0.15,
	"fill_color": Color("8fa6ff"),
	"fill_energy": 0.28,
}
## Ansagen [Meter, Schlüssel, Text] vor den großen Stellen (einmal je Runde).
const GUIDE: Array = [
	[230.0, "sprung", "Gleich der Schluchtsprung! Gas halten – unter dir rauscht der Wildbach."],
	[640.0, "serpentinen", "Die Serpentinen! Rechts, links, rechts – vor jeder Kurve kurz vom Gas."],
	[900.0, "stollen", "Hinein in den Sternenstollen! Die Turbofelder liegen in der Mitte."],
	[2140.0, "schikane", "Die Wiesen-Schikane: weich einlenken, dann geht es zum Ziel."],
]
const METEOR_SECONDS: float = 3.6

var observatory: Vector3 = Vector3.ZERO
var kettle: Vector3 = Vector3.ZERO
var lake_level: float = 0.0
var creek_origin: Vector2 = Vector2.ZERO
var creek_direction: Vector2 = Vector2.RIGHT
var creek_level: float = 0.0
## Gipfel und Hügel [Mitte x, Höhe, Mitte z, Radius].
var peaks: Array = []
var dome_pivot: Node3D
var beacon: MeshInstance3D
var meteors: Array[MeshInstance3D] = []
var meteor_clock: float = -1.0


func _scene() -> void:
	_lighting(LOOK)
	environment.sky.sky_material = shader_material(
		SKY_SHADER,
		{"zenith": LOOK.zenith, "horizon": LOOK.horizon, "ground": LOOK.ground}
	)
	_anchors()
	var steps: Array[Callable] = [
		_terrain,
		LANDMARKS.build.bind(self),
	]
	var timing: Array[int] = []
	for step in steps:
		var started: int = Time.get_ticks_usec()
		step.call()
		timing.append((Time.get_ticks_usec() - started) / 1000)
	parts["timing_ms"] = timing
	parts["meteors"] = 0


# ------------------------------------------------------------------ Gelände


## Feste Punkte der Welt aus der fertigen Fahrbahn: Sternwarte in Verlängerung der Anfahrt,
## Sternenkessel in der Mitte der Gipfelkurve, Wildbach quer unter der Steinbrücke.
func _anchors() -> void:
	var summit: Vector2 = course.SUMMIT
	var ahead: Vector3 = world.forward(summit.x)
	observatory = world.position_at(summit.x) + Vector3(ahead.x, 0.0, ahead.z).normalized() * 172.0
	var middle: float = (summit.x + summit.y) * 0.5
	kettle = world.position_at(middle) - world.frame(middle).x * 85.0
	lake_level = world.position_at(middle).y - 12.0
	var gorge: float = (float(course.GORGE.x) + float(course.GORGE.y)) * 0.5
	var bridge: Vector3 = world.position_at(gorge)
	var across: Vector3 = world.frame(gorge).x
	creek_origin = Vector2(bridge.x, bridge.z)
	creek_direction = Vector2(across.x, across.z).normalized()
	creek_level = bridge.y - 10.5
	var tunnel: Dictionary = course.TUNNELS[0]
	var hill: Vector3 = world.position_at((float(tunnel.start) + float(tunnel.end)) * 0.5)
	var low_corner := Vector2(INF, INF)
	var high_corner := Vector2(-INF, -INF)
	for sample in world._road_samples:
		low_corner = Vector2(minf(low_corner.x, sample.x), minf(low_corner.y, sample.z))
		high_corner = Vector2(maxf(high_corner.x, sample.x), maxf(high_corner.y, sample.z))
	parts["bounds"] = Rect2(low_corner, high_corner - low_corner)
	var centre: Vector2 = (low_corner + high_corner) * 0.5
	peaks = [
		[observatory.x, 24.0, observatory.z, 46.0],
		[hill.x, 20.0, hill.z, 70.0],
		[centre.x - 40.0, 120.0, low_corner.y - 190.0, 150.0],
		[high_corner.x + 190.0, 90.0, centre.y - 120.0, 130.0],
		[high_corner.x + 150.0, 70.0, high_corner.y - 80.0, 110.0],
		[low_corner.x - 190.0, 105.0, centre.y - 60.0, 140.0],
		[low_corner.x - 150.0, 60.0, high_corner.y + 60.0, 120.0],
		[centre.x + 60.0, 55.0, high_corner.y + 200.0, 130.0],
		[centre.x - 30.0, 26.0, centre.y + 80.0, 120.0],
	]


## Natürliches Gelände: Tal im Süden, Berg im Norden, Gipfel ringsum, Kessel und Bachtal.
func _natural(x: float, z: float) -> float:
	var north: float = smoothstep(150.0, -950.0, z)
	var h: float = 13.0 + 43.0 * north + sin(x * 0.013) * 3.5 + cos(z * 0.011 + x * 0.004) * 4.0
	for peak in peaks:
		var dx: float = x - float(peak[0])
		var dz: float = z - float(peak[2])
		var radius: float = float(peak[3])
		var square: float = (dx * dx + dz * dz) / (radius * radius)
		if square < 9.0:
			h += float(peak[1]) * exp(-square)
	var kx: float = x - kettle.x
	var kz: float = z - kettle.z
	var radius: float = sqrt(kx * kx + kz * kz)
	h -= 54.0 * exp(-radius * radius / 3844.0)
	# A mountain tarn has a bank at the waterline. Bury the edge of the
	# water mesh while leaving the view into the basin open from the bend.
	var bank: float = smoothstep(38.0, 57.0, radius) * (1.0 - smoothstep(60.0, 75.0, radius))
	h = lerpf(h, maxf(h, lake_level + 1.4), bank)
	var rel := Vector2(x, z) - creek_origin
	var along: float = absf(rel.dot(creek_direction))
	if along < 330.0:
		var side: float = rel.dot(creek_direction.orthogonal()) / 21.0
		h -= 11.0 * exp(-side * side) * smoothstep(330.0, 230.0, along)
	return h


func _ground(x: float, z: float) -> float:
	var h: float = _natural(x, z)
	var hit: Vector2 = road_hit(x, z)
	if hit.x >= 60.0:
		return h
	var sample: Vector3 = world._road_samples[int(hit.y)]
	var road_y: float = sample.y
	var d: float = float(world._road_distances[int(hit.y)])
	var half: float = world.road_width_at(d) * 0.5
	var tilt: float = half * 0.14
	if world.bank_weight(d) > 0.0:
		tilt = absf(world.frame(d).x.y) * half
	var target: float = road_y - 0.7 - tilt
	var tunnel = _tunnel_at(d)
	if tunnel != null:
		# Der Stollen liegt in einem Einschnitt: innen tief, daneben Fels bis über die Decke.
		if hit.x < half + 4.0:
			return road_y - 1.2
		var cover: float = maxf(h, road_y + float(tunnel.ceiling) + 6.0)
		return lerpf(road_y - 1.2, cover, smoothstep(half + 4.0, half + 12.0, hit.x))
	if d > float(course.GORGE.x) and d < float(course.GORGE.y):
		# Unter der Steinbrücke liegt das Bachtal.
		target = minf(h, road_y - 9.5)
	var edge: Dictionary = course.OPEN_EDGES[0]
	if d > float(edge.start) - 8.0 and d < float(edge.end) + 8.0:
		# Sternenkessel: links der Gratkante fällt der Fels sofort ab.
		var lateral: float = (Vector3(x, sample.y, z) - sample).dot(world.frame(d).x)
		if lateral < -6.0:
			return minf(h, road_y - 6.0 - maxf(0.0, -lateral - half) * 1.3)
	return lerpf(target, h, smoothstep(half + 6.0, half + 34.0, hit.x))


func ground_height(x: float, z: float) -> float:
	return _ground(x, z)


func _ground_colour(x: float, z: float, h: float) -> Color:
	var meadow := Color("6f9a52").lerp(Color("4f7f47"), 0.5 + 0.5 * sin(x * 0.043 + z * 0.031))
	var rock := Color("7f7a86").lerp(Color("66606e"), 0.5 + 0.5 * sin(x * 0.07 - z * 0.05))
	var colour: Color = meadow.lerp(rock, smoothstep(56.0, 76.0, h + sin(x * 0.09) * 4.0))
	colour = colour.lerp(Color("f2f4fb"), smoothstep(92.0, 118.0, h))
	# Bachbett und Kesselgrund: dunkler, kühler Stein.
	var kx: float = x - kettle.x
	var kz: float = z - kettle.z
	colour = colour.lerp(Color("454262"), smoothstep(72.0, 34.0, sqrt(kx * kx + kz * kz)) * 0.85)
	colour = colour.lerp(Color("6d6a62"), smoothstep(creek_level + 4.0, creek_level + 0.5, h) * 0.8)
	return colour


func _terrain() -> void:
	var bounds: Rect2 = parts.bounds
	var centre: Vector2 = bounds.get_center()
	var size: float = maxf(bounds.size.x, bounds.size.y) + 480.0
	var cells: int = 140 if low() else (190 if tier == "medium" else 220)
	terrain("Sternwartenberg", centre, size, cells, _ground, _ground_colour)
	# Ferner Talboden: der Blick über den Geländerand fällt nie ins Leere.
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(7000, 7000)
	var floor_node: MeshInstance3D = mesh_node(
		"Talboden", floor_mesh, material(Color("4a6650"), 1.0), 0.0, false
	)
	floor_node.position = Vector3(centre.x, 2.0, centre.y)


# ------------------------------------------------------------------ Ereignisse


func start_meteors() -> void:
	meteor_clock = 0.0
	parts["meteors"] = int(parts.get("meteors", 0)) + 1


func _advance_meteors(delta: float) -> void:
	if meteor_clock < 0.0:
		return
	meteor_clock += delta
	for index in range(meteors.size()):
		var streak: MeshInstance3D = meteors[index]
		var t: float = (meteor_clock - float(index) * 0.38) / 1.5
		streak.visible = t > 0.0 and t < 1.0
		if not streak.visible:
			continue
		var from: Vector3 = streak.get_meta("from")
		var to: Vector3 = streak.get_meta("to")
		streak.position = from.lerp(to, t)
	if meteor_clock > METEOR_SECONDS:
		meteor_clock = -1.0
		for streak in meteors:
			streak.visible = false


func _race_tick(game: Node, delta: float) -> void:
	var distance: float = float(game.get("distance"))
	var local: float = fposmod(distance, float(world.length))
	for entry in GUIDE:
		if local > float(entry[0]) and local < float(entry[0]) + 60.0:
			_announce(game, str(entry[1]), str(entry[2]))
	var call: float = float(course.METEOR_CALL)
	if local > call and local < call + 80.0:
		if _announce(
			game, "meteor", "Schau nach vorn: Sternschnuppen über der Sternwarte!", "hum", -8.0
		):
			start_meteors()
	_advance_meteors(delta)
	if dome_pivot != null:
		dome_pivot.rotation.y += delta * 0.1
	if beacon != null:
		beacon.visible = fmod(float(game.get("elapsed")), 1.6) < 0.8


func celebrate_finish() -> void:
	start_meteors()
