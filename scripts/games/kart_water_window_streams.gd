extends RefCounted
## A bounded set of continuous streams and short ground splashes. The runtime
## owns visibility and time; this renderer never advances a hazard or a kart.
const WATER_SHADER = preload("res://assets/shaders/kart_water_window_streams.gdshader")
const STREAMS: int = 18
const RINGS: int = 13
const SIDES: int = 6
static var shared_mesh: ArrayMesh


static func build() -> MeshInstance3D:
	if shared_mesh == null:
		shared_mesh = _mesh()
	var node := MeshInstance3D.new()
	node.name = "WaterWindowPhysicalSpray"
	node.mesh = shared_mesh
	node.custom_aabb = AABB(Vector3(-2.3, -2.3, -0.8), Vector3(4.6, 4.7, 1.6))
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func update(node: MeshInstance3D, seconds: float) -> void:
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("effect_time", seconds)


static func _point(stream: int, u: float) -> Vector3:
	var angle: float = TAU * float(stream) / STREAMS
	var band: float = 1.0 if stream % 3 != 0 else 0.54
	var radial: float = lerpf(0.29, 2.12 * band, 1.0 - pow(1.0 - u, 2.4))
	var wobble: float = sin(u * TAU * 1.5 + angle * 2.0) * 0.025 * sin(PI * u)
	return Vector3(cos(angle) * (radial + wobble), 2.3 - u * 4.53, sin(angle) * radial * 0.31)


static func _mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stream in range(STREAMS):
		var phase: float = float(stream) / STREAMS
		for ring in range(RINGS - 1):
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var coordinates: Array[Vector2] = []
			for edge in range(2):
				var u: float = float(ring + edge) / (RINGS - 1)
				var centre: Vector3 = _point(stream, u)
				var tangent: Vector3 = (_point(stream, minf(1.0, u + 0.001)) - _point(stream, maxf(0.0, u - 0.001))).normalized()
				var right: Vector3 = tangent.cross(Vector3.FORWARD).normalized()
				var around: Vector3 = tangent.cross(right).normalized()
				var radius: float = lerpf(0.018, 0.032, u) * (0.88 + 0.12 * sin(phase * TAU))
				for side in range(SIDES):
					var angle: float = TAU * float(side) / SIDES
					var normal: Vector3 = right * cos(angle) + around * sin(angle)
					points.append(centre + normal * radius)
					normals.append(normal)
					coordinates.append(Vector2(float(side) / SIDES, u))
			for side in range(SIDES):
				var following: int = (side + 1) % SIDES
				for corner: int in [side, following, SIDES + following, side, SIDES + following, SIDES + side]:
					surface.set_normal(normals[corner])
					surface.set_uv(coordinates[corner])
					surface.set_color(Color(phase, 0.0, 0.0, 1.0))
					surface.add_vertex(points[corner])
		# Eight deterministic moving beads per strand use the same race clock.
		# A single indexed surface keeps the near spray below the old budget.
		for drop in range(8):
			_add_drop(surface, phase, float(drop) / 8.0)
		# Low, short ejected droplets make road contact visible. They stay
		# inside the existing 2.2 by .70 metre hazard footprint.
		var edge: Vector3 = _point(stream, 1.0)
		var outward: Vector3 = Vector3(edge.x, 0.0, edge.z).normalized()
		var across: Vector3 = Vector3.UP.cross(outward).normalized()
		var vertices: Array[Vector3] = [
			edge - outward * 0.24 - across * 0.07,
			edge - outward * 0.24 + across * 0.07,
			edge + Vector3.UP * (0.22 + 0.11 * sin(phase * TAU * 3.0)) + across * 0.035,
			edge + Vector3.UP * (0.22 + 0.11 * sin(phase * TAU * 3.0)) - across * 0.035]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			surface.set_normal(-outward)
			surface.set_uv(Vector2(float(corner % 2), 0.0 if corner < 2 else 1.0))
			surface.set_color(Color(phase, 1.0, 0.0, 1.0))
			surface.add_vertex(vertices[corner])
	surface.index()
	return surface.commit()


static func _add_drop(surface: SurfaceTool, phase: float, offset: float) -> void:
	# The shader orients each small quad to the real camera and masks it to a
	# soft droplet. Its centre still follows the identical race-clock stream.
	var vertices: Array[Vector3] = [Vector3(-1.0, -1.0, 0.0), Vector3(1.0, -1.0, 0.0),
		Vector3(1.0, 1.0, 0.0), Vector3(-1.0, 1.0, 0.0)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		surface.set_normal(Vector3.BACK)
		surface.set_uv(Vector2(0.027 + 0.027 * fposmod(phase * 17.31 + offset * 3.0, 1.0), offset))
		surface.set_color(Color(phase, 0.0, 1.0, 1.0))
		surface.add_vertex(vertices[index])
