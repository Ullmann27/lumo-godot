extends RefCounted
## Render-only construction of the one shark-bay encounter. The race runtime
## owns its clock, mouth transform, hit radii and recovery. No motion controller
## or collision shape is introduced by this art layer.
const FIRE = preload("res://assets/shaders/kart_reference_bay_fire.gdshader")
const MOUTH_CENTER: Vector3 = Vector3(0.0, 2.0, 1.35)
const MOUTH_RADII: Vector3 = Vector3(1.60, 1.25, 0.62)
const FIRE_META: StringName = &"lumo_bay_fire_material"
const BLUE: Color = Color("257db1")
const PALE: Color = Color("eeeedd")
const NAVY: Color = Color("16374f")
const CYAN: Color = Color("42dbe5")
const BODY_PROFILE: Array[Vector4] = [
	Vector4(4.35, 0.0, 0.0, 0.70), Vector4(4.10, 0.62, 0.63, 0.52),
	Vector4(3.65, 1.45, 1.0, 0.20), Vector4(2.90, 1.92, 1.20, -0.05),
	Vector4(1.80, 2.07, 1.50, -0.20), Vector4(0.40, 2.02, 1.70, -0.30),
	Vector4(-1.0, 1.72, 1.52, -0.35), Vector4(-2.20, 1.12, 1.17, -0.40),
	Vector4(-3.35, 0.50, 0.65, -0.50), Vector4(-4.10, 0.0, 0.0, -0.55)]


static func _material(color: Color, roughness: float = 0.40, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


static func _node(parent: Node3D, name_value: String, mesh: Mesh, material: Material,
		at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.name = name_value
	result.mesh = mesh
	result.material_override = material
	result.position = at
	parent.add_child(result)
	return result


static func _ellipsoid(parent: Node3D, name_value: String, at: Vector3, size: Vector3,
		material: Material, detail: int = 24) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = detail
	mesh.rings = maxi(8, detail / 2)
	var result := _node(parent, name_value, mesh, material, at)
	result.scale = size
	return result


static func _box(parent: Node3D, name_value: String, at: Vector3, size: Vector3,
		material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _node(parent, name_value, mesh, material, at)


static func _beam(parent: Node3D, name_value: String, a: Vector3, b: Vector3,
		width: float, depth: float, material: Material) -> MeshInstance3D:
	var result := _box(parent, name_value, (a + b) * 0.5,
		Vector3(width, a.distance_to(b), depth), material)
	result.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return result


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		ca: Color = Color.WHITE, cb: Color = Color.WHITE, cc: Color = Color.WHITE) -> void:
	surface.set_color(ca)
	surface.add_vertex(a)
	surface.set_color(cb)
	surface.add_vertex(b)
	surface.set_color(cc)
	surface.add_vertex(c)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ca: Color = Color.WHITE, cb: Color = Color.WHITE,
		cc: Color = Color.WHITE, cd: Color = Color.WHITE) -> void:
	_triangle(surface, a, b, c, ca, cb, cc)
	_triangle(surface, a, c, d, ca, cc, cd)


static func _surface() -> SurfaceTool:
	var result := SurfaceTool.new()
	result.begin(Mesh.PRIMITIVE_TRIANGLES)
	result.set_smooth_group(0)
	return result


static func _finish(surface: SurfaceTool) -> ArrayMesh:
	surface.generate_normals()
	surface.index()
	return surface.commit()


static func _batch_static_children(parent: Node3D, excluded: Array[String]) -> void:
	var groups: Dictionary = {}
	for child: Node in parent.get_children():
		if not child is MeshInstance3D or str(child.name) in excluded:
			continue
		var node := child as MeshInstance3D
		var material: Material = node.material_override
		var key: int = material.get_instance_id()
		if not groups.has(key):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = {"surface": surface, "material": material}
		var builder: SurfaceTool = groups[key].surface
		builder.append_from(node.mesh, 0, node.transform)
		node.free()
	for key: int in groups:
		var builder: SurfaceTool = groups[key].surface
		builder.index()
		_node(parent, "BayStaticBatch", builder.commit(), groups[key].material)


static func _body_point(latitude: float, angle: float) -> Vector3:
	var shape: Vector4 = _body_profile(latitude / PI)
	return Vector3(cos(angle) * shape.y, shape.x, sin(angle) * shape.z + shape.w)


static func _body_profile(fraction: float) -> Vector4:
	var cursor: float = clampf(fraction, 0.0, 1.0) * (BODY_PROFILE.size() - 1)
	var index: int = mini(floori(cursor), BODY_PROFILE.size() - 2)
	var t: float = cursor - index
	var a: Vector4 = BODY_PROFILE[maxi(0, index - 1)]
	var b: Vector4 = BODY_PROFILE[index]
	var c: Vector4 = BODY_PROFILE[index + 1]
	var d: Vector4 = BODY_PROFILE[mini(index + 2, BODY_PROFILE.size() - 1)]
	var shape: Vector4 = 0.5 * (b * 2.0 + (c - a) * t
		+ (a * 2.0 - b * 5.0 + c * 4.0 - d) * t * t
		+ (-a + b * 3.0 - c * 3.0 + d) * t * t * t)
	shape.y = maxf(0.0, shape.y)
	shape.z = maxf(0.0, shape.z)
	return shape


static func _body_profile_at_height(height: float) -> Vector4:
	var low: float = 0.0
	var high: float = 1.0
	for step in range(16):
		var middle: float = (low + high) * 0.5
		if _body_profile(middle).x > height:
			low = middle
		else:
			high = middle
	return _body_profile((low + high) * 0.5)


static func _face_shell(start_angle: float, end_angle: float) -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const SECTIONS: int = 40
	const BANDS: int = 6
	for section in range(SECTIONS):
		for band in range(BANDS):
			var points: Array[Vector3] = []
			var colors: Array[Color] = []
			for key: Vector2 in [Vector2(section, band), Vector2(section, band + 1),
				Vector2(section + 1, band + 1), Vector2(section + 1, band)]:
				var a: float = lerpf(start_angle, end_angle, key.x / SECTIONS)
				var u: float = key.y / BANDS
				var inner := Vector3(cos(a) * 1.60, sin(a) * 1.25, 0.50)
				var outer := Vector3(cos(a) * 1.98, sin(a) * 1.80, 0.0)
				var body: Vector4 = _body_profile_at_height(outer.y + MOUTH_CENTER.y)
				outer.x = clampf(outer.x, -body.y * 0.96, body.y * 0.96)
				outer.z = body.w + body.z * sqrt(maxf(0.0, 1.0 - pow(outer.x / maxf(body.y, 0.01), 2.0))) - MOUTH_CENTER.z - 0.035
				var point: Vector3 = inner.lerp(outer, smoothstep(0.0, 1.0, u))
				point.z += sin(u * PI) * 0.13
				points.append(point)
				var blue_weight: float = smoothstep(0.60, 1.25, point.y) * smoothstep(0.06, 0.34, u)
				colors.append(PALE.lerp(BLUE, blue_weight))
			_quad(surface, points[0], points[3], points[2], points[1], colors[0], colors[3], colors[2], colors[1])
	return _finish(surface)


static func _skin_color(point: Vector3, angle: float) -> Color:
	var front: float = sin(angle)
	var belly: float = smoothstep(0.36, 0.70, front) * (1.0 - smoothstep(0.55, 1.25, point.y))
	var top_tint: float = clampf((point.y + 2.0) / 6.0, 0.0, 1.0)
	var blue: Color = Color("175f91").lerp(Color("3997c4"), top_tint)
	return blue.lerp(PALE, belly)


static func _body_mesh() -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const ROWS: int = 28
	const COLUMNS: int = 40
	for row in range(ROWS):
		var la: float = PI * float(row) / ROWS
		var lb: float = PI * float(row + 1) / ROWS
		for column in range(COLUMNS):
			var aa: float = TAU * float(column) / COLUMNS
			var ab: float = TAU * float(column + 1) / COLUMNS
			var a: Vector3 = _body_point(la, aa)
			var b: Vector3 = _body_point(lb, aa)
			var c: Vector3 = _body_point(lb, ab)
			var d: Vector3 = _body_point(la, ab)
			if row == 0:
				_triangle(surface, a, b, c, _skin_color(a, aa), _skin_color(b, aa), _skin_color(c, ab))
			elif row == ROWS - 1:
				_triangle(surface, a, c, d, _skin_color(a, aa), _skin_color(c, ab), _skin_color(d, ab))
			else:
				_quad(surface, a, b, c, d, _skin_color(a, aa), _skin_color(b, aa), _skin_color(c, ab), _skin_color(d, ab))
	return _finish(surface)


static func _flipper_mesh(side: float) -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const SPANS: int = 12
	const SECTIONS: int = 12
	for span in range(SPANS):
		for section in range(SECTIONS):
			var points: Array[Vector3] = []
			for key: Vector2 in [Vector2(span, section), Vector2(span + 1, section),
				Vector2(span + 1, section + 1), Vector2(span, section + 1)]:
				var u: float = key.x / SPANS
				var angle: float = TAU * key.y / SECTIONS
				var chord: float = lerpf(0.90, 0.035, pow(u, 0.76))
				var thickness: float = lerpf(0.23, 0.018, u)
				points.append(Vector3(side * (1.28 + 2.65 * u),
					-0.65 - 0.90 * u + thickness * cos(angle), -0.10 - 0.70 * u + chord * sin(angle)))
			if side > 0.0:
				_quad(surface, points[0], points[1], points[2], points[3])
			else:
				_quad(surface, points[3], points[2], points[1], points[0])
	return _finish(surface)


static func _fin_mesh() -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const LEVELS: int = 12
	const SIDES: int = 12
	for level in range(LEVELS):
		for side in range(SIDES):
			var points: Array[Vector3] = []
			for key: Vector2 in [Vector2(level, side), Vector2(level + 1, side),
				Vector2(level + 1, side + 1), Vector2(level, side + 1)]:
				var u: float = key.x / LEVELS
				var angle: float = TAU * key.y / SIDES
				var width: float = lerpf(0.20, 0.012, u)
				var chord: float = lerpf(1.30, 0.018, pow(u, 0.72))
				points.append(Vector3(cos(angle) * width, 1.70 * u,
					-0.25 - 0.55 * u + sin(angle) * chord))
			_quad(surface, points[0], points[3], points[2], points[1])
	return _finish(surface)


static func _mouth_mesh() -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const SEGMENTS: int = 64
	const RINGS: int = 6
	for ring in range(RINGS):
		for segment in range(SEGMENTS):
			var points: Array[Vector3] = []
			var colors: Array[Color] = []
			for key: Vector2 in [Vector2(ring, segment), Vector2(ring + 1, segment),
				Vector2(ring + 1, segment + 1), Vector2(ring, segment + 1)]:
				var r: float = key.x / RINGS
				var a: float = TAU * key.y / SEGMENTS
				points.append(Vector3(cos(a) * MOUTH_RADII.x * r,
					sin(a) * MOUTH_RADII.y * r, 0.16 + 0.35 * r * r))
				colors.append(Color("301720").lerp(Color("823447"), pow(r, 1.5)))
			if ring == 0:
				_triangle(surface, points[0], points[2], points[1], colors[0], colors[2], colors[1])
			else:
				_quad(surface, points[0], points[3], points[2], points[1], colors[0], colors[3], colors[2], colors[1])
	return _finish(surface)


static func _lip_mesh(start_angle: float, end_angle: float, thickness: float) -> ArrayMesh:
	var surface: SurfaceTool = _surface()
	const SEGMENTS: int = 40
	const SIDES: int = 10
	for segment in range(SEGMENTS):
		for side in range(SIDES):
			var points: Array[Vector3] = []
			for key: Vector2 in [Vector2(segment, side), Vector2(segment + 1, side),
				Vector2(segment + 1, side + 1), Vector2(segment, side + 1)]:
				var angle: float = lerpf(start_angle, end_angle, key.x / SEGMENTS)
				var around: float = TAU * key.y / SIDES
				var radial := Vector3(cos(angle), sin(angle), 0.0)
				var center := Vector3(cos(angle) * MOUTH_RADII.x,
					sin(angle) * MOUTH_RADII.y, 0.50)
				points.append(center + radial * cos(around) * thickness + Vector3.FORWARD * sin(around) * thickness)
			_quad(surface, points[0], points[1], points[2], points[3])
	return _finish(surface)


static func _teeth(parent: Node3D, upper: bool, material: Material) -> void:
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.025
	tooth.bottom_radius = 0.125
	tooth.height = 0.31
	tooth.radial_segments = 8
	var teeth := MultiMesh.new()
	teeth.transform_format = MultiMesh.TRANSFORM_3D
	teeth.mesh = tooth
	teeth.instance_count = 11
	for index in range(teeth.instance_count):
		var angle: float = lerpf(0.12, PI - 0.12, float(index) / 10.0)
		if not upper:
			angle = -angle
		var inward := Vector3(-cos(angle), -sin(angle), 0.0).normalized()
		var center := Vector3(cos(angle) * 1.48, sin(angle) * 1.10, 0.55)
		teeth.set_instance_transform(index, Transform3D(Basis(Quaternion(Vector3.UP, inward)), center))
	var node := MultiMeshInstance3D.new()
	node.name = "UpperTeeth" if upper else "LowerTeeth"
	node.multimesh = teeth
	node.material_override = material
	parent.add_child(node)


static func create_shark(parent: Node3D) -> Dictionary:
	var body := Node3D.new()
	body.name = "SharkBody"
	parent.add_child(body)
	var skin: StandardMaterial3D = _material(Color.WHITE, 0.31)
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.clearcoat_enabled = true
	skin.clearcoat = 0.35
	skin.clearcoat_roughness = 0.26
	_node(body, "ContinuousSharkSkin", _body_mesh(), skin)
	var blue: StandardMaterial3D = _material(BLUE, 0.32)
	var pale: StandardMaterial3D = _material(PALE, 0.43)
	var mouth := Node3D.new()
	mouth.name = "MouthContact"
	mouth.position = MOUTH_CENTER
	body.add_child(mouth)
	var inside: StandardMaterial3D = _material(Color.WHITE, 0.76)
	inside.vertex_color_use_as_albedo = true
	inside.vertex_color_is_srgb = true
	_node(mouth, "MouthCavity", _mouth_mesh(), inside)
	_node(mouth, "UpperJawShell", _face_shell(0.0, PI), skin)
	_node(mouth, "UpperLip", _lip_mesh(0.0, PI, 0.075), pale)
	var jaw := Node3D.new()
	jaw.name = "LowerJaw"
	mouth.add_child(jaw)
	_node(jaw, "LowerJawShell", _face_shell(PI, TAU), skin)
	_node(jaw, "LowerLip", _lip_mesh(PI, TAU, 0.105), pale)
	_teeth(mouth, true, pale)
	_teeth(jaw, false, pale)
	var left: MeshInstance3D = _node(body, "LeftPectoralFin", _flipper_mesh(-1.0), blue)
	var right: MeshInstance3D = _node(body, "RightPectoralFin", _flipper_mesh(1.0), blue)
	body.set_meta(&"lumo_flippers", [left, right])
	var dorsal: MeshInstance3D = _node(body, "DorsalFin", _fin_mesh(), blue, Vector3(0.0, -0.60, -1.30))
	dorsal.rotation.x = -PI * 0.5
	var tail: MeshInstance3D = _node(body, "TailFin", _fin_mesh(), blue, Vector3(0.0, -3.50, -0.50))
	tail.rotation.z = PI
	tail.scale = Vector3(1.2, 0.85, 1.1)
	body.set_meta(&"lumo_tail_fin", tail)
	var eyes: StandardMaterial3D = _material(Color("fff8e6"), 0.24)
	var pupil: StandardMaterial3D = _material(Color("102339"), 0.20)
	var iris: StandardMaterial3D = _material(Color("2f9eb6"), 0.23)
	var gills: StandardMaterial3D = _material(Color("155178"), 0.52)
	for side: float in [-1.0, 1.0]:
		_ellipsoid(body, "EyeWhite", Vector3(side * 1.72, 3.15, 0.82), Vector3(0.63, 0.73, 0.48), eyes, 20)
		_ellipsoid(body, "EyeIris", Vector3(side * 1.69, 3.12, 1.055), Vector3(0.34, 0.45, 0.14), iris, 16)
		_ellipsoid(body, "EyePupil", Vector3(side * 1.67, 3.12, 1.11), Vector3(0.22, 0.34, 0.08), pupil, 16)
		_ellipsoid(body, "EyeCatchlight", Vector3(side * 1.65 - 0.05, 3.24, 1.16), Vector3(0.09, 0.11, 0.05), eyes, 16)
		var brow: MeshInstance3D = _ellipsoid(body, "FriendlyBrow", Vector3(side * 1.68, 3.46, 0.83), Vector3(0.69, 0.16, 0.35), blue, 20)
		brow.rotation.z = side * -0.10
		for index in range(3):
			var gill: MeshInstance3D = _ellipsoid(body, "Gill", Vector3(side * (1.92 - index * 0.02), 0.42 - index * 0.29, 0.30), Vector3(0.08, 0.32, 0.31), gills, 16)
			gill.rotation.x = -0.22
	_batch_static_children(body, ["ContinuousSharkSkin", "LeftPectoralFin", "RightPectoralFin", "TailFin"])
	return {"body": body, "mouth": mouth, "jaw": jaw}


static func create_warning_fin(parent: Node3D) -> MeshInstance3D:
	return _node(parent, "SharkWarningFin", _fin_mesh(), _material(BLUE, 0.31))


static func animate_shark(body: Node3D, seconds: float, state: Dictionary) -> void:
	var rise: float = float(state.get("rise", 0.0))
	var fins: Array = body.get_meta(&"lumo_flippers", [])
	for index in range(fins.size()):
		var side: float = -1.0 if index == 0 else 1.0
		fins[index].rotation.z = side * (0.04 * sin(seconds * 4.0) + rise * 0.06)
	var tail: Variant = body.get_meta(&"lumo_tail_fin", null)
	if is_instance_valid(tail):
		tail.rotation.y = sin(seconds * 3.4) * 0.14


static func _torus(parent: Node3D, name_value: String, radius: float, width: float,
		material: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius
	mesh.outer_radius = radius + width
	mesh.rings = 80
	mesh.ring_segments = 10
	var node: MeshInstance3D = _node(parent, name_value, mesh, material, at)
	node.rotation.x = PI * 0.5
	return node


static func _label(parent: Node3D, text_value: String, at: Vector3, pixel_size: float) -> void:
	var label := Label3D.new()
	label.text = text_value
	label.position = at
	label.font_size = 64
	label.pixel_size = pixel_size
	label.outline_size = 7
	label.outline_modulate = NAVY
	label.no_depth_test = false
	parent.add_child(label)


static func build_fire_ring(world: Node3D, zone: Dictionary) -> Node3D:
	var distance: float = float(zone.ring_distance)
	var frame: Basis = world.frame(distance)
	var center: Vector3 = world.position_at(distance) + frame.y * float(zone.ring_height)
	var radius: float = float(zone.ring_radius)
	var root := Node3D.new()
	root.name = "SharkBayFireRig"
	root.transform = Transform3D(frame, center)
	world.add_child(root)
	var steel: StandardMaterial3D = _material(Color("8f9ca5"), 0.39, 0.46)
	var joint_steel: StandardMaterial3D = _material(Color("506778"), 0.46, 0.35)
	var dark: StandardMaterial3D = _material(NAVY, 0.42, 0.32)
	var brass: StandardMaterial3D = _material(Color("bd8a39"), 0.39, 0.55)
	var cyan: StandardMaterial3D = _material(CYAN, 0.34, 0.14)
	var stone: StandardMaterial3D = _material(Color("c8b18f"), 0.91)
	_torus(root, "SharkBayFireRing", radius, 0.38, brass)
	_torus(root, "RingRearCollar", radius + 0.20, 0.18, dark, Vector3(0.0, 0.0, -0.16))
	var fire := ShaderMaterial.new()
	fire.shader = FIRE
	fire.set_shader_parameter("inner_radius", radius + 0.23)
	fire.set_shader_parameter("outer_radius", radius + 1.55)
	var flame: MeshInstance3D = _torus(root, "SharkBayVisibleFlames", radius + 0.23, 1.32, fire)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.set_meta(FIRE_META, fire)
	var arch_radius: float = radius + 2.20
	for segment in range(18):
		var a: float = PI * float(segment) / 18.0
		var b: float = PI * float(segment + 1) / 18.0
		var pa := Vector3(cos(a) * arch_radius, sin(a) * arch_radius, 0.0)
		var pb := Vector3(cos(b) * arch_radius, sin(b) * arch_radius, 0.0)
		_beam(root, "ArchPlate", pa, pb, 0.62, 0.62, steel if segment % 3 else joint_steel)
		var angle: float = (a + b) * 0.5
		if segment % 3 == 1:
			var light := _box(root, "ArchInlay", Vector3(cos(angle) * arch_radius, sin(angle) * arch_radius, 0.34), Vector3(0.50, 0.17, 0.07), cyan)
			light.rotation.z = angle + PI * 0.5
	for side: float in [-1.0, 1.0]:
		var foot_world := Vector3(center.x, float(zone.get("sea_level", -2.5)) + 0.35, center.z)
		var foot_local: Vector3 = root.transform.affine_inverse() * foot_world
		var base_y: float = foot_local.y
		var x: float = side * arch_radius
		_box(root, "SeaFoundation", Vector3(x, base_y - 0.65, 0.0), Vector3(3.20, 2.50, 3.20), stone)
		_box(root, "FootCollar", Vector3(x, base_y + 0.72, 0.0), Vector3(2.70, 0.35, 2.70), dark)
		_beam(root, "ArchLeg", Vector3(x, base_y + 0.90, 0.0), Vector3(x, 0.08, 0.0), 0.84, 0.84, steel)
		_box(root, "TrackBanner", Vector3(x, base_y * 0.40, 0.47), Vector3(1.30, 3.20, 0.14), dark)
		_box(root, "TrackBannerLine", Vector3(x, base_y * 0.40 - 1.20, 0.56), Vector3(0.88, 0.13, 0.05), cyan)
		_label(root, "L", Vector3(x, base_y * 0.40 + 0.10, 0.57), 0.020)
		_beam(root, "DiagonalBrace", Vector3(x + side * 0.8, base_y + 0.85, -0.65), Vector3(x, base_y * 0.42, 0.0), 0.24, 0.24, dark)
		for level in range(4):
			_box(root, "HazardStripe", Vector3(x + side * (float(level) - 1.5) * 0.48, base_y + 0.34, 1.62), Vector3(0.24, 0.40, 0.04), brass if level % 2 else dark)
	for angle: float in [PI * 0.23, PI * 0.77]:
		_beam(root, "RingHanger", Vector3(cos(angle) * (radius + 0.32), sin(angle) * (radius + 0.32), 0.0), Vector3(cos(angle) * arch_radius, sin(angle) * arch_radius, 0.0), 0.14, 0.14, dark)
	_box(root, "LumoNameplate", Vector3(0.0, arch_radius + 0.05, 0.40), Vector3(8.9, 1.55, 0.40), dark)
	_box(root, "NameplateLowerTrim", Vector3(0.0, arch_radius - 0.77, 0.63), Vector3(8.5, 0.10, 0.12), cyan)
	_label(root, "LUMO KART", Vector3(0.0, arch_radius + 0.10, 0.64), 0.026)
	_batch_static_children(root, ["SharkBayFireRing", "RingRearCollar", "SharkBayVisibleFlames"])
	return root


static func advance_fire(world: Node3D, seconds: float) -> void:
	if world.has_meta(FIRE_META):
		var material: ShaderMaterial = world.get_meta(FIRE_META)
		material.set_shader_parameter("effect_time", seconds)
