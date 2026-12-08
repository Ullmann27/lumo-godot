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
	for i in CHUNK_COUNT:
		var from := length * float(i) / CHUNK_COUNT
		var to := length * float(i + 1) / CHUNK_COUNT
		var mesh := _chunk(curve, length, from, to)
		var body := StaticBody3D.new()
		body.name = "PortalRoad%02d" % i
		body.collision_layer = ROAD_LAYER
		body.collision_mask = 0
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = material
		body.add_child(visual)
		var collider := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		collider.shape = shape
		body.add_child(collider)
		root.add_child(body)
	return root

static func _chunk(curve: Curve3D, length: float, from: float, to: float) -> ArrayMesh:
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
			surface.set_uv(Vector2((float(lane) + 1.0) * 0.5, d / 8.0))
			surface.add_vertex(p + side * float(lane) * HALF_WIDTH)
	for row in rows:
		var n := row * 2
		for index in [n, n + 2, n + 1, n + 1, n + 2, n + 3]:
			surface.add_index(index)
	return surface.commit()
