extends RefCounted
const FORK = preload("res://scripts/games/kart_fork.gd")
## Runtime geometry for Apex-Lagune and Tiefenrausch. All coordinates come from
## reference course metres. No decorative controller advances a kart or an event.
const VALLEY = preload("res://scripts/games/kart_valley.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const RAMP = preload("res://scripts/games/track_pieces/kart_ramp_piece.gd")
const ASPHALT = preload("res://assets/shaders/kart_reference_asphalt.gdshader")
const STONE_SHADER = preload("res://assets/shaders/kart_reference_stone.gdshader")
const BAY_VISUALS = preload("res://scripts/games/kart_reference_bay_visuals.gd")
const ARCHITECTURE = preload("res://scripts/games/kart_reference_architecture.gd")
const LIGHTING = preload("res://scripts/games/kart_reference_light_profile.gd")
const WATER = preload("res://assets/shaders/kart_reference_water.gdshader")
const TURF = preload("res://assets/shaders/kart_reference_turf.gdshader")
const NAVY: Color = Color("142b43")
const CYAN: Color = Color("32dce9")
const WHITE: Color = Color("f3f2df")
const RED: Color = Color("e84a42")
const GOLD: Color = Color("ffcc60")
const WOOD: Color = Color("966037")
const STONE: Color = Color("bfa47b")
const CHUNK: float = 160.0
## Strips across the drawn road deck (see _road).
const DECK_COLUMNS: int = 8


static func build(world, geometry_only: bool) -> void:
	var data: Dictionary = world.get_meta(COURSES.META)
	_reference_meshes(world)
	world.road_width = 18.0 if str(world.track_id) == "tiefenrausch" else 14.0
	_road(world, data)
	_branch(world, data)
	_build_jump(world, data.precision_jump)
	var actions: Script = load("res://scripts/games/kart_action_course.gd")
	for pad in world.action.pads:
		actions._build_pad(world, pad, CYAN)
	if not world.loop_layout.is_empty():
		var loop: Script = load("res://scripts/games/kart_physical_loop.gd")
		loop.build_track(world, world.loop_layout, {"deck_color": Color("465361"),
			"chevron_color": CYAN, "edge_color": RED, "wall_color": WOOD,
			"wall_glow": GOLD, "spine_color": Color("4b4041"), "chevron_spacing": 22.0})
	_start_finish(world)
	_navigation(world, data)
	if not geometry_only:
		_lighting(world)
		_clouds(world, data)
		if str(world.track_id) == "apex_lagune":
			_apex(world, data)
		else:
			_mine(world, data)
	world._flush_instances()
	_finish_reference_materials(world)
	ARCHITECTURE.finish(world)
	if not geometry_only:
		_reference_foliage(world)
	# Critical rails/signs are built with the road and are never removed by LOW.
	world.set_meta("reference_environment_built", true)
	world.set_meta("reference_geometry_only", geometry_only)


static func _material(color: Color, roughness: float = 0.65, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _stone_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STONE_SHADER
	material.set_shader_parameter("stone_color", color)
	return material


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.RIGHT,
		uc: Vector2 = Vector2.ONE, ud: Vector2 = Vector2.DOWN) -> void:
	var points: Array[Vector3] = [a, b, c, d]
	var uv: Array[Vector2] = [ua, ub, uc, ud]
	# Godot fronts use clockwise winding. A cull-disabled surface with the
	# opposite winding is still drawn but receives back-face lighting; this
	# made the asphalt almost black and produced unstable shadow stripes.
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (b - a).cross(c - a).dot(normal) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for index: int in order:
		tool.set_normal(normal)
		tool.set_uv(uv[index])
		tool.add_vertex(points[index])


## One 2 m deck span as DECK_COLUMNS strips that share their corner
## vertices (indexed: 2 x (DECK_COLUMNS + 1) vertices instead of 6 per
## strip). Every strip has the corners, normal, UV, winding and diagonal
## _span()/_quad() would give it; kart_world.deck_clearance() relies on that
## diagonal. Returns the next free vertex index of tool.
static func _deck_span(tool: SurfaceTool, a: float, b: float, pa: Vector3, pb: Vector3,
		ba: Basis, bb: Basis, ha: float, hb: float, first: int) -> int:
	var normal: Vector3 = ba.y.lerp(bb.y, 0.5).normalized()
	var near: Array[Vector3] = []
	var far: Array[Vector3] = []
	for column in range(DECK_COLUMNS + 1):
		var u: float = float(column) / float(DECK_COLUMNS) * 2.0 - 1.0
		var at_a: Vector3 = pa + ba.x * (ha * u) + ba.y * 0.0
		var at_b: Vector3 = pb + bb.x * (hb * u) + bb.y * 0.0
		near.append(at_a)
		far.append(at_b)
		tool.set_normal(normal)
		tool.set_uv(Vector2(ha * u, a))
		tool.add_vertex(at_a)
		tool.set_normal(normal)
		tool.set_uv(Vector2(hb * u, b))
		tool.add_vertex(at_b)
	for column in range(DECK_COLUMNS):
		# _quad(left a, right a, right b, left b): diagonal left a -> right b.
		var left_a: int = first + column * 2
		var left_b: int = left_a + 1
		var right_a: int = left_a + 2
		var right_b: int = left_a + 3
		var order: Array[int] = [left_a, right_a, right_b, left_a, right_b, left_b]
		if (near[column + 1] - near[column]).cross(far[column + 1] - near[column]).dot(normal) > 0.0:
			order = [left_a, right_b, right_a, left_a, left_b, right_b]
		for index: int in order:
			tool.add_index(index)
	return first + (DECK_COLUMNS + 1) * 2


static func _new_surface() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _mesh(parent: Node3D, label: String, tool: SurfaceTool, material: Material,
		collision: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = material
	parent.add_child(node)
	if collision and node.mesh != null and node.mesh.get_surface_count() > 0:
		var body := StaticBody3D.new()
		body.name = label + "Collision"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var concave: ConcavePolygonShape3D = node.mesh.create_trimesh_shape()
		concave.backface_collision = true
		shape.shape = concave
		body.add_child(shape)
		parent.add_child(body)
	return node


static func _cuts(data: Dictionary) -> Array[Vector2]:
	var jump: Dictionary = data.precision_jump
	var result: Array[Vector2] = [Vector2(float(jump.gap_start), float(jump.gap_end))]
	var loop: Dictionary = data.loop
	if not loop.is_empty():
		result.append(Vector2(float(loop.start), float(loop.start) + float(loop.route_advance)))
	return result


static func _inside_cut(d: float, cuts: Array[Vector2]) -> bool:
	for cut in cuts:
		if d > cut.x and d < cut.y:
			return true
	return false


static func _road(world, data: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "ReferenceRoad"
	world.add_child(root)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = ASPHALT
	asphalt.set_shader_parameter("road_tint", Color("454d5b") if str(world.track_id) == "apex_lagune" else Color("465361"))
	asphalt.set_shader_parameter("detail_amount", 0.45 if world.low_detail else 1.0)
	asphalt.set_shader_parameter("dampness", 0.0)
	var pale: StandardMaterial3D = _material(WHITE, 0.74)
	var curb: StandardMaterial3D = _material(RED, 0.65)
	var shoulder: StandardMaterial3D = _material(Color("39aeb5"), 0.7)
	var rail: StandardMaterial3D = _material(NAVY, 0.35, 0.4)
	var bright: StandardMaterial3D = _material(CYAN, 0.25, 0.5)
	var foundation: StandardMaterial3D = _material(Color("c3b7a1"), 0.84)
	var cuts: Array[Vector2] = _cuts(data)
	var chunk_count: int = ceili(float(world.length) / CHUNK)
	for chunk_index in range(chunk_count):
		var begin: float = float(chunk_index) * CHUNK
		var end: float = minf(begin + CHUNK, float(world.length))
		var samples: Array[float] = [begin, end]
		for index in range(1, ceili((end - begin) / 2.0)):
			samples.append(minf(end, begin + float(index) * 2.0))
		for cut in cuts:
			if cut.x > begin and cut.x < end:
				samples.append(cut.x)
			if cut.y > begin and cut.y < end:
				samples.append(cut.y)
		samples.sort()
		var deck: SurfaceTool = _new_surface()
		var paint: SurfaceTool = _new_surface()
		var red: SurfaceTool = _new_surface()
		var teal: SurfaceTool = _new_surface()
		var walls: SurfaceTool = _new_surface()
		var caps: SurfaceTool = _new_surface()
		var underside: SurfaceTool = _new_surface()
		var wrote: bool = false
		var deck_vertices: int = 0
		# Road frame, centre line point and width of every sample are evaluated
		# once and shared by all strips of both neighbouring spans. Previously
		# each 2 m span re-evaluated frame() about 48 times through _strip() and
		# position_at(). position_at(d, lateral) is exactly centre + frame.x *
		# lateral, so every vertex, normal and UV stays bit-identical.
		var frames: Array[Basis] = []
		var centres: Array[Vector3] = []
		var halves: Array[float] = []
		for d: float in samples:
			frames.append(world.frame(d))
			centres.append(world.curve.sample_baked(fposmod(d, world.length), true))
			halves.append(world.road_width_at(d) * 0.5)
		for index in range(samples.size() - 1):
			var a: float = samples[index]
			var b: float = samples[index + 1]
			if b - a < 0.001 or _inside_cut((a + b) * 0.5, cuts):
				continue
			wrote = true
			var ba: Basis = frames[index]
			var bb: Basis = frames[index + 1]
			var pa: Vector3 = centres[index]
			var pb: Vector3 = centres[index + 1]
			var ha: float = halves[index]
			var hb: float = halves[index + 1]
			# The deck is 14-16 m wide. As one quad per 2 m it folded along its
			# diagonal wherever the bank changes and lay up to 10 cm above the
			# road between two rows (Apex 1167 m); tyres dipped into that fold.
			# DECK_COLUMNS strips of about 1.9 m follow the road surface. Same
			# vertices on both edges, same UV (lateral metres, distance).
			deck_vertices = _deck_span(deck, a, b, pa, pb, ba, bb, ha, hb, deck_vertices)
			for side: float in [-1.0, 1.0]:
				_span(paint, a, b, pa, pb, ba, bb, side * (ha - 0.28), side * (ha - 0.10), side * (hb - 0.28), side * (hb - 0.10), 0.018)
				var curb_tool: SurfaceTool = red if floori(a / 3.0) % 2 == 0 else paint
				_span(curb_tool, a, b, pa, pb, ba, bb, side * ha, side * (ha + 0.60), side * hb, side * (hb + 0.60), 0.028)
				_span(teal, a, b, pa, pb, ba, bb, side * (ha + 0.60), side * (ha + 1.20), side * (hb + 0.60), side * (hb + 1.20), -0.025)
				var edge := FORK.active(world, (a + b) * 0.5)
				if not edge.is_empty() and edge.side == side and not FORK.separate(edge, (a + b) * 0.5):
					continue
				var left: Vector3 = pa + ba.x * (side * (ha + 0.30))
				var right: Vector3 = pb + bb.x * (side * (hb + 0.30))
				# Open rails retain the view of the coast and supported lower decks.
				for band: Vector2 in [Vector2(0.18, 0.36), Vector2(0.51, 0.65), Vector2(0.83, 0.96)]:
					_quad(walls, left + ba.y * band.x, right + bb.y * band.x,
						right + bb.y * band.y, left + ba.y * band.y, -ba.x * side)
				_quad(caps, left + ba.y * 0.97, right + bb.y * 0.97,
					right + bb.y * 1.04, left + ba.y * 1.04, -ba.x * side)
				if floori(a / 6.0) != floori(b / 6.0):
					world._prop("box", right + bb.y * 0.53, Vector3(0.22, 1.12, 0.24), NAVY, bb)
					if floori(b / 6.0) % 3 == 0:
						world._prop("reference_small_globe", right + bb.y * 1.20, Vector3.ONE * 0.20, GOLD, bb, true)
				_quad(underside, left - ba.y * 0.10, left - ba.y * 0.65,
					right - bb.y * 0.65, right - bb.y * 0.10, ba.x * side)
		if not wrote:
			continue
		var segment := Node3D.new()
		segment.name = "Segment_%04d" % chunk_index
		root.add_child(segment)
		var road: MeshInstance3D = _mesh(segment, "Asphalt", deck, asphalt, true)
		if world.road == null:
			world.road = road
		_mesh(segment, "EdgePaint", paint, pale)
		_mesh(segment, "RedKerbs", red, curb)
		_mesh(segment, "TurquoiseVerge", teal, shoulder)
		_mesh(segment, "ContinuousRail", walls, rail, true)
		_mesh(segment, "RailCap", caps, bright)
		_mesh(segment, "DeckFoundation", underside, foundation)
	world.set_meta("reference_road_chunks", chunk_count)
	world.set_meta("reference_road_gaps", cuts)


## _strip() with the frames and centre points of both ends already known.
static func _span(tool: SurfaceTool, a: float, b: float, pa: Vector3, pb: Vector3,
		ba: Basis, bb: Basis, la: float, ra: float, lb: float, rb: float, rise: float) -> void:
	_quad(tool, pa + ba.x * la + ba.y * rise, pa + ba.x * ra + ba.y * rise,
		pb + bb.x * rb + bb.y * rise, pb + bb.x * lb + bb.y * rise,
		ba.y.lerp(bb.y, 0.5).normalized(), Vector2(la, a), Vector2(ra, a), Vector2(rb, b), Vector2(lb, b))


static func _strip(world, tool: SurfaceTool, a: float, b: float, la: float, ra: float,
		lb: float, rb: float, rise: float) -> void:
	var ba: Basis = world.frame(a)
	var bb: Basis = world.frame(b)
	_quad(tool, world.position_at(a, la) + ba.y * rise, world.position_at(a, ra) + ba.y * rise,
		world.position_at(b, rb) + bb.y * rise, world.position_at(b, lb) + bb.y * rise,
		ba.y.lerp(bb.y, 0.5).normalized(), Vector2(la, a), Vector2(ra, a), Vector2(rb, b), Vector2(lb, b))


static func _build_jump(world, jump: Dictionary) -> void:
	var half: float = world.road_width_at(float(jump.start)) * 0.5
	RAMP.build(world, float(jump.start), float(jump.length), float(jump.height), half,
		{"deck": Color("354452"), "side": NAVY, "paint": CYAN, "profile": "linear"})
	for i in range(4):
		var d: float = float(jump.gap_end) + 3.0 + float(i) * 7.0
		var basis: Basis = world.frame(d)
		for side: float in [-1.0, 1.0]:
			var at: Vector3 = world.position_at(d, side * float(jump.landing_half_width))
			world._prop("box", at + basis.y * 0.05, Vector3(0.24, 0.07, 4.5), CYAN, basis, true)
	_gate(world, float(jump.start) - 55.0, "SPRUNG · ZIEL ANPEILEN", CYAN, 8.8)


static func _start_finish(world) -> void:
	_gate(world, 0.0, "LUMO KART  /  " + str(world.track_name).to_upper(), CYAN, 8.5)
	var half: float = world.road_width_at(0.0) * 0.5
	for row in range(2):
		for col in range(int(half * 2.0 / 0.72)):
			var d: float = 1.0 + float(row) * 0.75
			var lateral: float = -half + 0.4 + float(col) * 0.72
			world._prop("box", world.position_at(d, lateral) + world.frame(d).y * 0.035,
				Vector3(0.72, 0.035, 0.75), WHITE if (col + row) % 2 == 0 else NAVY, world.frame(d))
	for row in range(4):
		for lane in [-1.0, 1.0]:
			var d: float = float(world.length) - 8.0 - row * 8.0
			var at: Vector3 = world.position_at(d, lane * 3.0)
			world._prop("box", at + world.frame(d).y * 0.025, Vector3(2.8, 0.02, 0.12), WHITE, world.frame(d))


static func _gate(world, d: float, label: String, accent: Color, height: float = 7.0) -> void:
	var basis: Basis = world.frame(d)
	var at: Vector3 = world.position_at(d)
	var half: float = world.road_width_at(d) * 0.5 + 1.5
	for side: float in [-1.0, 1.0]:
		world._prop("box", at + basis.x * side * half + basis.y * height * 0.5,
			Vector3(0.75, height, 0.8), NAVY, basis)
		world._prop("box", at + basis.x * side * half + basis.y * height * 0.5 + basis.z * 0.43,
			Vector3(0.15, height - 0.6, 0.08), accent, basis, true)
	world._prop("box", at + basis.y * height, Vector3(half * 2.0 + 1.0, 1.1, 0.7), NAVY, basis)
	world._prop("box", at + basis.y * (height + 0.6), Vector3(half * 2.0 + 1.3, 0.15, 0.9), accent, basis, true)
	world._sign(at + basis.y * height + basis.z * 0.39, basis, label, 0.019)


static func _navigation(world, data: Dictionary) -> void:
	for section in data.sections:
		if float(section.start) < 40.0:
			continue
		_gate(world, float(section.start) + 8.0, str(section.name).to_upper(), GOLD if str(world.track_id) == "tiefenrausch" else CYAN, 9.5)
	for index in range(ceili(float(world.length) / 34.0)):
		var d: float = float(index) * 34.0 + 18.0
		if _inside_cut(d, _cuts(data)):
			continue
		var basis: Basis = world.frame(d)
		var bend: float = basis.x.dot(world.forward(d + 18.0) - world.forward(d))
		if absf(bend) < 0.025:
			continue
		var side: float = -signf(bend)
		var at: Vector3 = world.position_at(d, side * (world.road_width_at(d) * 0.5 + 1.4))
		world._prop("box", at + basis.y * 1.65, Vector3(2.1, 1.15, 0.15), NAVY, basis)
		for n in range(2):
			var x: float = -0.5 + n * 0.9
			for upper: float in [-1.0, 1.0]:
				world._prop("box", at + basis.y * (1.65 + upper * 0.22) + basis.x * x + basis.z * 0.10,
					Vector3(0.72, 0.16, 0.04), WHITE, basis.rotated(basis.z, upper * signf(bend) * 0.62))
	for d: float in [55.0, 80.0]:
		var at: Vector3 = world.position_at(d, -world.road_width_at(d) * 0.5 - 1.3)
		world._prop("box", at + Vector3.UP * 2.0, Vector3(1.8, 2.1, 0.2), NAVY, world.frame(d))
		world._sign(at + Vector3.UP * 2.0 + world.frame(d).z * 0.15, world.frame(d), "50" if d > 60.0 else "100", 0.03)


static func _lighting(world) -> void:
	LIGHTING.create(world, str(world.track_id) == "tiefenrausch", bool(world.low_detail))


static func _clouds(world, data: Dictionary) -> void:
	# One static batch provides a layered summer skyline in both renderers.
	# It owns no light/shadow or gameplay cue and stays outside the course.
	var clusters: int = 10 if world.low_detail else 18
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = world.meshes["reference_cloud_globe"]
	instances.instance_count = clusters * 5
	for index in range(clusters):
		var d: float = float(data.length) * (float(index) + 0.35) / float(clusters)
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var centre: Vector3 = world.position_at(d, side * (310.0 + float(index % 3) * 35.0))
		centre.y = 96.0 + float(index % 4) * 11.0
		for puff in range(5):
			var offset := Vector3((float(puff) - 2.0) * 13.0, sin(float(puff) * 1.8) * 4.0, cos(float(puff) * 1.3) * 7.0)
			var size := Vector3(19.0 + float((index + puff) % 3) * 4.0, 7.0 + float(puff % 3) * 2.5, 14.0)
			instances.set_instance_transform(index * 5 + puff, Transform3D(Basis.IDENTITY.scaled(size), centre + offset))
			instances.set_instance_color(index * 5 + puff, Color("e7f2f8") if puff % 2 == 0 else Color("f6fafb"))
	var node := MultiMeshInstance3D.new()
	node.name = "ReferenceSummerClouds"
	node.multimesh = instances
	var material: StandardMaterial3D = _material(Color.WHITE, 1.0)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)
	world.set_meta("reference_cloud_instances", instances.instance_count)


static func _water(world, center: Vector3, size: Vector2, label: String) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.subdivide_width = 12
	mesh.subdivide_depth = 12
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = center
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("deep_water", Color("07577f"))
	material.set_shader_parameter("shallow_water", Color("13a5bb"))
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(node)


static func _beam(world, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	world._beam(a, b, width, color)


static func _reference_meshes(world) -> void:
	# Tiny lamps, foliage and crowd heads do not need the vehicle-scale sphere.
	# Dedicated mesh keys keep every legacy track and Lumo model untouched.
	for key: String in ["reference_small_globe", "reference_cloud_globe"]:
		if not world.meshes.has(key):
			var globe := SphereMesh.new()
			globe.radius = 1.0
			globe.height = 2.0
			globe.radial_segments = 12 if key == "reference_small_globe" else 16
			globe.rings = 6 if key == "reference_small_globe" else 8
			world.meshes[key] = globe
	if not world.meshes.has("reference_small_cone"):
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 8
		world.meshes["reference_small_cone"] = cone
	if not world.meshes.has("reference_cliff_rock"):
		var stone := _new_surface()
		var turf := _new_surface()
		var layers: Array[Vector2] = [Vector2(1.10, -1.0), Vector2(1.04, -0.78),
			Vector2(0.91, -0.56), Vector2(0.97, -0.39), Vector2(0.74, -0.09), Vector2(0.72, 0.0)]
		for side in range(24):
			var a: float = TAU * float(side) / 24.0
			var b: float = TAU * float(side + 1) / 24.0
			for layer in range(layers.size() - 1):
				var aa: Vector3 = _cliff_vertex(a, layers[layer])
				var ab: Vector3 = _cliff_vertex(b, layers[layer])
				var bc: Vector3 = _cliff_vertex(b, layers[layer + 1])
				var bd: Vector3 = _cliff_vertex(a, layers[layer + 1])
				var outward: Vector3 = Vector3(cos((a + b) * 0.5), 0.16, sin((a + b) * 0.5)).normalized()
				var normal: Vector3 = (ab - aa).cross(bc - aa).normalized()
				if normal.dot(outward) < 0.0:
					normal = -normal
				_quad(stone, aa, ab, bc, bd, normal)
			# The cap uses the rock's exact irregular perimeter, rather than a
			# separate visible cylinder. Houses retain their flat seating plane.
			for p: Vector3 in [Vector3.ZERO, _cliff_vertex(a, layers[-1]), _cliff_vertex(b, layers[-1])]:
				turf.set_normal(Vector3.UP)
				turf.set_uv(Vector2(p.x, p.z))
				turf.add_vertex(p)
		world.meshes["reference_cliff_rock"] = stone.commit()
		world.meshes["reference_cliff_turf"] = turf.commit()


static func _ground_at(data: Dictionary, d: float) -> bool:
	# Keep the engineered bridge and the actual bay gap open to the sea.
	var e: Array = data.segment_ends
	if d > float(e[7]) - 12.0 and d < float(e[10]) + 8.0:
		return false
	return not _inside_cut(d, _cuts(data))


static func _coast_section(world, data: Dictionary, d: float, side: float) -> Array[Vector3]:
	# All points of one section lie at the same distance d. Its road frame and
	# centre point are evaluated once; world.position_at(d, lateral) is exactly
	# centre + frame.x * lateral, so every point stays bit-identical while
	# frame() runs once instead of up to about 33 times per section.
	var basis: Basis = world.frame(d)
	var centre: Vector3 = world.curve.sample_baked(fposmod(d, world.length), true)
	var half: float = world.road_width_at(d) * 0.5
	var inner: float = half + 1.24
	var outer: float = (74.0 if side < 0.0 else 44.0) + sin(d * 0.011 + side) * 7.0 + sin(d * 0.027) * 3.5
	# The horizontal distance to the nearest road sample changes by at most the
	# lateral step between two probes (frame.x is a unit vector), so probes up
	# to (distance - 10 m) further out cannot be near the road and are skipped.
	# A 0.25 m margin covers float rounding; the first near probe and therefore
	# the outer edge stay exactly the same.
	var clear_until: float = -INF
	for step in range(ceili((outer - half - 6.0) / 4.0)):
		var lateral: float = half + 6.0 + float(step) * 4.0
		if lateral <= clear_until:
			continue
		var nearest: float = world._nearest_horizontal(centre + basis.x * (side * lateral)).x
		if nearest < 10.0:
			outer = maxf(inner + 4.0, lateral - 4.0)
			break
		clear_until = lateral + nearest - 10.25
	var plateau: float = half + 6.2
	var civic: bool = false
	if side < 0.0 and d < 120.0:
		plateau = 37.0
		civic = true
	elif side < 0.0 and absf(d - float(data.water_window.plane)) < 45.0:
		plateau = 38.0
		civic = true
	elif side > 0.0 and d > float(data.fork.start) - 15.0 and d < float(data.fork.end) + 20.0:
		plateau = 32.0
		civic = true
	plateau = clampf(plateau, inner + 0.4, outer - 3.0)
	var room: float = maxf(0.0, outer - plateau)
	var ridge: float = 0.0 if civic else (12.0 + 7.0 * sin(d * 0.009 + 0.6)) * smoothstep(8.0, 30.0, room)
	if side > 0.0:
		ridge *= 0.14
	var before: Vector3 = world.forward(d - 18.0)
	var after: Vector3 = world.forward(d + 18.0)
	var turn: float = before.cross(after).dot(Vector3.UP)
	var angle: float = acos(clampf(before.dot(after), -1.0, 1.0))
	if turn * side < 0.0:
		ridge *= 1.0 - smoothstep(0.12, 0.65, angle)
	var road_y: float = (centre + basis.x * 0.0).y
	var sea: float = float(data.sea_level)
	# Rock faces and grass benches share all border vertices. The previous
	# six-point section stretched one brown slope across most of each view.
	# New ledges stay inside the same silhouette and retain the flat civic pad.
	var fractions: Array[float] = [0.0, 0.04, 0.12, 0.24, 0.30, 0.42, 0.48,
		0.56, 0.64, 0.72, 0.78, 0.88, 0.94, 1.0]
	var high: float = road_y - 0.25
	var middle: float = lerpf(road_y + ridge * 0.70, sea + 1.0, 0.40)
	var lower: float = lerpf(road_y + ridge * 0.45, sea + 1.0, 0.72)
	var heights: Array[float] = [high, high + ridge * 0.05, high + ridge * 0.38,
		high + ridge * 0.38, high + ridge * 0.70, high + ridge * 0.70,
		high + ridge * 0.96, high + ridge * 0.96, middle, lower, lower,
		sea + 1.4, sea + 1.0, sea + 0.25]
	var result: Array[Vector3] = [centre + basis.x * (side * inner) - Vector3.UP * 0.20]
	for index in range(fractions.size()):
		var u: float = fractions[index]
		var irregular: float = sin(d * 0.09 + u * 12.0) * minf(0.65, room * 0.025) * sin(PI * u)
		var p: Vector3 = centre + basis.x * (side * (plateau + room * u + irregular))
		var erosion: float = (sin(d * 0.15 + u * 8.0) * 0.55 + sin(d * 0.39 + u * 12.0) * 0.30)
		p.y = heights[index] + erosion * sin(PI * u) * smoothstep(5.0, 18.0, room)
		result.append(p)
	var seabed: Vector3 = centre + basis.x * (side * (outer + 3.0))
	seabed.y = sea - 7.0
	result.append(seabed)
	return result

static func _coast_placement(world, data: Dictionary, d: float, lateral: float) -> Vector3:
	var section: Array[Vector3] = _coast_section(world, data, d, signf(lateral))
	var origin: Vector3 = world.position_at(d)
	var across: Vector3 = world.frame(d).x * signf(lateral)
	var at: Vector3 = world.position_at(d, lateral)
	for index in range(section.size() - 1):
		var near: float = (section[index] - origin).dot(across)
		var far: float = (section[index + 1] - origin).dot(across)
		if absf(lateral) >= near and absf(lateral) <= far:
			at.y = lerpf(section[index].y, section[index + 1].y,
				inverse_lerp(near, far, absf(lateral)))
			return at
	at.y = section[0].y
	return at


static func _coast_key(d: float) -> int:
	return floori(d / CHUNK) * ceili(CHUNK / 6.0) + floori(fmod(d, CHUNK) / 6.0)


static func _projected_height(at: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	if at.x < minf(a.x, minf(b.x, c.x)) or at.x > maxf(a.x, maxf(b.x, c.x)) \
		or at.z < minf(a.z, minf(b.z, c.z)) or at.z > maxf(a.z, maxf(b.z, c.z)):
		return NAN
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var point := Vector2(at.x - a.x, at.z - a.z)
	var area := ab.cross(ac)
	if absf(area) < 0.00001:
		return NAN
	var u := point.cross(ac) / area
	var v := ab.cross(point) / area
	if u < -0.00001 or v < -0.00001 or u + v > 1.00001:
		return NAN
	return a.y + (b.y - a.y) * u + (c.y - a.y) * v


## The cached vertices are the ones passed to the rendered quad at build time.
## Adjacent strips are searched because bank and curvature displace the
## horizontal projection of a shoulder. No match means no authored surface.
static func detail_coast_height(world, d: float, side: float, at: Vector3, road_y: float) -> float:
	var terrain: Node3D = world.get_node_or_null("ConnectedLagoonHeadlands")
	if terrain == null:
		return NAN
	var strips: Dictionary = terrain.get_meta("detail_support_strips", {})
	var checked: Dictionary = {}
	var best := -INF
	var slot := 0 if side < 0.0 else 1
	for offset: int in [0, -6, 6, -12, 12, -18, 18, -24, 24]:
		var key := _coast_key(fposmod(d + float(offset), world.length))
		if checked.has(key) or not strips.has(key):
			continue
		checked[key] = true
		var pair: Array = strips[key][slot]
		var a: Array = pair[0]
		var b: Array = pair[1]
		for layer in range(a.size() - 1):
			var height := _projected_height(at, a[layer], a[layer + 1], b[layer + 1])
			if is_nan(height):
				height = _projected_height(at, a[layer], b[layer + 1], b[layer])
			if not is_nan(height) and height >= road_y - 2.6 and height <= road_y + 1.2:
				best = maxf(best, height)
	return NAN if best == -INF else best


static func _coastal_ground(world, data: Dictionary) -> void:
	var stone: ShaderMaterial = _stone_material(Color("c18c60"))
	stone.set_shader_parameter("vegetation_cover", 0.10)
	var grass := ShaderMaterial.new()
	grass.shader = TURF
	var terrain := Node3D.new()
	terrain.name = "ConnectedLagoonHeadlands"
	world.add_child(terrain)
	var support_strips: Dictionary = {}
	var built: int = 0
	# Adjacent 6 m strips share their border section exactly: the end distance
	# of one strip is the start distance of the next, chunk borders included.
	# _coast_section is a pure function of the finished road, so the end
	# section is carried over instead of being sampled a second time. Strips
	# after a gap (bridge, bay, cut) do not match and are sampled as before.
	var carried_at: Array[float] = [NAN, NAN]
	var carried: Array = [[], []]
	for chunk in range(ceili(float(world.length) / CHUNK)):
		var rock := _new_surface()
		var turf := _new_surface()
		var wrote: bool = false
		var begin: float = float(chunk) * CHUNK
		var finish: float = minf(begin + CHUNK, float(world.length))
		for index in range(ceili((finish - begin) / 6.0)):
			var a: float = begin + float(index) * 6.0
			var b: float = minf(a + 6.0, finish)
			if not _ground_at(data, a + 0.01) or not _ground_at(data, b - 0.01):
				continue
			var support_pair: Array = []
			for side in [-1.0, 1.0]:
				var slot: int = 0 if side < 0.0 else 1
				var left: Array[Vector3]
				if carried_at[slot] == a:
					left = carried[slot]
				else:
					left = _coast_section(world, data, a, side)
				var right: Array[Vector3] = _coast_section(world, data, b, side)
				carried_at[slot] = b
				carried[slot] = right
				support_pair.append([left, right])
				for layer in range(left.size() - 1):
					var a0: Vector3 = left[layer]
					var a1: Vector3 = left[layer + 1]
					var b1: Vector3 = right[layer + 1]
					var normal: Vector3 = (a1 - a0).cross(b1 - a0).normalized()
					# This is a height field on both sides of its crest. Road-facing
					# rising rock must keep its upward normal, not be flipped down
					# to follow the sea-facing side of the hill.
					if normal.y < 0.0:
						normal = -normal
					var grass_bench: bool = layer in [0, 3, 5, 7, 10] and normal.y > 0.64 and minf(a0.y, a1.y) > float(data.sea_level) + 1.1
					_quad(turf if grass_bench else rock, a0, a1, b1, right[layer], normal)
				wrote = true
			support_strips[chunk * ceili(CHUNK / 6.0) + index] = support_pair
		if wrote:
			_mesh(terrain, "Cliff_%03d" % chunk, rock, stone)
			_mesh(terrain, "Terrace_%03d" % chunk, turf, grass)
			built += 1
	terrain.set_meta("detail_support_strips", support_strips)
	world.set_meta("reference_connected_coast_chunks", built)


static func _coastal_hills(world, data: Dictionary) -> void:
	var material: ShaderMaterial = _stone_material(Color("b78b61"))
	material.set_shader_parameter("vegetation_cover", 0.68)
	if not world.meshes.has("reference_headland"):
		world.meshes["reference_headland"] = _headland_mesh()
	var locations: Array = [data.segment_ends[2], data.segment_ends[6], data.segment_ends[8],
		data.segment_ends[13], data.segment_ends[16], data.segment_ends[18]]
	var count: int = 0
	for index in range(locations.size()):
		var d: float = float(locations[index])
		for side in [-1.0, 1.0]:
			var at := Vector3.ZERO
			var found: bool = false
			for offset: float in [190.0, 226.0, 262.0, 298.0, 334.0]:
				at = world.position_at(d, side * offset)
				if not world._near_road(at, 140.0):
					found = true
					break
			if not found:
				continue
			at.y = float(data.sea_level) - 2.0
			var node := MeshInstance3D.new()
			node.name = "LagoonHeadland_%d_%s" % [index, "L" if side < 0.0 else "R"]
			node.mesh = world.meshes["reference_headland"]
			node.material_override = material
			var ahead: Vector3 = world.forward(d)
			ahead.y = 0.0
			var basis: Basis = Basis.looking_at(ahead.normalized(), Vector3.UP)
			node.transform = Transform3D(basis.scaled_local(Vector3(82, 68 + index % 3 * 12, 62)), at)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(node)
			count += 1
	world.set_meta("reference_headland_count", count)


static func _headland_mesh() -> ArrayMesh:
	var tool := _new_surface()
	# Alternate sloping faces with eroded benches. Constant shared ring/angle
	# coordinates close every seam, including the coastline and summit.
	var rings: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.96, 0.14),
		Vector2(0.74, 0.17), Vector2(0.78, 0.34), Vector2(0.55, 0.37),
		Vector2(0.59, 0.55), Vector2(0.37, 0.59), Vector2(0.42, 0.76),
		Vector2(0.20, 0.80), Vector2(0.24, 0.94), Vector2(0.02, 1.0)]
	for arc in range(56):
		var a: float = TAU * float(arc) / 56.0
		var b: float = TAU * float(arc + 1) / 56.0
		for layer in range(rings.size() - 1):
			var aa: Vector3 = _headland_vertex(a, rings[layer])
			var ab: Vector3 = _headland_vertex(b, rings[layer])
			var bc: Vector3 = _headland_vertex(b, rings[layer + 1])
			var bd: Vector3 = _headland_vertex(a, rings[layer + 1])
			var outward: Vector3 = Vector3(cos((a + b) * 0.5), 0.3, sin((a + b) * 0.5)).normalized()
			var normal: Vector3 = (ab - aa).cross(bc - aa).normalized()
			if normal.dot(outward) < 0.0:
				normal = -normal
			_quad(tool, aa, ab, bc, bd, normal)
		var apex := Vector3(0.13, 1.0, -0.07)
		for point: Vector3 in [_headland_vertex(a, rings[-1]), _headland_vertex(b, rings[-1]), apex]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(point.x, point.z))
			tool.add_vertex(point)
	return tool.commit()


static func _headland_vertex(angle: float, ring: Vector2) -> Vector3:
	var edge: float = 1.0 + sin(angle * 3.0 + 0.7) * 0.075 + sin(angle * 7.0 - 1.3) * 0.055
	edge += sin(angle * 13.0 + ring.y * 2.0) * 0.018
	var radius: float = ring.x * edge
	var y: float = ring.y + sin(angle * 5.0 + ring.y * 1.7) * 0.018 * sin(ring.y * PI)
	return Vector3(cos(angle) * radius + ring.y * 0.13, y,
		sin(angle) * radius - ring.y * 0.07)

static func _apex(world, data: Dictionary) -> void:
	var bounds := AABB()
	var first: bool = true
	for point in world.curve.get_baked_points():
		bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
		first = false
	var sea: float = float(data.sea_level)
	_water(world, Vector3(bounds.get_center().x, sea, bounds.get_center().z),
		Vector2(bounds.size.x + 1200.0, bounds.size.z + 1200.0), "LagoonSea")
	_coastal_ground(world, data)
	_coastal_hills(world, data)
	for index in range(ceili(float(world.length) / (30.0 if world.low_detail else 21.0))):
		var d: float = float(index) * (30.0 if world.low_detail else 21.0)
		if _inside_cut(d, _cuts(data)):
			continue
		var half: float = world.road_width_at(d) * 0.5
		if not _ground_at(data, d):
			# Only the elevated sea crossing needs visible structural piers.
			# The continuous land sections no longer draw buried support rows.
			for side: float in [-1.0, 1.0]:
				var base: Vector3 = world.position_at(d, side * (half - 0.3))
				var height: float = maxf(base.y - sea, 1.0)
				world._prop("box", Vector3(base.x, sea + height * 0.5, base.z), Vector3(2.1, height, 2.5), STONE)
				world._prop("box", base - Vector3.UP * 0.65, Vector3(4.1, 1.1, 3.6), Color("d9cdb5"), world.frame(d))
		if index % 2 == 0:
			var side: float = -1.0 if index % 4 == 0 else 1.0
			if _ground_at(data, d):
				# The vegetation is rooted in the continuous headland surface.
				var at: Vector3 = _coast_placement(world, data, d, side * (half + 4.2))
				if not world._near_road(at, half + 2.0):
					_palm(world, at, 1.05 + float(index % 3) * 0.13)
					if index % 4 == 0:
						_flowers(world, at + world.frame(d).z * 3.0, index)
			elif index % 4 == 0:
				var at: Vector3 = world.position_at(d, side * (half + 24.0))
				if not world._near_road(at, 18.0):
					at.y = sea + 2.0 + float(index % 3)
					_island_cliff(world, at, 15.0 + float(index % 4))
					_palm(world, at, 0.9)
	for index in range(9):
		var d: float = 12.0 + float(index) * 11.0
		_pit(world, d)
	for d: float in [18.0, 48.0, 78.0, float(data.segment_ends[16]) + 30.0,
			float(data.segment_ends[18]) - 90.0]:
		_grandstand(world, d, -1.0)
	for index in range(14):
		var d: float = float(data.length) * (float(index) + 0.35) / 14.0
		if not _ground_at(data, d):
			continue
		var lateral: float = -38.0 - float(index % 2) * 9.0
		var at: Vector3 = world.position_at(d, lateral)
		if not world._near_road(at, 29.0):
			var section: Array[Vector3] = _coast_section(world, data, d, -1.0)
			at.y = world.position_at(d).y + 3.0
			for point: Vector3 in section:
				at.y = maxf(at.y, point.y + 1.1)
			_island_cliff(world, at, 24.0)
			var forward: Vector3 = world.forward(d)
			forward.y = 0.0
			var upright := Basis.looking_at(forward.normalized(), Vector3.UP)
			_villa(world, at + Vector3.UP * 0.05, upright, index)
			_palm(world, at + upright.x * 10.0 + upright.z * 3.0, 1.05)
	_lighthouse(world, world.position_at(float(data.segment_ends[8]), -85.0))
	_waterworks(world, data.water_window)
	_fire_ring(world, data.shark_bay)
	_harbor(world, data)
	for tunnel in data.tunnels:
		_tunnel(world, tunnel, false)
		_waterfall(world, float(tunnel.start) + 25.0, -1.0, 16.0)
		_waterfall(world, float(tunnel.end) - 15.0, 1.0, 18.0)


static func _cliff_vertex(angle: float, layer: Vector2) -> Vector3:
	# Broad asymmetric lobes, a stepped rock shelf and a shared flat crown make
	# a geological outcrop instead of a regularly tapered cylinder.
	var outline: float = 1.0 + sin(angle * 3.0 + 0.7) * 0.19 + sin(angle * 5.0 - 0.4) * 0.10 + sin(angle * 11.0) * 0.045
	var depth: float = -layer.y
	var ledge: float = sin(angle * 7.0 + depth * 1.2) * 0.035 * sin(depth * PI)
	var x: float = cos(angle) * layer.x * outline + sin(depth * PI) * 0.13
	var z: float = sin(angle) * layer.x * outline * (1.0 + cos(angle * 2.0) * 0.16)
	return Vector3(x, layer.y + ledge, z)


static func _island_cliff(world, at: Vector3, size: float) -> void:
	var data: Dictionary = world.get_meta(COURSES.META, {})
	var floor_y: float = float(data.get("sea_level", at.y - size * 1.2)) - 5.0
	var height: float = maxf(9.0, at.y - floor_y)
	var rotation := Basis(Vector3.UP, sin(at.x * 0.031 + at.z * 0.047) * PI)
	world._prop("reference_cliff_rock", at, Vector3(size, height, size * 0.85), Color("bc9465"), rotation)
	world._prop("reference_cliff_turf", at + Vector3.UP * 0.002,
		Vector3(size, 1.0, size * 0.85), Color("4e8a49"), rotation)


static func _palm(world, at: Vector3, scale: float) -> void:
	# Reuse the existing authored bent trunk, folded fronds, leaf atlas and
	# three genuine LOD meshes instead of building a second tree system.
	var phase: float = fposmod(sin(at.x * 0.13 + at.z * 0.21) * 19.37, 1.0)
	world.plant_scenery("palme", at, scale, phase * TAU,
		Color(0.49, 0.51, 0.46), phase)


static func _flowers(world, at: Vector3, index: int) -> void:
	var phase: float = fposmod(float(index) * 0.37, 1.0)
	world.plant_scenery("busch_bluehend", at, 1.2, phase * TAU,
		Color(0.52, 0.50, 0.51), phase)
	world.plant_scenery("busch", at + Vector3(1.8, 0.0, 0.65), 0.78, phase * PI,
		Color(0.48, 0.52, 0.46), phase)


static func _pit(world, d: float) -> void:
	var basis: Basis = world.frame(d)
	var at: Vector3 = world.position_at(d, -19.0)
	var plaster := Color("d0c7b0")
	var concrete := Color("a6a69e")
	# Actual open garage: side/rear walls, lintel, roof and visible interior.
	world._prop("box", at - basis.y * 0.30, Vector3(14.0, 0.60, 10.8), concrete, basis)
	world._prop("box", at + basis.y * 3.2 - basis.x * 6.25, Vector3(0.50, 6.4, 10.0), plaster, basis)
	for side: float in [-1.0, 1.0]:
		world._prop("box", at + basis.y * 3.2 + basis.z * side * 4.75, Vector3(13.0, 6.4, 0.50), plaster, basis)
		world._prop("box", at + basis.y * 3.2 + basis.x * 6.2 + basis.z * side * 4.45,
			Vector3(0.65, 6.4, 0.72), Color("b9c3c0"), basis)
	world._prop("box", at + basis.y * 5.8 + basis.x * 6.25, Vector3(0.55, 1.2, 8.8), NAVY, basis)
	world._prop("box", at + basis.y * 6.6, Vector3(14.4, 0.5, 10.8), plaster, basis)
	world._prop("box", at + basis.y * 0.03, Vector3(12.4, 0.06, 9.4), Color("5c6469"), basis)
	world._prop("box", at + basis.y * 5.15 + basis.x * 5.65,
		Vector3(0.25, 0.12, 7.4), Color("ffe0a1"), basis, true)
	world._prop("box", at - basis.x * 4.6 + basis.y * 1.05, Vector3(1.15, 0.20, 5.3), Color("929994"), basis)
	for z: float in [-2.1, 2.1]:
		world._prop("box", at - basis.x * 4.6 + basis.y * 0.50 + basis.z * z, Vector3(0.12, 1.0, 0.12), NAVY, basis)
	for y: float in [2.5, 3.7]:
		world._prop("box", at - basis.x * 5.3 + basis.y * y, Vector3(0.8, 0.16, 5.7), Color("687d84"), basis)
	for index in range(3):
		world._prop("cylinder", at + basis.x * 2.9 + basis.z * 3.3 + basis.y * (0.30 + float(index) * 0.58),
			Vector3(0.65, 0.52, 0.65), Color("242b32"), basis)
		world._prop("cylinder", at + basis.x * 2.9 + basis.z * 3.3 + basis.y * (0.57 + float(index) * 0.58),
			Vector3(0.33, 0.025, 0.33), Color("454b4c"), basis)
	var cart: Vector3 = at + basis.x * 4.9 + basis.y * 0.94 - basis.z * 3.1
	world._prop("box", cart, Vector3(1.0, 1.6, 1.4), Color("b23c3b"), basis)
	for y: float in [-0.45, 0.0, 0.45]:
		world._prop("box", cart + basis.x * 0.51 + basis.y * y, Vector3(0.035, 0.08, 0.98), Color("a7b3b7"), basis)
	world._sign(at + basis.y * 5.82 + basis.x * 6.56, basis.rotated(basis.y, PI * 0.5),
		"%02d" % (int(d / 11.0) + 1), 0.035)

static func _grandstand(world, d: float, side: float) -> void:
	var basis: Basis = world.frame(d)
	var above_pits: bool = side < 0.0 and d < 120.0
	var at: Vector3 = world.position_at(d, -19.0 if above_pits else side * (world.road_width_at(d) * 0.5 + 20.0))
	if above_pits:
		at += basis.y * 6.86
	# The early stands sit above the garage roof; the original front rows
	# were hidden behind the full-height pit walls.
	world._prop("box", at - basis.y * 0.18 + basis.x * side * 2.1,
		Vector3(10.4, 0.36, 26.0), Color("b5afa0"), basis)
	for row in range(4):
		var step: float = 0.65 + float(row) * 1.1
		var center: Vector3 = at + basis.x * side * float(row) * 1.6
		world._prop("box", center + basis.y * step * 0.5, Vector3(1.8, step, 25.0), Color("b9b4a9"), basis)
		for col in range(12):
			var seat: Vector3 = center + basis.y * (step + 0.72) + basis.z * (float(col) - 5.5) * 1.8
			world._prop("box", seat - basis.y * 0.36, Vector3(0.85, 0.13, 0.85), Color("2b647a"), basis)
			var tint: Color = [Color("d98b40"), Color("b2a6ad"), Color("ead6a1"), Color("687d9a")][(row + col) % 4]
			world._prop("reference_small_globe", seat, Vector3(0.4, 0.6, 0.4), tint, basis)
			world._prop("reference_small_globe", seat + basis.y * 0.72, Vector3.ONE * 0.43, tint, basis)
			for ear in [-1.0, 1.0]:
				world._prop("reference_small_cone", seat + basis.y * 1.05 + basis.z * ear * 0.26,
					Vector3(0.18, 0.4, 0.18), tint, basis)
	world._prop("box", at + basis.y * 7.0 + basis.x * side * 2.2,
		Vector3(11.0, 0.45, 27.0), Color("d6cebd"), basis)
	for z: float in [-12.0, 12.0]:
		world._prop("box", at + basis.y * 3.5 + basis.z * z + basis.x * side * 5.5,
			Vector3(0.45, 7.0, 0.45), NAVY, basis)
	for z: float in [-8.0, 0.0, 8.0]:
		world._prop("box", at + basis.y * 6.73 + basis.z * z + basis.x * side * 1.4,
			Vector3(3.4, 0.08, 0.35), Color("ffda8e"), basis, true)
	world._prop("box", at + basis.y * 1.6 - basis.x * side * 0.98,
		Vector3(0.12, 0.12, 26.0), Color("607b87"), basis)
	for z: float in [-12.5, -6.3, 0.0, 6.3, 12.5]:
		world._prop("box", at + basis.y * 0.8 + basis.z * z - basis.x * side * 0.98,
			Vector3(0.12, 1.6, 0.12), Color("607b87"), basis)

static func _villa(world, at: Vector3, basis: Basis, index: int) -> void:
	ARCHITECTURE.villa(world, at, basis, index)

static func _lighthouse(world, at: Vector3) -> void:
	_island_cliff(world, at, 27.0)
	ARCHITECTURE.lighthouse(world, at)

static func _waterworks(world, zone: Dictionary) -> void:
	var d: float = float(zone.plane)
	var basis: Basis = world.frame(d)
	var at: Vector3 = world.position_at(d)
	var half: float = world.road_width_at(d) * 0.5 + 2.0
	for side: float in [-1.0, 1.0]:
		var p: Vector3 = at + basis.x * side * half
		world._prop("cylinder", p + basis.y * 2.0, Vector3(0.7, 4.0, 0.7), Color("2496a2"), basis)
		world._prop("cylinder", p + basis.y * 3.5, Vector3(0.95, 0.4, 0.95), GOLD, basis)
	_beam(world, at - basis.x * half + basis.y * 5.3, at + basis.x * half + basis.y * 5.3, 0.65, Color("248c9c"))
	var works: Vector3 = at - basis.x * (half + 16.0)
	_villa(world, works, basis, 1)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 4.2
	wheel.outer_radius = 4.8
	wheel.rings = 40
	wheel.ring_segments = 8
	var node := MeshInstance3D.new()
	node.name = "WaterworksWheel"
	node.mesh = wheel
	node.material_override = _material(WOOD)
	node.transform = Transform3D(basis.rotated(basis.x, PI * 0.5), works + basis.y * 5.0 + basis.z * 6.0)
	world.add_child(node)
	world._sign(works + basis.y * 8.6 + basis.z * 5.4, basis, "WASSERWERK", 0.043)


static func _fire_ring(world, zone: Dictionary) -> void:
	BAY_VISUALS.build_fire_ring(world, zone)
	_gate(world, float(zone.take_off) - 75.0, "HAIBUCHT · AUF DIE FLOSSE ACHTEN", GOLD, 9.0)
	var recovery: Vector3 = world.position_at(float(zone.respawn), 12.5)
	world._prop("cylinder", recovery - Vector3.UP * 0.5, Vector3(4.2, 1.0, 4.2), Color("447f91"))
	world._sign(recovery + Vector3.UP * 2.0, world.frame(float(zone.respawn)), "SICHER WEITER", 0.03)


static func _harbor(world, data: Dictionary) -> void:
	var start: float = float(data.fork.start)
	var end: float = float(data.fork.end)
	var divider := _new_surface()
	var count: int = ceili((end - start) / 2.0)
	for index in range(count):
		var a: float = lerpf(start, end, float(index) / count)
		var b: float = lerpf(start, end, float(index + 1) / count)
		var ea: Vector2 = COURSES.fork_island(data.fork, a)
		var eb: Vector2 = COURSES.fork_island(data.fork, b)
		_strip(world, divider, a, b, ea.x, ea.y, eb.x, eb.y, 0.46)
		for side: float in [-1.0, 1.0]:
			var pa: Vector3 = world.position_at(a, ea.x if side < 0.0 else ea.y)
			var pb: Vector3 = world.position_at(b, eb.x if side < 0.0 else eb.y)
			_quad(divider, pa, pb, pb + world.frame(b).y * 0.46,
				pa + world.frame(a).y * 0.46, world.frame(a).x * side)
	# A real planted island separates the narrow inner and broad outer route.
	# Their geometry and contact limits use exactly the same authored edges.
	_mesh(world, "HarborLaneDivider", divider, _material(STONE, 0.78), true)
	for offset: float in [45.0, 85.0, 125.0, 165.0, 205.0]:
		var d: float = start + offset
		var at: Vector3 = world.position_at(d, float(data.fork.island_center))
		world._prop("reference_small_globe", at + Vector3.UP * 0.58,
			Vector3(1.25, 0.38, 1.8), Color("448348"))
	for offset: float in [32.0, 92.0, 152.0, 212.0]:
		var d: float = start + offset
		for lane: float in [float(data.fork.fast_lane), float(data.fork.safe_lane)]:
			var f: Basis = world.frame(d)
			var p: Vector3 = world.position_at(d, lane) + f.y * 0.04
			for side: float in [-1.0, 1.0]:
				var tip: Vector3 = p - f.z * 1.8
				var rear: Vector3 = p + f.x * side * 0.95 + f.z * 0.8
				_beam(world, rear, tip, 0.15, CYAN if lane < 0.0 else WHITE)
	for index in range(5):
		var d: float = start + 35.0 + float(index) * 40.0
		var at: Vector3 = world.position_at(d, 27.0)
		world._prop("box", at - Vector3.UP * 0.7, Vector3(19, 1.5, 28), Color("b5a17f"), world.frame(d))
		world._prop("box", at + Vector3.UP * 3.0, Vector3(8, 6, 13), Color("367a8e"), world.frame(d))
		world._prop("roof", at + Vector3.UP * 7.0, Vector3(9, 2.4, 14), Color("d7cfb5"), world.frame(d))
		var boat: Vector3 = at + world.frame(d).x * 18.0
		boat.y = -1.8
		world._boat(boat, WHITE, index % 2 == 0)
	var crane: Vector3 = world.position_at(start + 120.0, 36.0)
	_beam(world, crane, crane + Vector3.UP * 28.0, 1.3, GOLD)
	_beam(world, crane + Vector3.UP * 27.0 - world.frame(start).x * 12.0,
		crane + Vector3.UP * 27.0 + world.frame(start).x * 18.0, 1.0, GOLD)
	_gate(world, start - 52.0, "HAFEN · INNEN SCHMAL / AUSSEN BREIT", CYAN, 9.0)


static func _tunnel(world, zone: Dictionary, mine: bool) -> void:
	var begin: float = float(zone.start)
	var end: float = float(zone.end)
	var height: float = float(zone.height)
	var tool: SurfaceTool = _new_surface()
	var count: int = maxi(2, ceili((end - begin) / 7.0))
	for i in range(count):
		var a: float = lerpf(begin, end, float(i) / count)
		var b: float = lerpf(begin, end, float(i + 1) / count)
		var ba: Basis = world.frame(a)
		var bb: Basis = world.frame(b)
		var half_a: float = world.road_width_at(a) * 0.5 + 2.5
		var half_b: float = world.road_width_at(b) * 0.5 + 2.5
		for arc in range(12):
			var t0: float = PI * float(arc) / 12.0
			var t1: float = PI * float(arc + 1) / 12.0
			var aa: Vector3 = world.position_at(a) + ba.x * cos(t0) * half_a + ba.y * sin(t0) * height
			var ab: Vector3 = world.position_at(a) + ba.x * cos(t1) * half_a + ba.y * sin(t1) * height
			var bbp: Vector3 = world.position_at(b) + bb.x * cos(t1) * half_b + bb.y * sin(t1) * height
			var bap: Vector3 = world.position_at(b) + bb.x * cos(t0) * half_b + bb.y * sin(t0) * height
			_quad(tool, aa, ab, bbp, bap, (-ba.x * cos((t0 + t1) * 0.5) - ba.y * sin((t0 + t1) * 0.5)).normalized())
	_mesh(world, "MineTunnel" if mine else "WaterfallGallery", tool,
		_stone_material(Color("435363") if mine else Color("b4a687")), true)
	for i in range(ceili((end - begin) / 14.0) + 1):
		var d: float = minf(end, begin + float(i) * 14.0)
		var basis: Basis = world.frame(d)
		var half: float = world.road_width_at(d) * 0.5 + 1.1
		for side in [-1.0, 1.0]:
			var base: Vector3 = world.position_at(d, side * half)
			world._prop("box", base + basis.y * height * 0.42, Vector3(0.5, height * 0.84, 0.7), WOOD if mine else STONE, basis)
			_lantern(world, base + basis.y * 3.7, basis, 0.8)
		world._prop("box", world.position_at(d) + basis.y * height * 0.84,
			Vector3(half * 2.0 + 0.6, 0.55, 0.7), WOOD if mine else STONE, basis)
	if not mine and str(zone.get("kind", "")) == "waterfall":
		_wet_gallery_lane(world, zone)


static func _wet_gallery_lane(world, zone: Dictionary) -> void:
	var begin: float = float(zone.start)
	var end: float = float(zone.end)
	var surface := _new_surface()
	var count: int = ceili((end - begin) / 3.0)
	for i in range(count):
		var a: float = lerpf(begin, end, float(i) / count)
		var b: float = lerpf(begin, end, float(i + 1) / count)
		# The persistent grip rule uses exactly lateral < 1m in this tunnel.
		_strip(world, surface, a, b, -world.road_width_at(a) * 0.5 + 0.34, 1.0,
			-world.road_width_at(b) * 0.5 + 0.34, 1.0, 0.024)
	var material := ShaderMaterial.new()
	material.shader = ASPHALT
	material.set_shader_parameter("road_tint", Color("304651"))
	material.set_shader_parameter("dampness", 0.92)
	material.set_shader_parameter("detail_amount", 0.45 if world.low_detail else 1.0)
	_mesh(world, "WaterfallWetDrivingStrip", surface, material)
	_gate(world, begin - 35.0, "WASSERFALL · LINKE SPUR NASS", GOLD, 9.0)


static func _waterfall(world, d: float, side: float, height: float) -> void:
	var basis: Basis = world.frame(d)
	var at: Vector3 = world.position_at(d, side * (world.road_width_at(d) * 0.5 + 4.5))
	var plane := PlaneMesh.new()
	plane.size = Vector2(7.0, height)
	var node := MeshInstance3D.new()
	node.name = "ReferenceWaterfall"
	node.mesh = plane
	var material: StandardMaterial3D = _material(Color("8de0ec"), 0.19)
	material.emission_enabled = true
	material.emission = Color("2c687c")
	material.emission_energy_multiplier = 0.18
	node.material_override = material
	node.transform = Transform3D(basis.rotated(basis.x, PI * 0.5), at + Vector3.UP * height * 0.5)
	world.add_child(node)
	world._prop("rock", at + Vector3.UP * (height - 1.0), Vector3(9, 3, 6), STONE, basis)


static func _lantern(world, at: Vector3, basis: Basis, scale: float = 1.0) -> void:
	world._prop("box", at, Vector3(0.48, 0.78, 0.48) * scale, Color("ffd180"), basis, true)
	for y: float in [-0.46, 0.46]:
		world._prop("cylinder", at + basis.y * y * scale,
			Vector3(0.42, 0.12, 0.42) * scale, Color("805c35"), basis)
	for x: float in [-0.30, 0.30]:
		for z: float in [-0.30, 0.30]:
			world._prop("box", at + (basis.x * x + basis.z * z) * scale,
				Vector3(0.075, 0.91, 0.075) * scale, Color("5c4935"), basis)
	world._prop("reference_small_cone", at + basis.y * 0.64 * scale,
		Vector3(0.48, 0.25, 0.48) * scale, Color("a3753c"), basis)

static func _mine(world, data: Dictionary) -> void:
	var e: Array = data.segment_ends
	var valley := VALLEY.new()
	valley.name = "Valley"
	world.add_child(valley)
	valley.build(world, data)
	_water(world, Vector3(154, 12, -178), Vector2(365, 270), "PassLake")
	_waterfall(world, data.bridge - 59, 1.0, 52.0)
	var spiral_center: Vector3 = world.position_at(float(e[3]) + 200.0)
	_water(world, Vector3(spiral_center.x, -126.0, spiral_center.z), Vector2(650, 650), "MineUndergroundLake")
	_cavern(world, float(e[3]), float(e[8]), 190.0, 280.0)
	for name: String in ["GreatMineCavern", "SharedSpiralChamberWalls", "SharedSpiralChamberRoof"]:
		var cavern: MeshInstance3D = world.get_node_or_null(name)
		if cavern != null:
			cavern.material_override = _stone_material(Color("344a5b") if name != "SharedSpiralChamberRoof" else Color("263d50"))
	for tunnel in data.tunnels:
		_tunnel(world, tunnel, true)
	_landing_portal(world, data.precision_jump)
	_gate(world, 170.0, "TIEFENRAUSCH  /  DAS BERGWERK", GOLD, 12.0)
	_gate(world, float(data.speed_zone.start), "TEMPO ×5", CYAN, 12.0)
	for offset: float in [100.0, 340.0, 590.0]:
		_gate(world, float(e[7]) + offset, "AUSLAUF · TEMPO ZURÜCKNEHMEN", GOLD, 12.0)
	for index in range(ceili((float(e[8]) - float(e[3])) / 24.0)):
		var d: float = float(e[3]) + float(index) * 24.0
		if _inside_cut(d, _cuts(data)):
			continue
		var basis: Basis = world.frame(d)
		var half: float = world.road_width_at(d) * 0.5
		var p: Vector3 = world.position_at(d)
		for side in [-1.0, 1.0]:
			var at: Vector3 = p + basis.x * side * (half + 1.8)
			_lantern(world, at + basis.y * 2.4, basis)
			world._prop("box", at + basis.y * 1.1, Vector3(0.45, 2.2, 0.45), WOOD, basis)
			var base: Vector3 = Vector3(at.x, -128.0, at.z)
			# Upper shaft beams must stop before crossing the next road deck.
			if d < float(e[4]) + 165.0:
				base.y = at.y - 7.0
			_beam(world, base, at - basis.y * 0.4, 0.85, WOOD)
			if index % 2 == 0:
				var branch := FORK.active(world, d)
				if not branch.is_empty() and branch.side == side:
					continue
				var cluster: Vector3 = p + basis.x * side * (half + 12.0)
				for crystal in range(3):
					world._prop("crystal", cluster + basis.z * float(crystal) * 2.5 + basis.y * 2.0,
						Vector3(1.8, 5.0 + float(crystal), 1.8), Color("39c4d2"), basis, true)
				world._prop("rock", cluster - basis.y * 1.5, Vector3(7, 5, 8), Color("53616b"), basis)
		_beam(world, p - basis.x * (half + 2.8) - basis.y * 0.7,
			p + basis.x * (half + 2.8) - basis.y * 0.7, 0.8, WOOD)
		if index % 5 == 0:
			var hut: Vector3 = p + basis.x * (half + 32.0)
			_mining_hut(world, hut, basis)
	_loop_supports(world, data.loop)
	for index in range(18):
		var d: float = lerpf(float(e[9]), float(data.length), (float(index) + 0.4) / 18.0)
		if absf(d - data.bridge) < 280.0:
			continue
		var p: Vector3 = world.position_at(d, -60.0 - float(index % 4) * 12.0)
		if not world._near_road(p, 20.0):
			world._prop("mountain", p - Vector3.UP * 35.0, Vector3(90, 110 + index % 4 * 12, 100), Color("66817a"))
			if index % 3 == 0:
				_mining_hut(world, p + Vector3.UP * 15.0, world.frame(d))
	for d: float in [60.0, 115.0, float(e[9]) + 120.0, float(e[10]) - 70.0]:
		var at: Vector3 = world.position_at(d, -32.0)
		_island_cliff(world, at, 25.0)
		world._prop("fir", at + Vector3.UP * 0.03, Vector3(4, 14, 4), Color("407a60"))
	_waterfall(world, float(e[9]) + 90.0, -1.0, 45.0)
	for d: float in [200.0, float(data.precision_jump.gap_end) + 8.0, float(e[7]) + 70.0]:
		var light := OmniLight3D.new()
		light.name = "MineLandmarkWarmLight"
		light.position = world.position_at(d, -6.5) + world.frame(d).y * 5.5
		light.light_color = Color("ffb74d")
		light.light_energy = 1.1
		light.omni_range = 24.0
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		world.add_child(light)
	world.set_meta("reference_mine_local_lights", 3)


static func _landing_portal(world, jump: Dictionary) -> void:
	var d: float = float(jump.gap_end)
	var basis: Basis = world.frame(d)
	var at: Vector3 = world.position_at(d)
	var half: float = float(jump.landing_half_width) + 1.25
	var height: float = 11.0
	# The opening surrounds the actual landing envelope. Its middle is empty:
	# no backdrop quad or rock primitive closes the visible destination.
	for side: float in [-1.0, 1.0]:
		var p: Vector3 = at + basis.x * side * (half + 0.55)
		world._prop("box", p + basis.y * height * 0.5,
			Vector3(1.1, height, 1.4), WOOD, basis)
		world._prop("box", p + basis.y * 0.65, Vector3(2.0, 1.3, 2.0), Color("6e7480"), basis)
		world._prop("box", p + basis.y * (height - 0.9), Vector3(1.32, 0.5, 1.7), Color("727782"), basis)
		world._prop("box", at + basis.x * side * (half - 0.1) + basis.y * 5.0 + basis.z * 0.8,
			Vector3(0.16, 8.6, 0.10), CYAN, basis, true)
		_lantern(world, p + basis.y * 7.2 + basis.z * 1.0, basis, 1.2)
		var rock: Vector3 = at + basis.x * side * (half + 12.0) - basis.z * 4.0 - basis.y * 4.0
		world._prop("rock", rock, Vector3(9, 18, 10), Color("3f5366"), basis)
	world._prop("box", at + basis.y * (height + 0.55), Vector3(half * 2.0 + 3.0, 1.1, 1.6), WOOD, basis)
	world._prop("box", at + basis.y * (height - 0.06) + basis.z * 0.84,
		Vector3(half * 2.0, 0.17, 0.10), CYAN, basis, true)
	world._sign(at + basis.y * (height + 2.0) + basis.z * 0.9, basis, "TUNNELZIEL", 0.047)
	world.set_meta("reference_landing_aperture", {"distance": d,
		"inner_half_width": half, "inner_height": height, "landing_half_width": jump.landing_half_width,
		"front_wall": false})


static func _cavern(world, begin: float, end: float, half: float, height: float) -> void:
	var course: Dictionary = world.get_meta(COURSES.META)
	var spiral_end: float = float(course.segment_ends[4])
	_spiral_chamber(world, begin, spiral_end)
	begin = spiral_end + 82.0
	var clearance: Dictionary = _loop_cavern_envelope(world, course.loop, half, height)
	var tool: SurfaceTool = _new_surface()
	var count: int = ceili((end - begin) / 35.0)
	for index in range(count):
		var a: float = lerpf(begin, end, float(index) / float(count))
		var b: float = lerpf(begin, end, float(index + 1) / float(count))
		var ba: Basis = world.frame(a)
		var bb: Basis = world.frame(b)
		var wa: float = _cavern_loop_weight(clearance, a)
		var wb: float = _cavern_loop_weight(clearance, b)
		var half_a: float = lerpf(half, float(clearance.half), wa)
		var half_b: float = lerpf(half, float(clearance.half), wb)
		var height_a: float = lerpf(height, float(clearance.height), wa)
		var height_b: float = lerpf(height, float(clearance.height), wb)
		for arc in range(24):
			var t0: float = PI * float(arc) / 24.0
			var t1: float = PI * float(arc + 1) / 24.0
			# Shared angle/distance coordinates give identical adjoining
			# vertices. Per-quad noise previously left cracks between strips.
			var aa: Vector3 = _cavern_vertex(world.position_at(a), ba, a, t0, half_a, height_a)
			var ab: Vector3 = _cavern_vertex(world.position_at(a), ba, a, t1, half_a, height_a)
			var bc: Vector3 = _cavern_vertex(world.position_at(b), bb, b, t1, half_b, height_b)
			var bd: Vector3 = _cavern_vertex(world.position_at(b), bb, b, t0, half_b, height_b)
			var inward: Vector3 = (-ba.x * cos((t0 + t1) * 0.5) - Vector3.UP * sin((t0 + t1) * 0.5)).normalized()
			_quad(tool, aa, ab, bc, bd, inward)
	# Render and physical boundary derive from exactly these triangles.
	_mesh(world, "GreatMineCavern", tool, _stone_material(Color("344a5b")), true)
	world.set_meta("reference_loop_cavern_envelope", clearance)


static func _loop_cavern_envelope(world, data: Dictionary, half: float, height: float) -> Dictionary:
	var result: Dictionary = {"half": half, "height": height, "begin": 0.0, "end": 0.0,
		"max_lateral": 0.0, "max_height": 0.0, "clearance_m": 65.0}
	if data.is_empty():
		return result
	var loop: Script = load("res://scripts/games/kart_physical_loop.gd")
	var origin: Vector3 = world.position_at(float(data.start))
	var axis: Basis = world.frame(float(data.start))
	var lateral: float = 0.0
	var high: float = 0.0
	for index in range(129):
		var u: float = float(index) / 128.0
		var centre: Vector3 = loop.point(world, data, u)
		var frame: Basis = loop.frame_at(world, data, u)
		# Include both road edges, the actual chase position and its near
		# sight corridor. No fitted chamber may cut a valid racing view.
		var points: Array[Vector3] = [
			centre - frame.x * (loop.half_width_of(data) + 4.0),
			centre + frame.x * (loop.half_width_of(data) + 4.0),
			centre + frame.z * 7.2 + frame.y * 3.5,
			centre - frame.z * 24.0 + frame.y * 3.5]
		for p: Vector3 in points:
			var relative: Vector3 = p - origin
			lateral = maxf(lateral, absf(relative.dot(axis.x)))
			high = maxf(high, relative.dot(axis.y))
	var wide: float = maxf(half, (lateral + 55.0) * 1.55)
	var ellipse_fraction: float = sqrt(maxf(0.1, 1.0 - pow((lateral + 10.0) / wide, 2.0)))
	result.half = wide
	result.height = maxf(height, (high + 65.0 + 35.0) / ellipse_fraction)
	result.begin = float(data.start)
	result.end = float(data.start) + loop.advance_of(data)
	result.max_lateral = lateral
	result.max_height = high
	return result


static func _cavern_loop_weight(envelope: Dictionary, distance: float) -> float:
	if float(envelope.end) <= float(envelope.begin):
		return 0.0
	return smoothstep(float(envelope.begin) - 280.0, float(envelope.begin) - 140.0, distance) * (
		1.0 - smoothstep(float(envelope.end) + 140.0, float(envelope.end) + 280.0, distance))


static func _cavern_vertex(at: Vector3, basis: Basis, distance: float, angle: float,
		half: float, height: float) -> Vector3:
	var variation: float = sin(distance * 0.012 + angle * 5.0) * 5.0 + sin(distance * 0.035 - angle * 9.0) * 2.0
	return at + basis.x * cos(angle) * (half + variation) + Vector3.UP * (sin(angle) * height - 35.0)


static func _spiral_chamber(world, begin: float, end: float) -> void:
	var centre := Vector3.ZERO
	var lower: float = INF
	var upper: float = -INF
	for index in range(128):
		var point: Vector3 = world.position_at(lerpf(begin, end, float(index) / 127.0))
		centre += point
		lower = minf(lower, point.y)
		upper = maxf(upper, point.y)
	centre /= 128.0
	var radius: float = 0.0
	for index in range(128):
		var point: Vector3 = world.position_at(lerpf(begin, end, float(index) / 127.0))
		radius = maxf(radius, Vector2(point.x - centre.x, point.z - centre.z).length())
	radius += 70.0
	var floor_y: float = lower - 110.0
	var wall_y: float = upper + 28.0
	var roof_y: float = upper + 82.0
	var wall: SurfaceTool = _new_surface()
	var roof: SurfaceTool = _new_surface()
	var portals: Array[Vector3] = []
	for index in range(ceili(float(world.length) / 8.0)):
		var point: Vector3 = world.position_at(float(index) * 8.0)
		var radial: float = Vector2(point.x - centre.x, point.z - centre.z).length()
		if absf(radial - radius) < 28.0 and point.y < wall_y:
			portals.append(point)
	for arc in range(64):
		var a: float = TAU * float(arc) / 64.0
		var b: float = TAU * float(arc + 1) / 64.0
		var radial_a := Vector3(cos(a), 0.0, sin(a))
		var radial_b := Vector3(cos(b), 0.0, sin(b))
		var ra: float = radius + 4.0 * sin(a * 7.0) + 2.0 * sin(a * 17.0)
		var rb: float = radius + 4.0 * sin(b * 7.0) + 2.0 * sin(b * 17.0)
		for band in range(16):
			var y0: float = lerpf(floor_y, wall_y, float(band) / 16.0)
			var y1: float = lerpf(floor_y, wall_y, float(band + 1) / 16.0)
			var middle: Vector3 = centre + (radial_a * ra + radial_b * rb) * 0.5
			middle.y = (y0 + y1) * 0.5
			var opening: bool = false
			for portal: Vector3 in portals:
				if Vector2(middle.x - portal.x, middle.z - portal.z).length() < 26.0 and middle.y > portal.y - 12.0 and middle.y < portal.y + 28.0:
					opening = true
					break
			if opening:
				continue
			_quad(wall, Vector3(centre.x + radial_a.x * ra, y0, centre.z + radial_a.z * ra),
				Vector3(centre.x + radial_b.x * rb, y0, centre.z + radial_b.z * rb),
				Vector3(centre.x + radial_b.x * rb, y1, centre.z + radial_b.z * rb),
				Vector3(centre.x + radial_a.x * ra, y1, centre.z + radial_a.z * ra), -(radial_a + radial_b).normalized())
		# A small intentional skylight remains at the top. No spiralling
		# duplicate ceilings cross any of the two driving decks.
		for ring in range(8):
			var outer: float = lerpf(1.0, 0.12, float(ring) / 8.0)
			var inner: float = lerpf(1.0, 0.12, float(ring + 1) / 8.0)
			var y_outer: float = lerpf(wall_y, roof_y, sin((1.0 - outer) * PI * 0.5))
			var y_inner: float = lerpf(wall_y, roof_y, sin((1.0 - inner) * PI * 0.5))
			_quad(roof, Vector3(centre.x + radial_a.x * ra * outer, y_outer, centre.z + radial_a.z * ra * outer),
				Vector3(centre.x + radial_b.x * rb * outer, y_outer, centre.z + radial_b.z * rb * outer),
				Vector3(centre.x + radial_b.x * rb * inner, y_inner, centre.z + radial_b.z * rb * inner),
				Vector3(centre.x + radial_a.x * ra * inner, y_inner, centre.z + radial_a.z * ra * inner), Vector3.DOWN)
	_mesh(world, "SharedSpiralChamberWalls", wall, _material(Color("354b59"), 0.96))
	_mesh(world, "SharedSpiralChamberRoof", roof, _material(Color("29404d"), 0.97))
	world.set_meta("reference_spiral_chamber", {"centre": centre, "radius": radius,
		"floor": floor_y, "wall_top": wall_y, "roof": roof_y, "source_begin": begin, "source_end": end})


static func _mining_hut(world, at: Vector3, basis: Basis) -> void:
	world._prop("box", at + basis.y * 3.0, Vector3(8, 6, 7), WOOD, basis)
	world._prop("roof", at + basis.y * 7.1, Vector3(9.5, 2.8, 8.5), Color("4b5057"), basis)
	for x in [-2.5, 2.5]:
		world._prop("box", at + basis.y * 3.6 + basis.x * x + basis.z * 3.6, Vector3(1.4, 1.8, 0.15), GOLD, basis, true)
	world._prop("box", at - basis.y * 0.5, Vector3(12, 0.8, 11), Color("695144"), basis)
	_lantern(world, at + basis.y * 5.0 + basis.z * 4.0, basis)
	for x in [-3.5, 3.5]:
		_beam(world, at + basis.x * x - Vector3.UP * 15.0, at + basis.x * x, 0.7, WOOD)


static func _loop_supports(world, data: Dictionary) -> void:
	if data.is_empty():
		return
	var loop: Script = load("res://scripts/games/kart_physical_loop.gd")
	# A vertical pier from a high loop edge can cross the separate return lane.
	# Reserve the actual deck, kart and chase-camera corridor before placing
	# any pier. The 1.2m margin encloses a 1.4m square beam's diagonal radius.
	var rows: Array = loop.deck_rows(world, data)
	var cells: Array[Dictionary] = []
	var face_indices: Array[int] = [0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6,
		0, 3, 7, 0, 7, 4, 1, 5, 6, 1, 6, 2, 0, 4, 5, 0, 5, 1, 3, 2, 6, 3, 6, 7]
	for row_index in range(rows.size() - 1):
		var a: Dictionary = rows[row_index]
		var b: Dictionary = rows[row_index + 1]
		var right_a: Vector3 = (a.right - a.left).normalized()
		var right_b: Vector3 = (b.right - b.left).normalized()
		var forward_a: Vector3 = a.up.cross(right_a).normalized()
		var forward_b: Vector3 = b.up.cross(right_b).normalized()
		var left_a: Vector3 = a.left - right_a * 1.2 - forward_a * 1.2
		var outer_a: Vector3 = a.right + right_a * 1.2 - forward_a * 1.2
		var left_b: Vector3 = b.left - right_b * 1.2 + forward_b * 1.2
		var outer_b: Vector3 = b.right + right_b * 1.2 + forward_b * 1.2
		var corners: Array[Vector3] = [left_a - a.up * 1.82, outer_a - a.up * 1.82,
			outer_b - b.up * 1.82, left_b - b.up * 1.82,
			left_a + a.up * 4.8, outer_a + a.up * 4.8,
			outer_b + b.up * 4.8, left_b + b.up * 4.8]
		var bounds: AABB = AABB(corners[0], Vector3.ZERO)
		var center: Vector3 = Vector3.ZERO
		for corner: Vector3 in corners:
			bounds = bounds.expand(corner)
			center += corner / 8.0
		var faces := PackedVector3Array()
		for corner_index: int in face_indices:
			faces.append(corners[corner_index])
		cells.append({"bounds": bounds, "faces": faces, "center": center})
	var clears_decks: Callable = func(from: Vector3, to: Vector3) -> bool:
		var bounds: AABB = AABB(from, Vector3.ZERO).expand(to).grow(0.0001)
		for cell: Dictionary in cells:
			if not bounds.intersects(cell.bounds):
				continue
			var faces: PackedVector3Array = cell.faces
			var from_inside: bool = true
			var to_inside: bool = true
			for face_index in range(0, faces.size(), 3):
				var p: Vector3 = faces[face_index]
				var q: Vector3 = faces[face_index + 1]
				var r: Vector3 = faces[face_index + 2]
				if Geometry3D.segment_intersects_triangle(from, to, p, q, r) != null:
					return false
				var normal: Vector3 = (q - p).cross(r - p).normalized()
				var inward: float = signf(normal.dot(cell.center - p))
				from_inside = from_inside and normal.dot(from - p) * inward >= -0.0001
				to_inside = to_inside and normal.dot(to - p) * inward >= -0.0001
			if from_inside or to_inside:
				return false
		return true
	var support_report: Array[Dictionary] = []
	for index in range(0, 41):
		var u: float = float(index) / 40.0
		var at: Vector3 = loop.point(world, data, u)
		var basis: Basis = loop.frame_at(world, data, u)
		for side in [-1.0, 1.0]:
			var edge: Vector3 = at + basis.x * side * 10.8
			world._prop("box", edge, Vector3(0.85, 0.8, 3.0), WOOD, basis)
			_lantern(world, edge + basis.y * 1.7, basis, 0.8)
			if index % 5 == 0:
				var anchor: Vector3 = edge - basis.y
				var outward: Vector3 = Vector3(basis.x.x, 0.0, basis.x.z).normalized() * side
				var placed: bool = false
				for offset: float in [0.0, 4.0, 8.0, 12.0, 18.0, 26.0, 38.0, 54.0, 76.0]:
					var top: Vector3 = anchor + outward * offset
					var floor_point := Vector3(edge.x + outward.x * offset, -125.0, edge.z + outward.z * offset)
					if not clears_decks.call(floor_point, top):
						continue
					if offset > 0.0 and not clears_decks.call(top, anchor):
						continue
					_beam(world, floor_point, top, 1.4, WOOD)
					if offset > 0.0:
						_beam(world, top, anchor, 1.4, WOOD)
					world._prop("rock", floor_point + Vector3.UP * 2.5, Vector3(5, 7, 6), Color("6b6970"))
					support_report.append({"u": u, "side": side, "outward_m": offset,
						"floor": floor_point, "top": top, "anchor": anchor})
					placed = true
					break
				if not placed:
					push_error("[ReferenceLoopSupports] No clear pier and bracket at u=%.3f side=%.0f" % [u, side])
		if u > 0.37 and u < 0.62:
			var a: Vector3 = at - basis.x * 11.0
			var b: Vector3 = at + basis.x * 11.0
			_beam(world, a, a + basis.y * 6.0, 0.85, WOOD)
			_beam(world, b, b + basis.y * 6.0, 0.85, WOOD)
			_beam(world, a + basis.y * 6.0, b + basis.y * 6.0, 0.85, WOOD)
	world.set_meta("reference_loop_supports", {"piers": support_report,
		"deck_rows": rows.size(), "reserved_height_m": 3.6, "beam_envelope_margin_m": 1.2})



static func _finish_reference_materials(world) -> void:
	# _prop batches receive the classic generic vertex-colour material. Bind
	# the authored rock/turf materials after that one flush, by dedicated keys.
	var cliff: ShaderMaterial = _stone_material(Color("bc9673"))
	cliff.set_shader_parameter("strata_strength", 0.095)
	var turf := ShaderMaterial.new()
	turf.shader = TURF
	var crystal: StandardMaterial3D = _material(Color.WHITE, 0.29, 0.08)
	crystal.vertex_color_use_as_albedo = true
	crystal.vertex_color_is_srgb = true
	crystal.emission_enabled = true
	crystal.emission = Color("39c4d2")
	crystal.emission_energy_multiplier = 0.28
	var tiny_instances: int = 0
	for child: Node in world.get_children():
		if not child is MultiMeshInstance3D:
			continue
		var node := child as MultiMeshInstance3D
		if str(node.name).begins_with("Decor_reference_cliff_rock"):
			node.material_override = cliff
		elif str(node.name).begins_with("Decor_reference_cliff_turf"):
			node.material_override = turf
		elif str(node.name).begins_with("Decor_crystal") and str(world.track_id) == "tiefenrausch":
			# Opaque faceted gems retain real light and shadow; an unshaded glow
			# material previously erased all visible three-dimensional facets.
			node.material_override = crystal
		elif str(node.name).begins_with("Decor_reference_small_globe"):
			tiny_instances += node.multimesh.instance_count
	world.set_meta("reference_small_globe_budget", {"instances": tiny_instances,
		"radial_segments": 12, "rings": 6, "classic_sphere_untouched": true,
		"measured_performance": false})


static func _reference_foliage(world) -> void:
	if world.scenery_plants.is_empty():
		return
	# Reuse only the production mesh/material/LOD instancer. Its legacy sky,
	# ground-height guess, extra placement and light pools are not invoked.
	var scenery: Script = load("res://scripts/games/visual/kart_scenery.gd")
	var tier: String = scenery.quality_name(world)
	var budget: Dictionary = scenery.BUDGETS[tier].duplicate(true)
	budget.density = 1.0
	for species: String in world.scenery_plants:
		for lod_entry: Array in budget.lods:
			if scenery.mesh(species, int(lod_entry[0])) == null:
				push_error("Reference foliage is missing an existing production mesh: %s LOD%d" % [species, int(lod_entry[0])])
				return
	var root := Node3D.new()
	root.name = "ReferenceCoastFoliage"
	world.add_child(root)
	var stats: Dictionary = {"quality": tier, "species": {}, "source": "assets/kart/scenery/models",
		"placement_owner": "kart_reference_environment", "visual_acceptance": false, "measured_device_performance": false}
	var material: ShaderMaterial = scenery.foliage_material(world, {"wind": 0.38, "fill": 0.10}, budget)
	scenery._instance_plants(world, root, material, budget, stats)
	var palm_material: ShaderMaterial = material.duplicate()
	palm_material.set_shader_parameter("broad_frond_coverage", 0.90)
	for child: Node in root.get_children():
		if child is MultiMeshInstance3D and str(child.get_meta("scenery_species", "")) == "palme":
			child.material_override = palm_material
	stats["palm_core_coverage"] = 0.90
	world.set_meta("reference_authored_foliage", stats)


static func _branch(world, data: Dictionary) -> void:
	var edge: Dictionary = world.get_meta(FORK.KEY)
	var deck := _new_surface()
	var rail := _new_surface()
	var start: float = edge.start
	var count := ceili(edge.end - start)
	var mine: bool = edge.layer == -1
	for n in range(5):
		var approach := start + n * 9.0
		var b: Basis = world.frame(approach)
		var arrow: Vector3 = world.position_at(approach, edge.side * (2.6 + n * 0.9)) + b.y * 0.10
		for side in [-1,1]:
			VALLEY.beam(world, arrow + b.x * side * 0.95 + b.z, arrow + b.x * edge.side * 0.45 - b.z, 0.22, GOLD)
	for i in range(count):
		var a := start + i
		var b := minf(edge.end, a + 1.0)
		var pa := FORK.point(world, edge, a)
		var pb := FORK.point(world, edge, b)
		var xa: Vector3 = world.frame(a).x * edge.side
		var xb: Vector3 = world.frame(b).x * edge.side
		var outer_a := pa + xa * FORK.HALF
		var outer_b := pb + xb * FORK.HALF
		var inner_a := outer_a - xa * minf(FORK.HALF * 2.0, FORK.offset(edge, a))
		var inner_b := outer_b - xb * minf(FORK.HALF * 2.0, FORK.offset(edge, b))
		_quad(deck, inner_a, outer_a, outer_b, inner_b, world.frame(a).y)
		var rise := Vector3.UP
		_quad(rail, outer_a, outer_a + rise, outer_b + rise, outer_b, -xa)
		if FORK.separate(edge, a):
			_quad(rail, inner_a, inner_a + rise, inner_b + rise, inner_b, xa)
			if mine and a < 440:
				_quad(rail, inner_a + rise * 7, outer_a + rise * 7, outer_b + rise * 7, inner_b + rise * 7, -rise)
				if i % 9 == 0:
					for post in [inner_a, outer_a]:
						VALLEY.beam(world, post, post + rise * 7, 0.48, WOOD)
					VALLEY.beam(world, inner_a + rise * 7, outer_a + rise * 7, 0.6, WOOD)
					world._prop("box", pa + rise * 6.4, Vector3(1.6,0.3,0.6),GOLD,world.frame(a),true)
			elif not mine:
				VALLEY.beam(world, inner_a, outer_a, 0.075, WOOD)
		if i % 7 == 0:
			world._prop("box", outer_a + rise, Vector3(0.35,0.55,0.35),GOLD,world.frame(a),true)
	_mesh(world, "ServiceRoad" if mine else "SprayPier", deck, _material(Color("596578") if mine else Color("be8953")), true)
	_mesh(world, "BranchRails", rail, _material(Color("775241") if mine else Color("168888")), true)
