extends RefCounted
## Sternwarten-Gipfel – Bauwerke und Kulisse (aus stern_environment.gd aufgerufen):
## Böschungen, Wildbach mit Steinbrücke, Sternenstollen, Gratweg am Sternenkessel, Sternwarte
## mit drehender Kuppel und Lichtstrahl, Tannen und Felsen, Hütten, Starttor, Sternschnuppen.
## Maße aus stern_course.gd. Felsmodule: vorhandene Blender-Module der Signatur-Strecken.
const ROCK_DIR: String = "res://assets/kart/signature/vulkanexpress/"
const WATER = preload("res://assets/shaders/signature/signature_water.gdshader")
const FONT = preload("res://assets/fonts/Nunito-Black.ttf")
const STONE: Color = Color("9a948c")
const WOOD: Color = Color("a9683c")
const LAMP: Color = Color("ffe2a0")


static func build(env) -> void:
	env.skirts(Color("7d7a80"), func(d: float) -> bool: return _open(env, d))
	gorge(env)
	tunnel(env)
	gratweg(env)
	observatory(env)
	star_lake(env)
	mist(env)
	forest(env)
	huts(env)
	start_gate(env)
	meteors(env)


static func _open(env, d: float) -> bool:
	for entry in env.course.TUNNELS:
		if d > float(entry.start) - 1.0 and d < float(entry.end) + 1.0:
			return false
	return true


## Aufrechte Lage neben der Fahrbahn: +z zeigt zur Straße (side = Seite des Bauwerks).
static func _facing(world, metres: float, side: float) -> Basis:
	var across: Vector3 = world.frame(metres).x
	var front: Vector3 = (Vector3(across.x, 0.0, across.z) * -side).normalized()
	return Basis(Vector3.UP.cross(front), Vector3.UP, front)


## Schild am Fahrbahnrand, der anfahrenden Fahrerin zugewandt.
static func signpost(env, metres: float, lateral: float, text: String, colour: Color) -> void:
	var world = env.world
	var basis: Basis = world.frame(metres)
	var foot: Vector3 = world.position_at(metres, lateral)
	world._prop("box", foot + basis.y * 1.5, Vector3(0.24, 3.0, 0.24), Color("e8e2d6"), basis)
	world._prop("box", foot + basis.y * 3.9, Vector3(6.4, 2.3, 0.18), colour, basis)
	var label := Label3D.new()
	label.name = "Schild_%d" % roundi(metres)
	label.font = FONT
	label.font_size = 64
	label.pixel_size = 0.0115
	label.text = text
	label.modulate = Color("fffaf0")
	label.outline_size = 10
	label.outline_modulate = Color("2a2233")
	label.transform = Transform3D(basis, foot + basis.y * 3.9 + basis.z * 0.14)
	label.visibility_range_end = 170.0
	env.add_child(label)


# ------------------------------------------------------------------ Wildbach und Steinbrücke


static func gorge(env) -> void:
	var world = env.world
	var span: Vector2 = env.course.GORGE
	var along := Vector3(env.creek_direction.x, 0.0, env.creek_direction.y)
	var origin := Vector3(env.creek_origin.x, env.creek_level, env.creek_origin.y)
	var path: Array = []
	for k in range(-12, 13):
		path.append(origin + along * float(k) * 20.0)
	env.mesh_node(
		"Wildbach",
		env.path_ribbon(path, 8.5),
		env.shader_material(
			WATER,
			{
				"deep": Color("1c5f86"),
				"shallow": Color("63cbd9"),
				"wave_height": 0.08,
				"glint": 0.9
			}
		),
		0.0,
		false
	)
	# Brückenpfeiler bis in das Bachbett und eine niedrige Brüstung mit Laternen.
	var d: float = span.x + 10.0
	while d < span.y - 6.0:
		var basis: Basis = world.frame(d)
		for side in [-4.6, 4.6]:
			world._prop(
				"box", world.position_at(d, side) - basis.y * 6.6, Vector3(2.6, 12.4, 2.6), STONE, basis
			)
		world._prop(
			"box", world.position_at(d) - basis.y * 1.0, Vector3(13.6, 1.3, 3.4), STONE.darkened(0.1), basis
		)
		d += 18.0
	d = span.x - 4.0
	var index: int = 0
	while d < span.y + 4.0:
		var basis: Basis = world.frame(d)
		var half: float = world.road_width_at(d) * 0.5
		for side in [-1.0, 1.0]:
			var post: Vector3 = world.position_at(d, side * (half + 0.3))
			world._prop("box", post + basis.y * 0.45, Vector3(0.55, 0.9, 3.0), STONE, basis)
			if index % 6 == 0:
				world._prop("box", post + basis.y * 1.5, Vector3(0.2, 1.3, 0.2), Color("4a4650"), basis)
				world._prop("ball", post + basis.y * 2.3, Vector3.ONE * 0.2, LAMP, basis, true)
		d += 3.0
		index += 1


# ------------------------------------------------------------------ Sternenstollen


static func tunnel(env) -> void:
	var world = env.world
	var entry: Dictionary = env.course.TUNNELS[0]
	var a: float = float(entry.start)
	var b: float = float(entry.end)
	var ceiling: float = float(entry.ceiling)
	env.vault(a, b, ceiling, 2.2, 0.8, Color("4d4860"))
	for at in [a, b]:
		var portal: Node3D = env.place(
			ROCK_DIR + "tunnel_portal.glb",
			at,
			0.0,
			1.35,
			0.0 if at == a else 180.0,
			world.position_at(at).y - 0.5
		)
		portal.name = "Stollenportal_%d" % roundi(at)
	# Sternlampen an den Wänden, Funkelsteine an der Decke, Kristalle am Rand.
	var d: float = a + 6.0
	var index: int = 0
	while d < b - 4.0:
		var basis: Basis = world.frame(d)
		var half: float = world.road_width_at(d) * 0.5
		for side in [-1.0, 1.0]:
			world._prop(
				"ball",
				world.position_at(d, side * (half + 1.3)) + basis.y * 3.2,
				Vector3.ONE * 0.2,
				LAMP,
				basis,
				true
			)
		for k in range(3):
			var lateral: float = sin(d * 1.7 + float(k) * 2.1) * (half - 0.5)
			var lift: float = ceiling * pow(sin(acos(clampf(lateral / (half + 2.2), -1.0, 1.0))), 0.6)
			world._prop(
				"ball",
				world.position_at(d + float(k) * 2.6, lateral) + basis.y * (lift - 0.9),
				Vector3.ONE * (0.14 + 0.05 * float(k)),
				Color("bfe6ff") if (index + k) % 2 == 0 else Color("ffe9a8"),
				basis,
				true
			)
		if index % 3 == 1:
			var crystal_side: float = -1.0 if index % 2 == 0 else 1.0
			env.place(
				ROCK_DIR + "crystal_cluster.glb", d, crystal_side * (half + 1.2), 0.5, d * 7.0, NAN, 0.8
			)
		if not env.low() and index % 4 == 0:
			var light := OmniLight3D.new()
			light.name = "Stollenlicht_%d" % roundi(d)
			light.light_color = Color("ffdca6")
			light.light_energy = 2.4
			light.omni_range = 24.0
			light.shadow_enabled = false
			light.position = world.position_at(d) + basis.y * 5.5
			env.add_child(light)
		d += 8.0
		index += 1


# ------------------------------------------------------------------ Gratweg


static func gratweg(env) -> void:
	var world = env.world
	var split: Dictionary = env.course.SPLITS[0]
	var edge: Dictionary = env.course.OPEN_EDGES[0]
	# Felsgrat zwischen breiter Gipfelstraße und Gratweg, darauf Laternen.
	var d: float = float(split.start) + 3.0
	var index: int = 0
	while d < float(split.end) - 2.0:
		env.place(
			ROCK_DIR + "basalt_columns.glb", d, float(split.lateral), 0.43 + 0.08 * sin(d * 0.7), d * 13.0, NAN, 0.8
		)
		if index % 4 == 0:
			var basis: Basis = world.frame(d)
			world._prop(
				"ball",
				world.position_at(d, float(split.lateral)) + basis.y * 3.3,
				Vector3.ONE * 0.26,
				LAMP,
				basis,
				true
			)
		d += 4.1
		index += 1
	# Offene Kante zum Sternenkessel: gelb-schwarze Warnstreifen und eine rote Leuchtlinie.
	d = float(edge.start)
	index = 0
	while d < float(edge.end):
		var basis: Basis = world.frame(d)
		var half: float = world.road_width_at(d) * 0.5
		var side: float = float(edge.side)
		world._prop(
			"box",
			world.position_at(d + 1.0, side * (half - 0.55)) + basis.y * 0.04,
			Vector3(0.9, 0.07, 2.0),
			Color("ffd23a") if index % 2 == 0 else Color("1b1d26"),
			basis,
			index % 2 == 0
		)
		world._prop(
			"box",
			world.position_at(d + 1.0, side * (half - 0.05)) + basis.y * 0.03,
			Vector3(0.1, 0.06, 2.02),
			Color("ff4a3c"),
			basis,
			true
		)
		d += 2.0
		index += 1
	# Wegweiser vor der Gabelung: links schmal und mutig, rechts breit und sicher.
	var at: float = float(split.start) - 44.0
	var edge_half: float = world.road_width_at(at) * 0.5
	signpost(env, at, -(edge_half + 3.6), "GRATWEG\nschmal · kein Geländer", Color("d9792b"))
	signpost(env, at, edge_half + 3.6, "AUSSICHTSPUNKT\nTempo 126 · breite Spur", Color("3f8f5a"))
	# Torbogen aus Laternen über der Einfahrt in den Gratweg.
	var gate: float = float(split.start) + 6.0
	var gate_basis: Basis = world.frame(gate)
	var gate_half: float = world.road_width_at(gate) * 0.5
	for lateral in [float(split.lateral) - 1.4, -(gate_half - 0.3)]:
		var foot: Vector3 = world.position_at(gate, lateral)
		world._prop("box", foot + gate_basis.y * 2.4, Vector3(0.3, 4.8, 0.3), Color("d9792b"), gate_basis)
		world._prop("ball", foot + gate_basis.y * 5.0, Vector3.ONE * 0.3, LAMP, gate_basis, true)
	world._prop(
		"box",
		world.position_at(gate, (float(split.lateral) - 1.4 - gate_half + 0.3) * 0.5) + gate_basis.y * 4.9,
		Vector3(gate_half - 0.3 + float(split.lateral) - 1.4, 0.3, 0.3),
		Color("d9792b"),
		gate_basis,
		true
	)


# ------------------------------------------------------------------ Sternwarte


static func _part(
	env, parent: Node3D, part_name: String, mesh: Mesh, surface: Material, at: Vector3
) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = surface
	node.position = at
	if env.low():
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _cylinder(top: float, bottom: float, height: float, segments: int = 28) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func _dome(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = 32
	mesh.rings = 12
	return mesh


static func observatory(env) -> void:
	var at: Vector3 = env.observatory
	var root := Node3D.new()
	root.name = "Sternwarte"
	root.position = Vector3(at.x, env.ground_height(at.x, at.z) - 1.6, at.z)
	env.add_child(root)
	var plaster: StandardMaterial3D = env.material(Color("efe9dd"), 0.75)
	var shell: StandardMaterial3D = env.material(Color("f6f8fd"), 0.35, 0.2)
	var brass: StandardMaterial3D = env.material(Color("d2a04a"), 0.4, 0.55)
	var dark: StandardMaterial3D = env.material(Color("1b2444"), 0.6)
	var glow: StandardMaterial3D = env.material(Color("ffd27a"), 0.5, 0.0, 1.5)
	_part(env, root, "Terrasse", _cylinder(25.0, 27.0, 2.4), env.material(STONE, 0.9), Vector3(0, 1.2, 0))
	_part(env, root, "Rundbau", _cylinder(17.0, 18.4, 12.0), plaster, Vector3(0, 8.4, 0))
	_part(env, root, "Fensterband", _cylinder(17.75, 17.95, 2.0), glow, Vector3(0, 9.6, 0))
	_part(env, root, "Kranz", _cylinder(18.3, 18.3, 0.9), brass, Vector3(0, 14.6, 0))
	# Kuppel mit Spalt und Fernrohr dreht sich langsam (stern_environment._race_tick).
	var pivot := Node3D.new()
	pivot.name = "Kuppel"
	pivot.position = Vector3(0, 15.0, 0)
	var approach: Vector3 = env.world.position_at(float(env.course.SUMMIT.x)) - at
	pivot.rotation.y = atan2(approach.x, approach.z)
	root.add_child(pivot)
	env.dome_pivot = pivot
	_part(env, pivot, "Schale", _dome(17.0), shell, Vector3.ZERO)
	for k in range(6):
		var elevation: float = deg_to_rad(16.0 + float(k) * 13.0)
		var plate := BoxMesh.new()
		plate.size = Vector3(5.2, 0.7, 4.3)
		var strip: MeshInstance3D = _part(
			env,
			pivot,
			"Spalt%d" % k,
			plate,
			dark,
			Vector3(0, sin(elevation), cos(elevation)) * 17.05
		)
		strip.rotation.x = PI * 0.5 - elevation
	var aim: float = deg_to_rad(50.0)
	var axis := Vector3(0, sin(aim), cos(aim))
	var tube: MeshInstance3D = _part(
		env, pivot, "Fernrohr", _cylinder(2.0, 2.7, 15.0, 20), brass, axis * 11.5
	)
	tube.rotation.x = PI * 0.5 - aim
	var lens: MeshInstance3D = _part(
		env,
		pivot,
		"Linse",
		_cylinder(1.85, 1.85, 0.3, 20),
		env.material(Color("9fe9ff"), 0.2, 0.0, 2.2),
		axis * 19.1
	)
	lens.rotation.x = PI * 0.5 - aim
	# Lichtstrahl zu den Sternen: macht die Sternwarte von weitem erkennbar.
	var ray := StandardMaterial3D.new()
	ray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ray.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ray.cull_mode = BaseMaterial3D.CULL_DISABLED
	ray.albedo_color = Color(0.72, 0.9, 1.0, 0.16)
	var beam: MeshInstance3D = _part(
		env, pivot, "Sternenstrahl", _cylinder(5.5, 1.6, 150.0, 16), ray, axis * (19.4 + 75.0)
	)
	beam.rotation.x = PI * 0.5 - aim
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Nebenkuppel, Funkmast mit Blinklicht, Eingang.
	_part(env, root, "Nebenbau", _cylinder(6.5, 7.0, 9.0, 20), plaster, Vector3(25.0, 6.0, 5.0))
	_part(env, root, "Nebenkuppel", _dome(6.5), shell, Vector3(25.0, 10.5, 5.0))
	_part(env, root, "Mast", _cylinder(0.25, 0.45, 26.0, 8), dark, Vector3(-23.0, 14.0, -6.0))
	var bulb := SphereMesh.new()
	bulb.radius = 0.9
	bulb.height = 1.8
	env.beacon = _part(
		env, root, "Blinklicht", bulb, env.material(Color("ff5a4a"), 0.4, 0.0, 3.0), Vector3(-23.0, 27.4, -6.0)
	)
	var door := BoxMesh.new()
	door.size = Vector3(4.2, 5.6, 0.6)
	var entrance: MeshInstance3D = _part(env, root, "Eingang", door, glow, Vector3.ZERO)
	entrance.position = Vector3(sin(pivot.rotation.y), 0, cos(pivot.rotation.y)) * 17.9 + Vector3(0, 5.2, 0)
	entrance.rotation.y = pivot.rotation.y
	if not env.low():
		var light := OmniLight3D.new()
		light.name = "Sternwartenlicht"
		light.light_color = Color("ffd9a0")
		light.light_energy = 3.0
		light.omni_range = 60.0
		light.shadow_enabled = false
		light.position = Vector3(sin(pivot.rotation.y), 0, cos(pivot.rotation.y)) * 26.0 + Vector3(0, 9, 0)
		root.add_child(light)
	env.parts["observatory"] = root


## Sternensee am Grund des Sternenkessels: dunkles Wasser, in dem die Sterne glitzern.
static func star_lake(env) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 58.0
	disc.bottom_radius = 58.0
	disc.height = 0.1
	disc.radial_segments = 36
	var lake: MeshInstance3D = env.mesh_node(
		"Sternensee",
		disc,
		env.shader_material(
			WATER,
			{
				"deep": Color("174e84"),
				"shallow": Color("49c1d6"),
				"wave_height": 0.04,
				"glint": 1.6
			}
		),
		0.0,
		false
	)
	lake.position = Vector3(
		env.kettle.x, env.ground_height(env.kettle.x, env.kettle.z) + 13.5, env.kettle.z
	)


## Teilchen (Anzahl nach Grafikprofil): Gischt über dem Wildbach unter der Steinbrücke und
## Sternenstaub, der aus dem Sternenkessel neben dem Gratweg aufsteigt.
static func mist(env) -> void:
	var along := Vector3(env.creek_direction.x, 0.0, env.creek_direction.y)
	var origin := Vector3(env.creek_origin.x, env.creek_level + 1.0, env.creek_origin.y)
	var spray: Array = []
	for k in [-2.0, -0.7, 0.7, 2.0]:
		var at: Vector3 = origin + along * k * 14.0
		spray.append(Vector4(at.x, at.y, at.z, 5.0))
	env.puffs("Bachgischt", spray, 10, Color(0.95, 0.98, 1.0, 0.45), 4.5, 7.0, 0.25, false, Vector3(0.8, 0, 0.4))
	var lake_y: float = env.ground_height(env.kettle.x, env.kettle.z) + 3.5
	var dust: Array = []
	for k in range(12):
		var angle: float = TAU * float(k) / 12.0
		var reach: float = 14.0 + 16.0 * float(k % 3)
		dust.append(
			Vector4(env.kettle.x + cos(angle) * reach, lake_y, env.kettle.z + sin(angle) * reach, 3.0)
		)
	env.puffs("Sternenstaub", dust, 6, Color(1.0, 0.93, 0.66, 1.0), 0.45, 30.0, 0.12, true, Vector3(0.3, 0, 0.2))


# ------------------------------------------------------------------ Wald, Hütten, Tor


static func forest(env) -> void:
	var world = env.world
	var rng := RandomNumberGenerator.new()
	rng.seed = 27001203
	var tunnel: Dictionary = env.course.TUNNELS[0]
	var edge: Dictionary = env.course.OPEN_EDGES[0]
	var gorge: Vector2 = env.course.GORGE
	var stride: float = 14.0 if env.low() else 8.0
	var d: float = 6.0
	while d < float(world.length):
		d += stride
		if d > float(tunnel.start) - 16.0 and d < float(tunnel.end) + 16.0:
			continue
		if d > gorge.x - 10.0 and d < gorge.y + 10.0:
			continue
		for side in [-1.0, 1.0]:
			if side < 0.0 and d > float(edge.start) - 30.0 and d < float(edge.end) + 30.0:
				continue
			var half: float = world.road_width_at(d) * 0.5
			var lateral: float = side * (half + rng.randf_range(8.0, 52.0))
			var spot: Vector3 = world.position_at(d + rng.randf_range(-3.0, 3.0), lateral)
			var hit: Vector2 = world._nearest_horizontal(Vector3(spot.x, 0.0, spot.z))
			var near: float = float(world._road_distances[int(hit.y)])
			if hit.x < world.road_width_at(near) * 0.5 + 6.0:
				continue
			if near > float(tunnel.start) - 10.0 and near < float(tunnel.end) + 10.0:
				continue
			var ground: float = env.ground_height(spot.x, spot.z)
			var grow: float = rng.randf_range(0.8, 1.5)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			if ground > 60.0 or ground < env.creek_level + 2.0:
				if rng.randf() < 0.45:
					world._prop(
						"rock",
						Vector3(spot.x, ground + 0.5 * grow, spot.z),
						Vector3(3.0, 2.4, 3.4) * grow,
						Color("8d8994").darkened(rng.randf() * 0.2),
						turn
					)
				continue
			world._prop(
				"fir",
				Vector3(spot.x, ground - 0.3, spot.z),
				Vector3(2.7 * grow, 7.2 * grow, 2.7 * grow),
				Color("2f6b45").lerp(Color("3f8552"), rng.randf()),
				turn
			)


static func _hut(env, metres: float, side: float, offset: float) -> void:
	var world = env.world
	var half: float = world.road_width_at(metres) * 0.5
	var foot: Vector3 = world.position_at(metres, side * (half + offset))
	foot.y = env.ground_height(foot.x, foot.z) - 0.4
	var basis: Basis = _facing(world, metres, side)
	world._prop("box", foot + Vector3.UP * 0.6, Vector3(11.6, 1.2, 8.6), STONE, basis)
	world._prop("box", foot + Vector3.UP * 3.4, Vector3(11.0, 4.6, 8.0), WOOD, basis)
	for slope in [-1.0, 1.0]:
		world._prop(
			"box",
			foot + Vector3.UP * 7.0 + basis.z * slope * 2.5,
			Vector3(12.4, 0.5, 6.4),
			Color("5b3a2e"),
			basis * Basis(Vector3.RIGHT, slope * 0.62)
		)
	for window in [-3.4, 0.0, 3.4]:
		world._prop(
			"box",
			foot + Vector3.UP * 3.6 + basis.x * window + basis.z * 4.03,
			Vector3(1.5, 1.6, 0.1),
			LAMP,
			basis,
			true
		)


static func huts(env) -> void:
	_hut(env, 64.0, 1.0, 16.0)
	_hut(env, 610.0, -1.0, 18.0)
	_hut(env, 2046.0, 1.0, 18.0)
	signpost(
		env, 1140.0, env.world.road_width_at(1140.0) * 0.5 + 5.6, "ZUR STERNWARTE\nimmer geradeaus", Color("4a5fb0")
	)


static func start_gate(env) -> void:
	var gate: Node3D = env.place(
		ROCK_DIR + "bridge_tower.glb", -8.0, 0.0, 1.2, 0.0, env.world.position_at(-8.0).y - 0.3
	)
	gate.name = "Starttor"
	var title := Label3D.new()
	title.name = "Streckenname"
	title.font = FONT
	title.font_size = 84
	title.pixel_size = 0.013
	title.text = "STERNWARTEN-GIPFEL"
	title.modulate = Color("fff1cf")
	title.outline_size = 14
	title.outline_modulate = Color("27306b")
	title.position = Vector3(0.0, 12.4, 0.7)
	title.visibility_range_end = 220.0
	gate.add_child(title)


# ------------------------------------------------------------------ Sternschnuppen


static func meteors(env) -> void:
	var world = env.world
	var metres: float = float(env.course.SUMMIT.x)
	var basis: Basis = world.frame(metres)
	var ahead: Vector3 = world.forward(metres)
	var base: Vector3 = world.position_at(metres) + Vector3.UP * 62.0 + ahead * 70.0
	var streak := BoxMesh.new()
	streak.size = Vector3(0.7, 0.7, 34.0)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color("fff3c4")
	shine.emission_enabled = true
	shine.emission = Color("fff3c4")
	shine.emission_energy_multiplier = 2.5
	for index in range(5):
		var from: Vector3 = (
			base + basis.x * (-120.0 + float(index) * 34.0) + Vector3.UP * (38.0 + float(index) * 7.0)
		)
		var to: Vector3 = from + basis.x * 96.0 - Vector3.UP * 46.0
		var node := MeshInstance3D.new()
		node.name = "Sternschnuppe%d" % index
		node.mesh = streak
		node.material_override = shine
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		node.set_meta("from", from)
		node.set_meta("to", to)
		env.add_child(node)
		node.look_at_from_position(from, to, Vector3.UP)
		env.meteors.append(node)
