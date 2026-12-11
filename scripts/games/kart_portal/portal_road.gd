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
## Weltraum-Steilkurve: the tight left bend right behind the space portal
## (3000 m). It starts at 3018 m, where the flat crystal floor (2380-3020 m)
## ends, so the lowered inner edge never dips under that floor, and it ends at
## 3088 m, before the upright asteroid warning gate (3090 m). Physics takes
## its window from THRILL_SPECS via the shared THRILLS plan; the road mesh,
## the rails and everything within BANK_FOLLOW_M of the centre line roll with
## the same profile. Scenery further out stays upright. This bend is wider
## than the banked curves of the other courses, so it uses its own gain to
## reach the 29 degree minimum (about 33 degrees).
const BANK_ID := "weltraumkurve"
const BANK_AT_M := 3053.0
const BANK_LENGTH_M := 70.0
const BANK_GAIN := 17.0
const BANK_LIMIT := PI / 5.0
const BANK_EASE_M := 30.0
const BANK_STEP_M := 2.0
const BANK_FOLLOW_M := HALF_WIDTH + 1.0
const BANK_START_M := BANK_AT_M - BANK_LENGTH_M * 0.5
const BANK_END_M := BANK_START_M + BANK_LENGTH_M
const THRILL_SPECS := [
	{"kind": "bank", "id": BANK_ID, "name": "Weltraum-Steilkurve", "at": BANK_AT_M,
		"length": BANK_LENGTH_M, "window": 0.0},
]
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

## Same eased window as THRILLS._bake_bank, read the way World.bank_weight
## reads the baked 2 m profile, so road and physics share one weight.
static func bank_weight(curve: Curve3D, distance: float) -> float:
	var length := curve.get_baked_length()
	var metre := fposmod(distance, length) / BANK_STEP_M
	var slot := floori(metre)
	var count := ceili(length / BANK_STEP_M)
	return lerpf(_bank_sample(float(slot) * BANK_STEP_M),
		_bank_sample(float((slot + 1) % count) * BANK_STEP_M), metre - float(slot))


static func _bank_sample(d: float) -> float:
	if d < BANK_START_M or d > BANK_END_M:
		return 0.0
	var w := minf(1.0, minf(d - BANK_START_M, BANK_END_M - d) / BANK_EASE_M)
	return w * w * (3.0 - 2.0 * w)


## Extra roll of the banked section, measured like World.frame: the bend of
## the 0.5 m forward direction over the next 5 m.
static func bank_roll(curve: Curve3D, distance: float) -> float:
	var weight := bank_weight(curve, distance)
	if weight <= 0.0:
		return 0.0
	var ahead := _ahead(curve, distance)
	var right := ahead.cross(Vector3.UP).normalized()
	var bend := right.dot(_ahead(curve, distance + 5.0) - ahead)
	return weight * clampf(bend * BANK_GAIN, -BANK_LIMIT, BANK_LIMIT)


static func _ahead(curve: Curve3D, distance: float) -> Vector3:
	var length := curve.get_baked_length()
	return (curve.sample_baked(fposmod(distance + 0.5, length), true) -
		curve.sample_baked(fposmod(distance, length), true)).normalized()


## Road frame shared by the road mesh and the portal scenery. Outside the
## banked section, and beyond BANK_FOLLOW_M from the centre, it is the
## original upright frame unchanged.
static func placement(curve: Curve3D, distance: float, lateral: float = 0.0) -> Transform3D:
	var length := curve.get_baked_length()
	var d := fposmod(distance, length)
	var center := curve.sample_baked(d, true)
	var tangent := (curve.sample_baked(fposmod(d + 0.5, length), true) -
		curve.sample_baked(fposmod(d - 0.5, length), true)).normalized()
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	var up := side.cross(tangent).normalized()
	var basis := Basis(side, up, -tangent)
	if absf(lateral) <= BANK_FOLLOW_M:
		var roll := bank_roll(curve, d)
		if roll != 0.0:
			basis = basis.rotated(tangent, roll)
	return Transform3D(basis, center + basis.x * lateral)


static func _chunk(curve: Curve3D, length: float, from: float, to: float, surface_id: int = -1) -> ArrayMesh:
	var rows := ceili((to - from) / SAMPLE_M)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows + 1):
		var d := lerpf(from, to, float(row) / float(rows))
		var frame := placement(curve, d)
		var p := frame.origin
		var side := frame.basis.x
		var upward := frame.basis.y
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
