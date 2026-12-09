extends RefCounted
## Physical baseline for the Portal Expedition. Kept off the release catalogue
## until the racing controller, routes, scenery and safety gates are attached.
const LENGTH_M := 4000.0
const CHUNK_M := 100.0
const CHUNK_COUNT := 40
const SAMPLE_M := 2.0
const HALF_WIDTH := 7.0
const CURVE_KEYS := 168
const ROAD_LAYER := 1
const SIGNATURE_ROAD = preload("res://assets/shaders/signature/kart_signature_road.gdshader")
## Outer worlds drive on the original signature road surfaces (UV = lateral m,
## along m; UV2 = half width, surface): 8 cloud road, 3 crystal obsidian,
## 4 holo glass, 0 basalt asphalt with gold festival kerbs. City, jungle and
## ocean keep the original PortalRoad asphalt.
const WORLD_SURFACES := [
	{"from": 18, "to": 24, "surface": 8, "kerb_a": Color("8fd8ff"), "kerb_b": Color("ffffff"), "accent": Color("7fe6ff"), "glow": 1.2},
	{"from": 24, "to": 30, "surface": 3, "kerb_a": Color("b07bff"), "kerb_b": Color("e9dcff"), "accent": Color("62f0ff"), "glow": 1.6},
	{"from": 30, "to": 36, "surface": 4, "kerb_a": Color("1b2a4a"), "kerb_b": Color("54e6ff"), "accent": Color("54e6ff"), "glow": 1.5},
	{"from": 36, "to": 40, "surface": 0, "kerb_a": Color("d81e3c"), "kerb_b": Color("ffd35a"), "accent": Color("ffc23a"), "glow": 1.5},
]


static func surface_for_chunk(index: int) -> Dictionary:
	for entry in WORLD_SURFACES:
		if index >= int(entry.from) and index < int(entry.to):
			return entry
	return {}


static func _signature_material(entry: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SIGNATURE_ROAD
	material.set_shader_parameter("kerb_a", entry.kerb_a)
	material.set_shader_parameter("kerb_b", entry.kerb_b)
	material.set_shader_parameter("accent", entry.accent)
	material.set_shader_parameter("accent_glow", float(entry.glow))
	return material

static func make_curve() -> Curve3D:
	var points := PackedVector3Array()
	for i in CURVE_KEYS:
		var t := TAU * float(i) / float(CURVE_KEYS)
		# Rounded lobes give changing steering rhythm without crossing the circuit.
		var radius := 1.0 + 0.095 * sin(3.0 * t) + 0.044 * sin(7.0 * t)
		points.append(Vector3(640.0 * radius * sin(t),
			19.0 + 17.0 * sin(t - 1.1) + 8.0 * sin(3.0 * t + 0.4),
			505.0 * (radius * cos(t) - 1.0)))
	var raw := _curve_from(points, 1.0)
	return _curve_from(points, LENGTH_M / raw.get_baked_length())

static func _curve_from(points: PackedVector3Array, factor: float) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 0.35
	for i in range(points.size() + 1):
		var n := i % points.size()
		var tangent := factor * (points[(n + 1) % points.size()] -
			points[posmod(n - 1, points.size())]) / 6.0
		curve.add_point(points[n] * factor, -tangent, tangent)
	return curve

static func build(curve: Curve3D) -> Node3D:
	var root := Node3D.new()
	root.name = "PortalExpeditionRoad"
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("414e64")
	material.roughness = 0.87
	var length := curve.get_baked_length()
	var signature := {}
	for i in CHUNK_COUNT:
		var from := length * float(i) / CHUNK_COUNT
		var to := length * float(i + 1) / CHUNK_COUNT
		var entry := surface_for_chunk(i)
		var mesh := _chunk(curve, length, from, to, int(entry.get("surface", -1)))
		var body := StaticBody3D.new()
		body.name = "PortalRoad%02d" % i
		body.collision_layer = ROAD_LAYER
		body.collision_mask = 0
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		if entry.is_empty():
			visual.material_override = material
		else:
			if not signature.has(entry.surface):
				signature[entry.surface] = _signature_material(entry)
			visual.material_override = signature[entry.surface]
			visual.set_meta("road_surface", int(entry.surface))
		body.add_child(visual)
		var collider := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		collider.shape = shape
		body.add_child(collider)
		root.add_child(body)
	return root

static func _chunk(curve: Curve3D, length: float, from: float, to: float, surface_id: int = -1) -> ArrayMesh:
	var rows := ceili((to - from) / SAMPLE_M)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows + 1):
		var d := lerpf(from, to, float(row) / float(rows))
		var p := curve.sample_baked(fposmod(d, length), true)
		var tangent := (curve.sample_baked(fposmod(d + 0.5, length), true) -
			curve.sample_baked(fposmod(d - 0.5, length), true)).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var upward := side.cross(tangent).normalized()
		for lane in [-1.0, 1.0]:
			surface.set_normal(upward)
			if surface_id >= 0:
				surface.set_uv(Vector2(float(lane) * HALF_WIDTH, d))
				surface.set_uv2(Vector2(HALF_WIDTH, float(surface_id)))
			else:
				surface.set_uv(Vector2((float(lane) + 1.0) * 0.5, d / 8.0))
			surface.add_vertex(p + side * float(lane) * HALF_WIDTH)
	for row in rows:
		var n := row * 2
		for index in [n, n + 2, n + 1, n + 1, n + 2, n + 3]:
			surface.add_index(index)
	return surface.commit()
